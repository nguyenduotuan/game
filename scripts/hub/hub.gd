class_name Hub
extends Node2D
## Flat, parkour-free hub shown after pressing Play. It looks like the world
## (same tileset, backdrop and lighting) but is a calm space with two things to use: the
## teleporter (mode selection), the cat statue (profile), the class shrine (class
## selection) and the rune totem (level rewards). The letterbox (top right) opens the mail:
## unclaimed level rewards and, when this hub is hosted, visitors waiting for the host's answer.

signal exit_requested
signal mode_selection_requested
signal profile_requested
signal class_selection_requested
signal progression_requested
## The host answered a visitor's request from the letterbox; Main tells the session.
signal join_answered(id: int, accepted: bool)

## Main sets these before the hub enters the tree: the last chosen race and the local profile.
var race: CatRace
var profile: PlayerProfile
var profile_path: String = ProfileStore.DEFAULT_PATH
## The hub session (null in tests): its pending visitors fill the letterbox.
var net: NetSession

const WORLD_SIZE := Vector2i(1120, 270)
const CAT_SCENE: PackedScene = preload("res://scenes/player/cat.tscn")
## Middle of the left cottage's door, where the cat steps out when the hub is entered.
const DOOR_POSITION := Vector2(400.0, 224.0)

var _interactables_in_range: int = 0
## Other members of this hub by peer id: their cat and the link that mirrors its pose.
var _remote_cats: Dictionary = {}
var _remote_links: Dictionary = {}
## True while the door intro walks the cat out (input is off then).
var _intro_walking: bool = false

@onready var _player: CatController = $Cat
@onready var _cat_input: LocalCatInput = $Cat/LocalInput
@onready var _camera: Camera2D = $Camera2D
@onready var _hud: VitalsHud = $UI/VitalsHud
@onready var _inventory: InventoryPanel = $UI/InventoryPanel
@onready var _teleporter: Teleporter = $Teleporter
@onready var _statue: ProfileStatue = $ProfileStatue
@onready var _shrine: ProfileStatue = $ClassShrine
@onready var _totem: ProfileStatue = $RuneTotem
@onready var _pipi: Caretaker = $Caretakers/Pipi
@onready var _popo: Caretaker = $Caretakers/Popo
@onready var _letterbox: Letterbox = $UI/Letterbox
@onready var _mailbox: MailboxPanel = $UI/MailboxPanel
@onready var _touch_controls: TouchControls = $UI/TouchControls
@onready var _doorway: CanvasItem = $Town/Doorway


func _ready() -> void:
	_camera.limit_left = 0
	_camera.limit_top = 0
	_camera.limit_right = WORLD_SIZE.x
	_camera.limit_bottom = WORLD_SIZE.y
	_camera.global_position = _player.global_position
	var vitals := _player.get_node("Vitals") as CatVitals
	if race != null:
		(_player.get_node("Race") as CatRaceState).apply(race)
	if profile != null:
		vitals.restore_progress(profile.level, profile.xp)
		(_player.get_node("NameTag") as CatNameTag).show_name(profile.display_name)
	var inventory := profile.inventory if profile != null else PlayerInventory.new()
	(_player.get_node("Equipment") as CatEquipment).bind(inventory)
	_inventory.bind(inventory, vitals)
	_inventory.inventory_changed.connect(_save_inventory)
	_inventory.equipment_changed.connect(_apply_equipment)
	_hud.bind(vitals)
	_inventory.opened.connect(_on_inventory_opened)
	_inventory.closed.connect(_on_inventory_closed)
	_teleporter.player_in_range_changed.connect(_on_interactable_range_changed)
	_teleporter.activated.connect(mode_selection_requested.emit)
	_statue.player_in_range_changed.connect(_on_interactable_range_changed)
	_statue.activated.connect(profile_requested.emit)
	for structure: Interactable in [_shrine, _totem, _pipi, _popo]:
		structure.player_in_range_changed.connect(_on_interactable_range_changed)
	_shrine.activated.connect(class_selection_requested.emit)
	_totem.activated.connect(progression_requested.emit)
	_letterbox.pressed.connect(_open_mailbox)
	_mailbox.closed.connect(_on_inventory_closed)
	_mailbox.rewards_opened.connect(progression_requested.emit)
	_mailbox.join_answered.connect(join_answered.emit)
	if net != null:
		net.requests_changed.connect(_refresh_mail)
		_show_visiting_label()
		_setup_members()
	_refresh_mail()


## Shows every other hub member's cat and mirrors our own pose to them.
func _setup_members() -> void:
	if not net.is_active():
		return
	var link := NetCatLink.new()
	_player.add_child(link)
	link.setup(net, true, _player)
	net.cat_state_received.connect(_on_member_state)
	net.game_event.connect(_on_member_event)
	net.roster_changed.connect(_sync_members)
	_sync_members()


func _sync_members() -> void:
	for id: int in _remote_cats.keys():
		if not net.players.has(id):
			(_remote_cats[id] as Node).queue_free()
			_remote_cats.erase(id)
			_remote_links.erase(id)
	for id in net.player_ids():
		if id != net.local_id() and not _remote_cats.has(id):
			_add_member(id)
	# Newcomers learn our class from this; resent on every roster change.
	if race != null:
		net.send_event(&"hub_race", {"race": str(race.id)})


func _add_member(id: int) -> void:
	var cat := CAT_SCENE.instantiate() as CatController
	cat.get_node("LocalInput").free()
	cat.position = _player.global_position
	add_child(cat)
	var link := NetCatLink.new()
	cat.add_child(link)
	link.setup(net, false, cat)
	(cat.get_node("NameTag") as CatNameTag).show_name(str(net.players[id]["name"]), NetCombat.player_color(_remote_cats.size(), false))
	_remote_cats[id] = cat
	_remote_links[id] = link


func _on_member_state(sender_id: int, state: Dictionary) -> void:
	if _remote_links.has(sender_id):
		(_remote_links[sender_id] as NetCatLink).apply_state(state)


func _on_member_event(sender_id: int, kind: StringName, data: Dictionary) -> void:
	if not _remote_cats.has(sender_id):
		return
	if kind == &"hub_race":
		var member_race := RaceCatalog.find(StringName(str(data.get("race", ""))))
		if member_race != null:
			((_remote_cats[sender_id] as Node).get_node("Race") as CatRaceState).apply(member_race)
	else:
		(_remote_links[sender_id] as NetCatLink).present_event(kind, data)


## Rebuilds the letterbox badge and, if open, the mail list from the profile and the session.
func _refresh_mail() -> void:
	var rewards := LevelRewards.claimable_levels(profile).size() if profile != null else 0
	var requests: Dictionary = net.pending if net != null and net.is_host() else {}
	_letterbox.show_count(rewards + requests.size())
	_mailbox.show_mail(rewards, requests)


func _open_mailbox() -> void:
	_cat_input.input_enabled = false
	_set_interaction_enabled(false)
	_mailbox.open()


## A visitor does not own the hub: the host picks the games, so say whose hub this is.
func _show_visiting_label() -> void:
	if not net.is_active() or net.is_host() or not net.players.has(NetSession.HOST_ID):
		return
	var label := Label.new()
	label.text = "Visiting %s's hub" % net.players[NetSession.HOST_ID]["name"]
	label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.offset_top = 8.0
	label.add_theme_color_override(&"font_color", Color(1, 0.86, 0.55))
	$UI.add_child(label)


## The touch USE button is shown while the cat is in range of at least one interactable.
## Range changes are only reported on a real change, so counting is safe.
func _on_interactable_range_changed(in_range: bool) -> void:
	_interactables_in_range += 1 if in_range else -1
	_touch_controls.set_interact_visible(_interactables_in_range > 0)


func _on_inventory_opened() -> void:
	_cat_input.input_enabled = false
	_set_interaction_enabled(false)


func _on_inventory_closed() -> void:
	_cat_input.input_enabled = true
	_set_interaction_enabled(true)


func _apply_equipment() -> void:
	(_player.get_node("Equipment") as CatEquipment).bind(profile.inventory if profile != null else PlayerInventory.new())


func _save_inventory() -> void:
	if profile != null and not ProfileStore.save_profile(profile, profile_path):
		push_error("Could not save player inventory to %s" % profile_path)


func _set_interaction_enabled(enabled: bool) -> void:
	for interactable: Interactable in [_teleporter, _statue, _shrine, _totem, _pipi, _popo]:
		interactable.interaction_enabled = enabled


## Called by Main when the hub is entered: the door opens, the cat fades in at the
## doorway and walks out, the door closes and the player gets control.
func play_door_intro() -> void:
	_player.global_position = DOOR_POSITION
	_camera.global_position = DOOR_POSITION
	_cat_input.input_enabled = false
	_set_interaction_enabled(false)
	_player.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(_doorway, "modulate:a", 1.0, 0.25)
	tween.tween_callback(func() -> void: _intro_walking = true)
	tween.tween_property(_player, "modulate:a", 1.0, 0.3)
	tween.tween_interval(0.2)
	tween.tween_callback(func() -> void: _intro_walking = false)
	tween.tween_property(_doorway, "modulate:a", 0.0, 0.25)
	await tween.finished
	_cat_input.input_enabled = true
	_set_interaction_enabled(true)


func _physics_process(_delta: float) -> void:
	if _intro_walking:
		# Runs after LocalCatInput (priority -1) and before the cat's own controller.
		_player.move_direction = 1.0
	_camera.global_position = _player.global_position


func _unhandled_input(event: InputEvent) -> void:
	# "pause" doubles as "back to menu" until a real pause/menu flow exists.
	if event.is_action_pressed(&"pause"):
		exit_requested.emit()
