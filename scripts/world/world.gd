class_name World
extends ForestMap
## Side-scrolling parkour world with obstacles and a pond, entered from the
## hub's mode selection (Infinite). `exit_requested` returns to the hub.
## Main sets `race` and `profile` before the world enters the tree.
##
## In a party (`net` set) every player's cat lives here. Players cannot hurt each other
## unless the host turned friendly fire on; then the host decides hits and deaths
## (NetCombat) and a cat that dies comes back at the start after a moment.

signal exit_requested
signal results_ready(stats: MatchStats, wave_reached: int)

const WORLD_SIZE := ForestMap.SIZE
const CAT_SCENE: PackedScene = preload("res://scenes/player/cat.tscn")
const RESPAWN_DELAY := 2.0
## Seconds between the last cat going down and the results screen.
const RESULTS_DELAY := 1.8
const SPAWN_PROTECTION := 2.0
const SPIRIT_SCENE: PackedScene = preload("res://scenes/world/spirit_enemy.tscn")
const DROP_SCENE: PackedScene = preload("res://scenes/world/loot_drop.tscn")
const BOSS_EVERY := 5
const BOSS_BAR_SIZE := Vector2(140.0, 5.0)

var race: CatRace
var profile: PlayerProfile
## Where the profile is saved (Main sets it; tests use a scratch file).
var profile_path: String = ProfileStore.DEFAULT_PATH
## The party this world is played in, or null when playing alone.
var net: NetSession

var _combat: NetCombat
var _cats: Dictionary = {}
## Party run: per-player totals (the host fills them in), who is down, and who took part.
var stats: MatchStats
var _downed: Dictionary = {}
var _entries: Array[ResultsEntry] = []
var _finished: bool = false
var _start_position: Vector2
var _wave_level: int = 0
var _wave_total: int = 0
var _wave_defeated: int = 0
var _last_completed_wave: int = 0
var _prep := WavePrep.new()
var _wave_banner_left: float = 0.0
var _next_enemy_id: int = 1
var _next_drop_id: int = 1
var _spirit_sync_left: float = 0.0
var _enemies: Dictionary = {}
var _drops: Dictionary = {}
var _pending_pickups: Dictionary = {}
var _boss_bar: ColorRect
var _boss_bar_fill: ColorRect
var _wave_label: Label

@onready var _player: CatController = $Cat
@onready var _cat_input: LocalCatInput = $Cat/LocalInput
@onready var _camera: Camera2D = $Camera2D
@onready var _hud: VitalsHud = $UI/VitalsHud
@onready var _inventory: InventoryPanel = $UI/InventoryPanel
@onready var _ability_hud: AbilityHud = $UI/AbilityHud
@onready var _touch: TouchControls = $UI/TouchControls
@onready var _spirits: Node2D = $Spirits
@onready var _item_drops: Node2D = $ItemDrops


func _ready() -> void:
	add_to_group(&"forest_world")
	_camera.limit_left = 0
	_camera.limit_top = 0
	_camera.limit_right = WORLD_SIZE.x
	_camera.limit_bottom = WORLD_SIZE.y
	_camera.global_position = _player.global_position
	var race_state := _player.get_node("Race") as CatRaceState
	if race != null:
		race_state.apply(race)
	_ability_hud.bind(_player.get_node("Abilities") as CatAbilities, race_state)
	var vitals := _player.get_node("Vitals") as CatVitals
	_start_position = _player.global_position
	if profile != null:
		(_player.get_node("NameTag") as CatNameTag).show_name(profile.display_name)
		var recorder := ProfileRecorder.new()
		recorder.store_path = profile_path
		add_child(recorder)
		recorder.bind(profile, vitals, _player.get_node("Attack") as CatAttack)
	var inventory := profile.inventory if profile != null else PlayerInventory.new()
	(_player.get_node("Equipment") as CatEquipment).bind(inventory)
	_inventory.bind(inventory, vitals)
	_inventory.inventory_changed.connect(_save_inventory)
	_inventory.equipment_changed.connect(_apply_local_equipment)
	_hud.bind(vitals)
	_setup_wave_hud()
	_inventory.opened.connect(_on_inventory_opened)
	_inventory.closed.connect(_on_inventory_closed)
	if net != null:
		_setup_party()
		_set_wildlife_authority(net.is_host())
		if not net.is_host():
			_send_equipment_snapshot()
	else:
		vitals.died.connect(_on_solo_cat_died)
	if is_authoritative():
		call_deferred("_start_wave", 1)


func _setup_wave_hud() -> void:
	_wave_label = Label.new()
	_wave_label.position = Vector2(90.0, 7.0)
	_wave_label.size = Vector2(300.0, 28.0)
	_wave_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_wave_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_wave_label.add_theme_font_size_override(&"font_size", 7)
	_wave_label.add_theme_color_override(&"font_color", Color("#e6d9bb"))
	_wave_label.add_theme_color_override(&"font_outline_color", Color("#17151a"))
	_wave_label.add_theme_constant_override(&"outline_size", 2)
	$UI.add_child(_wave_label)
	_boss_bar = ColorRect.new()
	_boss_bar.color = Color("#17151a")
	_boss_bar.position = Vector2((480.0 - BOSS_BAR_SIZE.x) * 0.5, 30.0)
	_boss_bar.size = BOSS_BAR_SIZE + Vector2(2.0, 2.0)
	_boss_bar.visible = false
	_boss_bar_fill = ColorRect.new()
	_boss_bar_fill.color = Color("#d5a862")
	_boss_bar_fill.position = Vector2.ONE
	_boss_bar_fill.size = BOSS_BAR_SIZE
	_boss_bar.add_child(_boss_bar_fill)
	$UI.add_child(_boss_bar)
	_update_wave_hud()


func _set_wildlife_authority(enabled: bool) -> void:
	if enabled:
		return
	for node: Node in get_tree().get_nodes_in_group(Hittable.GROUP):
		if node is AnimalHealth:
			(node as AnimalHealth).alive = false


func is_authoritative() -> bool:
	return net == null or net.is_host()


func local_player_cat() -> CatController:
	return _player if net == null or net.local_id() == NetSession.HOST_ID else _cats.get(net.local_id()) as CatController


func _setup_party() -> void:
	_start_position = _player.global_position
	_combat = NetCombat.new()
	_combat.name = "NetCombat"
	add_child(_combat)
	_combat.setup(net)
	_combat.hits_enabled = net.friendly_fire
	var ids := net.player_ids()
	stats = MatchStats.new(ids)
	for index in ids.size():
		var id := ids[index]
		var is_local := id == net.local_id()
		var color := NetCombat.player_color(index, is_local)
		var cat := _player
		if not is_local:
			cat = CAT_SCENE.instantiate() as CatController
			cat.get_node("LocalInput").free()
			cat.position = _start_position
			_player.get_parent().add_child(cat)
			if net.race_of(id) != null:
				(cat.get_node("Race") as CatRaceState).apply(net.race_of(id))
			(cat.get_node("Hurtbox") as CatHurtbox).alive = true
		_cats[id] = cat
		var vitals := cat.get_node("Vitals") as CatVitals
		vitals.hunger_enabled = false # no survival while players can fight
		# Cats are only hittable by other cats under friendly fire; spirits strike through take_hit directly.
		if not net.friendly_fire:
			cat.get_node("Hurtbox").remove_from_group(Hittable.GROUP)
		if net.is_host():
			vitals.died.connect(_on_cat_died.bind(id))
			(cat.get_node("Hurtbox") as CatHurtbox).hit_applying.connect(
					func(loss: float, _attacker: Node) -> void:
						stats.record_hit(id, MatchStats.NO_ATTACKER, loss, Time.get_ticks_msec()))
			(cat.get_node("Attack") as CatAttack).damage_dealt.connect(
					func(amount: float) -> void: stats.record_damage_dealt(id, amount))
		var race_of_player := net.race_of(id)
		_entries.append(ResultsEntry.new(id, str(net.players[id]["name"]), race_of_player, color))
		_combat.register(id, cat, str(net.players[id]["name"]), color)
	net.game_event.connect(_on_net_event)
	net.player_left.connect(_on_player_left)


## Host: a cat lost all its health. It stays down until the run ends; when every cat is down
## the run is over.
func _on_cat_died(id: int) -> void:
	if _finished or _downed.has(id):
		return
	_downed[id] = true
	stats.record_death(id, MatchStats.NO_ATTACKER, Time.get_ticks_msec())
	net.send_event(&"down", {"id": id})
	_present_down(id)
	_finish_if_wiped()


func _finish_if_wiped() -> void:
	if _finished or _cats.is_empty():
		return
	for id: int in _cats:
		if not _downed.has(id):
			return
	_finished = true
	net.send_event(&"over", {"wave": _wave_level, "totals": stats.totals})
	_present_results.call_deferred(_wave_level)


func _present_results(wave_reached: int) -> void:
	_finished = true
	await get_tree().create_timer(RESULTS_DELAY).timeout
	if is_inside_tree():
		results_ready.emit(stats, wave_reached)


## Everyone who started the party run, as the results screen shows them.
func result_entries() -> Array[ResultsEntry]:
	return _entries


## The id of the player on this machine.
func local_id() -> int:
	return net.local_id() if net != null else 0


func _on_solo_cat_died() -> void:
	_cat_input.input_enabled = false
	_player.visible = false
	_player.process_mode = Node.PROCESS_MODE_DISABLED
	(_player.get_node("Hurtbox") as CatHurtbox).alive = false
	get_tree().create_timer(RESPAWN_DELAY).timeout.connect(_revive_solo_cat)


func _revive_solo_cat() -> void:
	if not is_inside_tree():
		return
	_player.global_position = _start_position
	_player.velocity = Vector2.ZERO
	(_player.get_node("Vitals") as CatVitals).revive()
	var hurtbox := _player.get_node("Hurtbox") as CatHurtbox
	hurtbox.alive = true
	hurtbox.make_invulnerable(SPAWN_PROTECTION)
	_player.get_node("Abilities").reset_cooldowns()
	_player.visible = true
	_player.process_mode = Node.PROCESS_MODE_INHERIT
	_cat_input.input_enabled = true


func _present_down(id: int) -> void:
	var cat := _cats[id] as CatController
	CombatFx.spark(self, cat.global_position, true)
	if profile != null and id == net.local_id():
		profile.record_death()
		_save_inventory()
	(cat.get_node("Hurtbox") as CatHurtbox).alive = false
	cat.process_mode = Node.PROCESS_MODE_DISABLED
	cat.visible = false


func _on_net_event(sender_id: int, kind: StringName, data: Dictionary) -> void:
	if kind == &"attack":
		if net.is_host() and sender_id != net.local_id() and _cats.has(sender_id):
			(_cats[sender_id] as CatController).attack_requested = true
		return
	if net.is_host():
		if kind == &"loot_request":
			_handle_loot_request(sender_id, data)
		elif kind == &"equipment_state":
			_receive_equipment_state(sender_id, data)
		return
	if sender_id != NetSession.HOST_ID:
		return
	match kind:
		&"down":
			if _cats.has(data.get("id")):
				(_cats[data["id"]].get_node("Vitals") as CatVitals).mirror_health(0.0)
				_present_down(data["id"])
		&"over":
			var wave_reached: Variant = data.get("wave")
			if wave_reached is int and not _finished:
				stats.apply_received(data.get("totals"))
				_present_results(wave_reached)
		&"left":
			if _cats.has(data.get("id")):
				_remove_cat(data["id"])
		&"wave_start":
			_receive_wave_start(data)
		&"wave_clear":
			_receive_wave_clear(data)
		&"wave_prep":
			_receive_wave_prep(data)
		&"spirit_attack":
			_receive_spirit_attack(data)
		&"spirit_spawn":
			_receive_spirit_spawn(data)
		&"spirit_health":
			_receive_spirit_health(data)
		&"spirit_removed":
			_receive_spirit_removed(data)
		&"spirit_positions":
			_receive_spirit_positions(data)
		&"loot_spawn":
			_receive_loot_spawn(data)
		&"loot_taken":
			_remove_drop(int(data.get("drop_id", -1)))
		&"loot_grant":
			_grant_item(str(data.get("item_id", "")))


## Host: a player left the party.
func _on_player_left(id: int) -> void:
	if _cats.has(id):
		net.send_event(&"left", {"id": id})
		_remove_cat(id)
		_finish_if_wiped()


func _remove_cat(id: int) -> void:
	_combat.unregister(id)
	(_cats[id] as CatController).queue_free()
	_cats.erase(id)


func _process(delta: float) -> void:
	if _wave_level == 0:
		return
	_wave_banner_left = maxf(0.0, _wave_banner_left - delta)
	# Clients count the preparation down too, only to show it; the host starts the next wave.
	if _prep.tick(delta) and is_authoritative():
		_start_wave(_wave_level + 1)
	_touch.set_interact_visible(is_authoritative() and _prep.is_active())
	_update_wave_hud()


func _physics_process(_delta: float) -> void:
	_camera.global_position = _player.global_position
	if net == null or not net.is_host():
		return
	_spirit_sync_left -= _delta
	if _spirit_sync_left <= 0.0:
		_spirit_sync_left = 0.15
		var positions: Dictionary = {}
		for id: Variant in _enemies:
			positions[id] = (_enemies[id] as SpiritEnemy).global_position
		net.send_event(&"spirit_positions", {"positions": positions})


func _start_wave(level: int) -> void:
	if not is_authoritative() or not is_inside_tree():
		return
	_wave_level = maxi(1, level)
	_wave_defeated = 0
	_prep.cancel()
	_wave_banner_left = 2.0
	var normal_count := mini(2 + floori(float(_wave_level - 1) * 0.5), 6)
	var has_boss := _wave_level % BOSS_EVERY == 0
	_wave_total = normal_count + (1 if has_boss else 0)
	var message := {"level": _wave_level, "total": _wave_total, "boss": has_boss}
	if net != null:
		net.send_event(&"wave_start", message)
	_update_wave_hud()
	for index in normal_count:
		_spawn_spirit(_next_enemy_id, index % 4, false, 14.0 + _wave_level * 1.2, _spawn_position(index))
		_next_enemy_id += 1
	if has_boss:
		_spawn_spirit(_next_enemy_id, _wave_level % 4, true, 70.0 + _wave_level * 5.0, _spawn_position(normal_count))
		_next_enemy_id += 1


## Spirits mostly step out of the forest beyond the edge of the screen; every third one falls out
## of the sky onto a ledge near the cats.
func _spawn_position(index: int) -> Vector2:
	var cat := nearest_living_cat(Vector2.ZERO)
	var center_x := cat.global_position.x if cat != null else _player.global_position.x
	if ForestMap.is_sky_drop(index):
		return sky_drop_position(index, center_x)
	return walk_in_position(index, center_x)


func _spawn_spirit(id: int, kind: int, boss: bool, max_hp: float, spawn: Vector2) -> void:
	var spirit := SPIRIT_SCENE.instantiate() as SpiritEnemy
	spirit.setup(self, id, kind, boss, max_hp, _wave_level)
	spirit.global_position = spawn
	_spirits.add_child(spirit)
	_enemies[id] = spirit
	if net != null and net.is_host():
		net.send_event(&"spirit_spawn", {
			"id": id, "level": _wave_level, "kind": kind, "boss": boss, "hp": max_hp, "position": spawn,
		})


func _receive_wave_start(data: Dictionary) -> void:
	var level: Variant = data.get("level")
	var total: Variant = data.get("total")
	if not level is int or not total is int or level < 1 or total < 1:
		return
	_wave_level = level
	_wave_total = total
	_wave_defeated = 0
	_wave_banner_left = 2.0
	_prep.cancel()
	_update_wave_hud()


func _receive_spirit_spawn(data: Dictionary) -> void:
	var id: Variant = data.get("id")
	var level: Variant = data.get("level")
	var kind: Variant = data.get("kind")
	var boss: Variant = data.get("boss")
	var hp: Variant = data.get("hp")
	var position: Variant = data.get("position")
	if not id is int or not level is int or level != _wave_level or not kind is int \
			or not boss is bool or not (hp is int or hp is float) or not position is Vector2:
		return
	if _enemies.has(id):
		return
	_spawn_spirit(id, kind, boss, float(hp), position)
	var spirit := _enemies[id] as SpiritEnemy
	spirit.apply_health(float(hp))


func _receive_spirit_health(data: Dictionary) -> void:
	var id: Variant = data.get("id")
	var hp: Variant = data.get("hp")
	if id is int and (hp is int or hp is float) and _enemies.has(id):
		(_enemies[id] as SpiritEnemy).apply_health(float(hp))


func _receive_spirit_positions(data: Dictionary) -> void:
	var positions: Variant = data.get("positions")
	if not positions is Dictionary:
		return
	for id: Variant in positions:
		var position: Variant = positions[id]
		if id is int and position is Vector2 and _enemies.has(id):
			(_enemies[id] as SpiritEnemy).apply_remote_position(position)


func _receive_spirit_removed(data: Dictionary) -> void:
	var id: Variant = data.get("id")
	if not id is int:
		return
	var attacker_id: Variant = data.get("attacker")
	var reward: Variant = data.get("xp")
	if attacker_id is int and attacker_id == net.local_id() and reward is int:
		var cat := local_player_cat()
		(cat.get_node("Vitals") as CatVitals).add_xp(reward)
		if profile != null:
			profile.record_kill()
			_save_inventory()
	if _enemies.has(id):
		(_enemies[id] as SpiritEnemy).queue_free()
		_enemies.erase(id)
	_wave_defeated = mini(_wave_defeated + 1, _wave_total)
	_update_wave_hud()


func spirit_health_changed(id: int, health: float) -> void:
	if net != null:
		net.send_event(&"spirit_health", {"id": id, "hp": health})
	if _enemies.has(id):
		(_enemies[id] as SpiritEnemy).apply_health(health)


func spirit_defeated(id: int, boss: bool, position: Vector2, xp_reward: int, attacker: Node) -> void:
	if not is_authoritative():
		return
	var attacker_id := net.local_id() if net != null else 0
	var spirit := _enemies.get(id) as SpiritEnemy
	if spirit == null:
		return
	attacker_id = _attacker_id_for(attacker)
	if stats != null:
		stats.record_kill(attacker_id)
	var drop_id := ItemCatalog.roll_drop(boss)
	if not drop_id.is_empty():
		_spawn_drop(drop_id, position)
	if net != null:
		net.send_event(&"spirit_removed", {"id": id, "attacker": attacker_id, "xp": xp_reward})
	_wave_defeated = mini(_wave_defeated + 1, _wave_total)
	spirit.queue_free()
	_enemies.erase(id)
	if _wave_defeated >= _wave_total:
		_complete_wave()
	_update_wave_hud()


func _complete_wave() -> void:
	if _last_completed_wave == _wave_level:
		return
	_last_completed_wave = _wave_level
	if profile != null:
		profile.record_infinite_completed()
		_save_inventory()
	_prep.begin()
	if net != null:
		net.send_event(&"wave_clear", {"level": _wave_level})
		net.send_event(&"wave_prep", {"seconds": WavePrep.SECONDS})


func _receive_wave_prep(data: Dictionary) -> void:
	var seconds: Variant = data.get("seconds")
	if (seconds is float or seconds is int) and seconds > 0.0 and seconds <= WavePrep.SECONDS:
		_prep.begin(float(seconds))


## Host: a spirit started its attack animation; clients play it too.
func spirit_attack_started(id: int) -> void:
	if net != null and net.is_host():
		net.send_event(&"spirit_attack", {"id": id})


func _receive_spirit_attack(data: Dictionary) -> void:
	var id: Variant = data.get("id")
	if id is int and _enemies.has(id):
		(_enemies[id] as SpiritEnemy).play_attack()


func _receive_wave_clear(data: Dictionary) -> void:
	var level: Variant = data.get("level")
	if not level is int or level != _wave_level or _last_completed_wave == level:
		return
	_last_completed_wave = level
	if profile != null:
		profile.record_infinite_completed()
		_save_inventory()


func _attacker_id_for(attacker: Variant) -> int:
	if net == null:
		return 0
	for player_id: int in _cats:
		if _cats[player_id] == attacker:
			return player_id
	return net.local_id()


func _update_wave_hud() -> void:
	if _wave_label == null:
		return
	var is_boss_wave := _wave_level > 0 and _wave_level % BOSS_EVERY == 0
	if _prep.is_active():
		_wave_label.text = "WAVE %d CLEARED  NEXT IN %d%s" % [_wave_level, ceili(_prep.left), "  E: SKIP" if is_authoritative() else ""]
	elif _wave_banner_left > 0.0:
		_wave_label.text = "BOSS WAVE %d STARTING" % _wave_level if is_boss_wave else "WAVE %d STARTING" % _wave_level
	else:
		_wave_label.text = "%s %d  SPIRITS %d/%d" % [
			"BOSS" if is_boss_wave else "WAVE", _wave_level, _wave_defeated, _wave_total,
		]
	_update_boss_bar()


func _update_boss_bar() -> void:
	var boss: SpiritEnemy
	for spirit: Variant in _enemies.values():
		if is_instance_valid(spirit) and (spirit as SpiritEnemy).boss:
			boss = spirit
	_boss_bar.visible = boss != null
	if boss != null:
		_boss_bar_fill.size.x = BOSS_BAR_SIZE.x * clampf(boss.health.health / boss.health.max_health, 0.0, 1.0)


func nearest_living_cat(from: Vector2) -> CatController:
	var nearest: CatController
	var best := INF
	var cats: Array[CatController] = []
	if net == null:
		cats.append(_player)
	else:
		for cat_value: Variant in _cats.values():
			if cat_value is CatController:
				cats.append(cat_value)
	for cat: CatController in cats:
		var vitals := cat.get_node("Vitals") as CatVitals
		if vitals.is_dead() or not cat.visible:
			continue
		var distance := from.distance_squared_to(cat.global_position)
		if distance < best:
			nearest = cat
			best = distance
	return nearest


func enemy_attack(cat: CatController, damage: float, origin: Vector2) -> void:
	if not is_authoritative() or cat == null:
		return
	(cat.get_node("Hurtbox") as CatHurtbox).take_hit(damage, origin, null)


func spawn_animal_food(item_id: String, position: Vector2, chance: float) -> void:
	if not is_authoritative() or randf() >= chance:
		return
	_spawn_drop(item_id, position)


func _spawn_drop(item_id: String, position: Vector2) -> void:
	if ItemCatalog.get_item(item_id).is_empty():
		return
	var id := _next_drop_id
	_next_drop_id += 1
	var resting := on_ground(position + Vector2(0.0, -6.0)) + Vector2(0.0, -7.0)
	_create_drop(id, item_id, resting)
	if net != null:
		net.send_event(&"loot_spawn", {"drop_id": id, "item_id": item_id, "position": resting})


func _create_drop(id: int, item_id: String, position: Vector2) -> void:
	var drop := DROP_SCENE.instantiate() as LootDrop
	drop.setup(self, id, item_id)
	drop.position = position
	_item_drops.add_child(drop)
	_drops[id] = drop


func _receive_loot_spawn(data: Dictionary) -> void:
	var id: Variant = data.get("drop_id")
	var item_id: Variant = data.get("item_id")
	var position: Variant = data.get("position")
	if id is int and item_id is String and not ItemCatalog.get_item(item_id).is_empty() \
			and position is Vector2 and not _drops.has(id):
		_create_drop(id, item_id, position)


func request_collect_drop(id: int) -> void:
	if not _drops.has(id) or _pending_pickups.has(id):
		return
	var cat := local_player_cat()
	var drop := _drops[id] as LootDrop
	if cat == null or cat.global_position.distance_to(drop.global_position) > 24.0:
		return
	if profile != null and not profile.inventory.can_add_item(drop.item_id):
		return
	if net != null and not net.is_host():
		_pending_pickups[id] = true
		get_tree().create_timer(0.6).timeout.connect(func() -> void: _pending_pickups.erase(id))
		net.send_event(&"loot_request", {"drop_id": id}, NetSession.HOST_ID)
	else:
		_collect_drop(net.local_id() if net != null else 0, id)


func _handle_loot_request(sender_id: int, data: Dictionary) -> void:
	var id: Variant = data.get("drop_id")
	if id is int and net.players.has(sender_id):
		_collect_drop(sender_id, id)


func _collect_drop(player_id: int, id: int) -> void:
	if not is_authoritative() or not _drops.has(id):
		return
	var drop := _drops[id] as LootDrop
	var cat := _player if player_id == NetSession.HOST_ID or net == null else _cats.get(player_id) as CatController
	if cat == null or cat.global_position.distance_to(drop.global_position) > 24.0:
		return
	var item_id := drop.item_id
	_remove_drop(id)
	if net != null:
		net.send_event(&"loot_taken", {"drop_id": id})
		if player_id != net.local_id():
			net.send_event(&"loot_grant", {"item_id": item_id}, player_id)
		else:
			_grant_item(item_id)
	else:
		_grant_item(item_id)


func _remove_drop(id: int) -> void:
	if not _drops.has(id):
		return
	(_drops[id] as LootDrop).queue_free()
	_drops.erase(id)


func _grant_item(item_id: String) -> void:
	if profile == null or not profile.inventory.add_item(item_id):
		return
	if ItemCatalog.is_equipment(item_id):
		_apply_local_equipment()
	_save_inventory()
	_inventory.refresh_items()


func _save_inventory() -> void:
	if profile == null:
		return
	if not ProfileStore.save_profile(profile, profile_path):
		push_error("Could not save player inventory to %s" % profile_path)


func _apply_local_equipment() -> void:
	(_player.get_node("Equipment") as CatEquipment).bind(profile.inventory if profile != null else PlayerInventory.new())
	_send_equipment_snapshot()


func _send_equipment_snapshot() -> void:
	if net == null or net.is_host() or profile == null:
		return
	net.send_event(&"equipment_state", {"inventory": profile.inventory.to_dict()}, NetSession.HOST_ID)


func _receive_equipment_state(sender_id: int, data: Dictionary) -> void:
	if not _cats.has(sender_id):
		return
	var serialized: Variant = data.get("inventory")
	if not serialized is Dictionary:
		return
	var inventory := PlayerInventory.from_dict(serialized)
	((_cats[sender_id] as CatController).get_node("Equipment") as CatEquipment).bind(inventory)


func _on_inventory_opened() -> void:
	_cat_input.input_enabled = false


func _on_inventory_closed() -> void:
	_cat_input.input_enabled = true


func _unhandled_input(event: InputEvent) -> void:
	# "pause" doubles as "back to the hub" until a real pause/menu flow exists.
	if event.is_action_pressed(&"pause"):
		exit_requested.emit()
	elif event.is_action_pressed(&"interact") and is_authoritative() and _prep.skip():
		_start_wave(_wave_level + 1)
