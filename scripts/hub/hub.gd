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

const WORLD_SIZE := Vector2i(640, 270)

var _interactables_in_range: int = 0

@onready var _player: CatController = $Cat
@onready var _cat_input: LocalCatInput = $Cat/LocalInput
@onready var _camera: Camera2D = $Camera2D
@onready var _hud: VitalsHud = $UI/VitalsHud
@onready var _inventory: InventoryPanel = $UI/InventoryPanel
@onready var _teleporter: Teleporter = $Teleporter
@onready var _statue: ProfileStatue = $ProfileStatue
@onready var _shrine: ProfileStatue = $ClassShrine
@onready var _totem: ProfileStatue = $RuneTotem
@onready var _letterbox: Letterbox = $UI/Letterbox
@onready var _mailbox: MailboxPanel = $UI/MailboxPanel
@onready var _touch_controls: TouchControls = $UI/TouchControls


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
	for structure: Interactable in [_shrine, _totem]:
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
	_refresh_mail()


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
	for interactable: Interactable in [_teleporter, _statue, _shrine, _totem]:
		interactable.interaction_enabled = enabled


func _physics_process(_delta: float) -> void:
	_camera.global_position = _player.global_position


func _unhandled_input(event: InputEvent) -> void:
	# "pause" doubles as "back to menu" until a real pause/menu flow exists.
	if event.is_action_pressed(&"pause"):
		exit_requested.emit()
