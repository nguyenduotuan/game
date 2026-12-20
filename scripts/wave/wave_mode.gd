class_name WaveMode
extends Node2D
## Infinite: survive ever harder waves in the forest map. Enemies walk in from the forest or fall onto the ledges. Every run level (run experience from
## kills, separate from the profile's general experience) offers three cards (RunCatalog);
## the cards live in a RunBuild for this run only. The profile level decides how many ability
## slots the build has (LevelRewards.skill_slots, claimed level rewards).
##
## This node owns the lifecycle: spawning waves (WaveRules), run experience, the card draft
## (CardPicker, tree paused meanwhile), applying the build to the cat and the end of the run.
## Between waves the player gets WavePrep.SECONDS of preparation time and may skip it (interact).
## Main sets `race` and `profile` before the mode enters the tree.

signal exit_requested
signal results_ready(stats: MatchStats, wave_reached: int)

const LOCAL_ID := 0
## Seconds the fallen cat's banner is shown before the results screen opens.
const RESULTS_DELAY := 1.8
const CAT_SCENE: PackedScene = preload("res://scenes/player/cat.tscn")
const VITALS_HUD_SCENE: PackedScene = preload("res://scenes/ui/vitals_hud.tscn")
const TOUCH_SCENE: PackedScene = preload("res://scenes/ui/touch_controls.tscn")
const MAP_SCENE: PackedScene = preload("res://scenes/world/forest_map.tscn")
const FIRST_BREAK := 2.5
const MAX_ALIVE := 24
const CLEAR_HEAL_FRACTION := 0.25
const BASE_MAX_HEALTH := 100.0
## Enemies that fall below the map (out of a pond bed, say) are removed.
const LOST_BELOW := 120.0

enum Phase { BREAK, SPAWNING, FIGHTING, OVER }

var race: CatRace
var profile: PlayerProfile
## Where the profile is saved (Main sets it; tests use a scratch file).
var profile_path: String = ProfileStore.DEFAULT_PATH
## The hosted party this run is played in, or null for a solo run.
var net: NetSession

var build: RunBuild
## Kills, damage and deaths of the run, shown on the results screen.
var stats := MatchStats.new([LOCAL_ID])
var wave: int = 0
var _wave_players: int = 1
var run_level: int = 1
var run_xp: int = 0
var phase: Phase = Phase.BREAK
var rng := RandomNumberGenerator.new()

var cat: CatController
var caster: ElementalCaster

var _map: ForestMap
var _camera: Camera2D
var _enemies: Node2D
var _vitals: CatVitals
var _hurtbox: CatHurtbox
var _race_state: CatRaceState
var _hud: WaveHud
var _touch: TouchControls
var _picker: CardPicker
var _queue: Array[StringName] = []
var _prep := WavePrep.new()
var _spawn_index: int = 0
var _spawn_wait: float = 0.0
var _pending_picks: int = 0
var _base_regen: float = 0.0
var _combat: NetCombat
var _cats: Dictionary = {}
var _builds: Dictionary = {}
var _casters: Dictionary = {}
var _vitals_by_id: Dictionary = {}
var _hurtboxes: Dictionary = {}
var _race_states: Dictionary = {}
var _base_regens: Dictionary = {}
var _entries: Array[ResultsEntry] = []
var _downed: Dictionary = {}
var _enemies_by_id: Dictionary = {}
var _next_enemy_id: int = 1
var _enemy_sync_left: float = 0.0
var _finished: bool = false


func _ready() -> void:
	rng.randomize()
	var ids: Array[int] = [LOCAL_ID]
	if net != null:
		ids = net.player_ids()
	stats = MatchStats.new(ids)
	_map = MAP_SCENE.instantiate() as ForestMap
	add_child(_map)
	move_child(_map, 0)
	if net == null or net.is_host():
		_prep.begin(FIRST_BREAK)
	_enemies = Node2D.new()
	_enemies.name = "Enemies"
	add_child(_enemies)
	_build_cat()
	if net != null:
		_setup_party()
	_build_camera()
	_build_ui()
	_apply_build()
	_hud.show_banner("SURVIVE!", 2.0)


func _exit_tree() -> void:
	if is_inside_tree():
		get_tree().paused = false


func _build_cat() -> void:
	build = RunBuild.new(LevelRewards.skill_slots(profile))
	cat = CAT_SCENE.instantiate() as CatController
	add_child(cat)
	cat.global_position = _map.player_start
	_race_state = cat.get_node("Race") as CatRaceState
	_race_state.apply(race if race != null else RaceCatalog.default_race())
	_base_regen = _race_state.vitals.regen_per_second
	_vitals = cat.get_node("Vitals") as CatVitals
	_vitals.hunger_enabled = false
	if net == null:
		_vitals.died.connect(_on_cat_died)
	_hurtbox = cat.get_node("Hurtbox") as CatHurtbox
	var attack := cat.get_node("Attack") as CatAttack
	if net == null:
		_hurtbox.hit_applying.connect(func(loss: float, _attacker: Node) -> void:
			stats.record_hit(local_id(), MatchStats.NO_ATTACKER, loss, Time.get_ticks_msec()))
		attack.damage_dealt.connect(func(amount: float) -> void: stats.record_damage_dealt(local_id(), amount))
	attack.build = build
	cat.get_node("Abilities").process_mode = Node.PROCESS_MODE_DISABLED # cards replace the race moves
	caster = ElementalCaster.new()
	caster.name = "Elemental"
	cat.add_child(caster)
	caster.setup(build, cat, cat.get_node("Visual") as Node2D, attack, _vitals)
	(cat.get_node("NameTag") as CatNameTag).show_name(profile.display_name if profile != null else PlayerProfile.DEFAULT_NAME)
	if profile != null and net == null:
		var recorder := ProfileRecorder.new()
		recorder.store_path = profile_path
		add_child(recorder)
		recorder.bind(profile, _vitals, attack)
	elif profile != null:
		_vitals.restore_progress(profile.level, profile.xp)


func is_authoritative() -> bool:
	return net == null or net.is_host()


func local_id() -> int:
	return net.local_id() if net != null else LOCAL_ID


func player_id_for_cat(body: Node) -> int:
	for id: int in _cats:
		if _cats[id] == body:
			return id
	return MatchStats.NO_ATTACKER


func _setup_party() -> void:
	_combat = NetCombat.new()
	_combat.name = "NetCombat"
	add_child(_combat)
	_combat.setup(net)
	_combat.hits_enabled = net.friendly_fire
	var ids := net.player_ids()
	for index in ids.size():
		var id := ids[index]
		var local := id == net.local_id()
		var player_cat := cat if local else CAT_SCENE.instantiate() as CatController
		if not local:
			player_cat.get_node("LocalInput").free()
			player_cat.position = _map.player_start
			add_child(player_cat)
			var player_race := net.race_of(id)
			if player_race != null:
				(player_cat.get_node("Race") as CatRaceState).apply(player_race)
		player_cat.global_position = _map.player_start + Vector2((index - (ids.size() - 1) * 0.5) * 16.0, 0.0)
		var player_vitals := player_cat.get_node("Vitals") as CatVitals
		player_vitals.hunger_enabled = false
		var player_hurtbox := player_cat.get_node("Hurtbox") as CatHurtbox
		var player_race_state := player_cat.get_node("Race") as CatRaceState
		var player_build := build if local else RunBuild.new(RunCatalog.BASE_SLOTS)
		var player_caster := caster if local else ElementalCaster.new()
		if not local:
			player_caster.name = "Elemental"
			player_cat.add_child(player_caster)
			player_caster.setup(player_build, player_cat, player_cat.get_node("Visual") as Node2D,
					player_cat.get_node("Attack") as CatAttack, player_vitals)
			(player_cat.get_node("NameTag") as CatNameTag).show_name(str(net.players[id]["name"]))
		var attack := player_cat.get_node("Attack") as CatAttack
		attack.build = player_build
		player_cat.get_node("Abilities").process_mode = Node.PROCESS_MODE_DISABLED
		_cats[id] = player_cat
		_builds[id] = player_build
		_casters[id] = player_caster
		_vitals_by_id[id] = player_vitals
		_hurtboxes[id] = player_hurtbox
		_race_states[id] = player_race_state
		_base_regens[id] = player_race_state.vitals.regen_per_second
		if local:
			_vitals = player_vitals
			_hurtbox = player_hurtbox
			_race_state = player_race_state
			caster = player_caster
		player_caster.special_used.connect(_on_remote_special_used.bind(id))
		if net.is_host():
			player_vitals.died.connect(_on_party_cat_died.bind(id))
			player_hurtbox.hit_applying.connect(_on_party_cat_hit.bind(id))
			attack.damage_dealt.connect(_on_player_damage_dealt.bind(id))
		var race_of_player := net.race_of(id)
		_entries.append(ResultsEntry.new(id, str(net.players[id]["name"]), race_of_player,
				NetCombat.player_color(index, local)))
		_combat.register(id, player_cat, str(net.players[id]["name"]), NetCombat.player_color(index, local))
		_apply_player_build(id)
	net.game_event.connect(_on_net_event)
	net.player_left.connect(_on_player_left)
	if not net.is_host():
		net.send_event(&"wave_build", {"id": net.local_id(), "build": build.to_snapshot()}, NetSession.HOST_ID)


func _on_remote_special_used(id: int) -> void:
	if id == local_id() and net != null:
		net.send_event(&"wave_special")


func _on_party_cat_hit(loss: float, _attacker: Node, id: int) -> void:
	stats.record_hit(id, MatchStats.NO_ATTACKER, loss, Time.get_ticks_msec())


func _on_player_damage_dealt(amount: float, id: int) -> void:
	stats.record_damage_dealt(id, amount)


func _build_camera() -> void:
	_camera = Camera2D.new()
	_camera.limit_left = 0
	_camera.limit_top = 0
	_camera.limit_right = ForestMap.SIZE.x
	_camera.limit_bottom = ForestMap.SIZE.y
	add_child(_camera)
	_camera.global_position = cat.global_position


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var vitals_hud := VITALS_HUD_SCENE.instantiate() as VitalsHud
	layer.add_child(vitals_hud)
	vitals_hud.set_hunger_visible(false)
	vitals_hud.bind(_vitals)
	_hud = WaveHud.new()
	layer.add_child(_hud)
	_touch = TOUCH_SCENE.instantiate() as TouchControls
	layer.add_child(_touch)
	_touch.get_node("BagButton").visible = false
	_picker = CardPicker.new()
	_picker.chosen.connect(_on_card_chosen)
	layer.add_child(_picker)


func _physics_process(delta: float) -> void:
	var alive := _count_enemies()
	_camera.global_position = cat.global_position
	if net != null and not net.is_host():
		if phase == Phase.BREAK:
			_prep.tick(delta)
		_update_hud(alive)
		return
	match phase:
		Phase.BREAK:
			if _prep.tick(delta):
				_start_wave()
		Phase.SPAWNING:
			_spawn_wait -= delta
			if _spawn_wait <= 0.0 and alive < MAX_ALIVE:
				_spawn_enemy(_queue.pop_front(), _spawn_index, -1, Vector2.INF,
						_wave_players)
				_spawn_index += 1
				_spawn_wait = WaveRules.spawn_interval(wave)
			if _queue.is_empty():
				phase = Phase.FIGHTING
		Phase.FIGHTING:
			if alive == 0 and _queue.is_empty():
				_clear_wave()
	_sync_enemies(delta)
	_update_hud(alive)


func _update_hud(alive: int) -> void:
	_hud.update_run(wave, alive + _queue.size(), run_level, run_xp, WaveRules.run_xp_needed(run_level))
	_hud.update_prep(_prep.left if phase == Phase.BREAK else 0.0,
			phase == Phase.BREAK and _prep.is_active() and (net == null or net.is_host()))
	_touch.set_interact_visible(phase == Phase.BREAK and _prep.is_active() and (net == null or net.is_host()))
	_hud.update_cards(build, caster.cooldown_left())


func _unhandled_input(event: InputEvent) -> void:
	# "pause" doubles as "leave" until a real pause menu exists.
	if event.is_action_pressed(&"pause"):
		exit_requested.emit()
	elif event.is_action_pressed(&"interact") and phase == Phase.BREAK and _prep.is_active() \
			and (net == null or net.is_host()) and _prep.skip():
		_start_wave()


# --- Waves --------------------------------------------------------------------------------------

func _start_wave() -> void:
	if net != null and not net.is_host():
		return
	wave += 1
	_wave_players = _cats.size() if net != null else 1
	_queue = WaveRules.kinds_for_wave(wave, _wave_players)
	_spawn_wait = 0.0
	phase = Phase.SPAWNING
	if net != null:
		net.send_event(&"wave_start", {"wave": wave})
	_hud.show_banner("WAVE %d" % wave, 2.0)


func _spawn_enemy(kind: StringName, index: int, id: int = -1, position: Vector2 = Vector2.INF,
		players: int = 1) -> WaveEnemy:
	var enemy := WaveEnemy.new()
	enemy.kind = kind
	enemy.wave = wave
	enemy.players = players
	enemy.mode = self if net != null else null
	enemy.enemy_id = id if id >= 0 else _next_enemy_id
	_next_enemy_id = maxi(_next_enemy_id, enemy.enemy_id + 1)
	enemy.position = _spawn_position(index) if position == Vector2.INF else position
	_enemies.add_child(enemy)
	_enemies_by_id[enemy.enemy_id] = enemy
	enemy.health.died.connect(_on_enemy_died.bind(enemy))
	enemy.health.died_from_status.connect(_on_status_kill)
	enemy.health.health_changed.connect(_on_enemy_health_changed.bind(enemy.enemy_id))
	if net != null and net.is_host():
		net.send_event(&"enemy_spawn", {
			"id": enemy.enemy_id,
			"kind": str(kind),
			"wave": wave,
			"players": players,
			"position": enemy.global_position,
		})
	return enemy


## Enemies walk in from the forest beyond the screen edge; every third one falls onto a ledge.
func _spawn_position(index: int) -> Vector2:
	if ForestMap.is_sky_drop(index):
		return _map.sky_drop_position(index, cat.global_position.x)
	return _map.walk_in_position(index, cat.global_position.x)


## Counts the living enemies and removes the ones that fell out of the map.
func _count_enemies() -> int:
	var count := 0
	for node in _enemies.get_children():
		var enemy := node as WaveEnemy
		if enemy == null or enemy.is_queued_for_deletion():
			continue
		if enemy.global_position.y > ForestMap.SIZE.y + LOST_BELOW:
			if net != null and not net.is_host():
				count += 1
				continue
			if net != null and net.is_host():
				net.send_event(&"enemy_removed", {"id": enemy.enemy_id, "attacker": MatchStats.NO_ATTACKER})
				_enemies_by_id.erase(enemy.enemy_id)
			else:
				_enemies_by_id.erase(enemy.enemy_id)
			enemy.queue_free()
			continue
		count += 1
	return count


func _clear_wave() -> void:
	if net != null and not net.is_host():
		return
	phase = Phase.BREAK
	_prep.begin()
	if profile != null:
		profile.record_infinite_completed()
	if net == null:
		_vitals.heal(_vitals.max_health * CLEAR_HEAL_FRACTION)
	else:
		for vitals: CatVitals in _vitals_by_id.values():
			vitals.heal(vitals.max_health * CLEAR_HEAL_FRACTION)
	_hud.show_banner("WAVE %d CLEARED" % wave, 2.5)
	if net != null:
		net.send_event(&"wave_clear", {"wave": wave})
		net.send_event(&"wave_prep", {"seconds": WavePrep.SECONDS})


func _on_enemy_died(_health: EnemyHealth, enemy: WaveEnemy) -> void:
	if net != null and not net.is_host():
		return
	var attacker_id := enemy.health.last_attacker_id
	if net == null:
		attacker_id = LOCAL_ID
	stats.record_kill(attacker_id)
	if net != null:
		net.send_event(&"enemy_removed", {
			"id": enemy.enemy_id,
			"attacker": attacker_id,
			"run_xp": enemy.run_xp,
			"xp": enemy.health.xp_reward,
			"status_kill": enemy.health.killed_by_status,
		})
	_award_kill(attacker_id, enemy.run_xp, enemy.health.xp_reward, enemy.health.killed_by_status)
	_enemies_by_id.erase(enemy.enemy_id)


## A burn or poison killed it: the claw never reported the kill, so reward the cat here.
func _on_status_kill(health: EnemyHealth) -> void:
	if net == null:
		_vitals.add_xp(health.xp_reward)


func _award_kill(attacker_id: int, run_reward: int, xp_reward: int, status_kill: bool) -> void:
	if net != null and net.is_host() and status_kill and _vitals_by_id.has(attacker_id):
		(_vitals_by_id[attacker_id] as CatVitals).add_xp(xp_reward)
	if attacker_id != local_id():
		return
	_add_run_xp(run_reward)
	if net == null:
		return
	if not net.is_host():
		_vitals.add_xp(xp_reward)
	if profile != null:
		profile.record_kill()
		profile.record_progress(_vitals.level, _vitals.xp)
		ProfileStore.save_profile(profile, profile_path)


func _on_enemy_health_changed(current: float, id: int) -> void:
	if net != null and net.is_host():
		net.send_event(&"enemy_health", {"id": id, "health": current})


func enemy_attack_started(id: int) -> void:
	if net != null and net.is_host():
		net.send_event(&"enemy_attack", {"id": id})


func enemy_attack(enemy: WaveEnemy, target: CatController, damage: float) -> void:
	if not is_authoritative():
		return
	var hurtbox := target.get_node_or_null("Hurtbox") as CatHurtbox
	if hurtbox == null or not hurtbox.can_be_hit():
		return
	hurtbox.take_hit(damage, enemy.global_position, enemy)


func _sync_enemies(delta: float) -> void:
	if net == null or not net.is_host():
		return
	_enemy_sync_left -= delta
	if _enemy_sync_left > 0.0:
		return
	_enemy_sync_left = 0.15
	var positions: Dictionary = {}
	for id: int in _enemies_by_id:
		var enemy := _enemies_by_id[id] as WaveEnemy
		if is_instance_valid(enemy) and not enemy.is_queued_for_deletion():
			positions[id] = enemy.global_position
	net.send_event(&"enemy_positions", {"positions": positions})


func _on_party_cat_died(id: int) -> void:
	if _finished or _downed.has(id):
		return
	_downed[id] = true
	stats.record_death(id, MatchStats.NO_ATTACKER, Time.get_ticks_msec())
	net.send_event(&"down", {"id": id})
	_present_down(id)
	_finish_if_wiped()


func _present_down(id: int) -> void:
	if not _cats.has(id):
		return
	var player_cat := _cats[id] as CatController
	CombatFx.spark(self, player_cat.global_position, true)
	_picker.visible = false
	if profile != null and id == local_id():
		profile.record_death()
		ProfileStore.save_profile(profile, profile_path)
	(_hurtboxes[id] as CatHurtbox).alive = false
	player_cat.process_mode = Node.PROCESS_MODE_DISABLED
	player_cat.visible = false


func _finish_if_wiped() -> void:
	if _finished or _cats.is_empty():
		return
	for id: int in _cats:
		if not _downed.has(id):
			return
	_finished = true
	phase = Phase.OVER
	net.send_event(&"over", {"wave": wave, "totals": stats.totals})
	get_tree().create_timer(RESULTS_DELAY).timeout.connect(func() -> void:
		if is_inside_tree():
			results_ready.emit(stats, wave))


func _on_player_left(id: int) -> void:
	if not _cats.has(id):
		return
	net.send_event(&"left", {"id": id})
	_remove_party_cat(id)
	_finish_if_wiped()


func _remove_party_cat(id: int) -> void:
	_combat.unregister(id)
	(_cats[id] as CatController).queue_free()
	_cats.erase(id)
	_builds.erase(id)
	_casters.erase(id)
	_vitals_by_id.erase(id)
	_hurtboxes.erase(id)
	_race_states.erase(id)
	_base_regens.erase(id)


func _on_net_event(sender_id: int, kind: StringName, data: Dictionary) -> void:
	if kind == &"attack":
		if net.is_host() and sender_id != net.local_id() and _cats.has(sender_id):
			(_cats[sender_id] as CatController).attack_requested = true
		return
	if kind == &"wave_build":
		var player_id: Variant = data.get("id")
		var snapshot := RunBuild.from_snapshot(data.get("build"))
		if player_id is int and player_id == sender_id and _cats.has(player_id) and snapshot != null:
			_builds[player_id] = snapshot
			(_cats[player_id].get_node("Attack") as CatAttack).build = snapshot
			_apply_player_build(player_id)
		return
	if kind == &"wave_special":
		if _casters.has(sender_id):
			(_casters[sender_id] as ElementalCaster).use_special()
		return
	if net.is_host():
		return
	if sender_id != NetSession.HOST_ID:
		return
	match kind:
		&"wave_start":
			_receive_wave_start(data)
		&"wave_clear":
			phase = Phase.BREAK
			_hud.show_banner("WAVE %d CLEARED" % int(data.get("wave", wave)), 2.5)
			if profile != null:
				profile.record_infinite_completed()
				ProfileStore.save_profile(profile, profile_path)
		&"wave_prep":
			var seconds: Variant = data.get("seconds")
			if (seconds is float or seconds is int) and seconds > 0.0 and seconds <= WavePrep.SECONDS:
				_prep.begin(float(seconds))
		&"enemy_spawn":
			_receive_enemy_spawn(data)
		&"enemy_health":
			_receive_enemy_health(data)
		&"enemy_positions":
			_receive_enemy_positions(data)
		&"enemy_removed":
			_receive_enemy_removed(data)
		&"enemy_attack":
			var enemy_id: Variant = data.get("id")
			if enemy_id is int and _enemies_by_id.has(enemy_id):
				(_enemies_by_id[enemy_id] as WaveEnemy).play_attack()
		&"down":
			var down_id: Variant = data.get("id")
			if down_id is int and _cats.has(down_id) and not _downed.has(down_id):
				_downed[down_id] = true
				(_vitals_by_id[down_id] as CatVitals).mirror_health(0.0)
				_present_down(down_id)
		&"over":
			if data.get("wave") is int and not _finished:
				_finished = true
				phase = Phase.OVER
				stats.apply_received(data.get("totals"))
				get_tree().create_timer(RESULTS_DELAY).timeout.connect(func() -> void:
					if is_inside_tree():
						results_ready.emit(stats, int(data["wave"])))
		&"left":
			var left_id: Variant = data.get("id")
			if left_id is int:
				_remove_party_cat(left_id)


func _receive_wave_start(data: Dictionary) -> void:
	var new_wave: Variant = data.get("wave")
	if not new_wave is int or new_wave < 1:
		return
	wave = new_wave
	phase = Phase.SPAWNING
	_prep.cancel()
	_hud.show_banner("WAVE %d" % wave, 2.0)


func _receive_enemy_spawn(data: Dictionary) -> void:
	var id: Variant = data.get("id")
	var kind: Variant = data.get("kind")
	var enemy_wave: Variant = data.get("wave")
	var players: Variant = data.get("players")
	var position: Variant = data.get("position")
	if not id is int or id < 0 or not (kind is String or kind is StringName) \
			or not enemy_wave is int or enemy_wave != wave or not players is int \
			or players < 1 or players > SessionConfig.MAX_PLAYERS or not position is Vector2 \
			or not WaveRules.KINDS.has(StringName(str(kind))) or _enemies_by_id.has(id):
		return
	_spawn_enemy(StringName(str(kind)), id, id, position, players)


func _receive_enemy_health(data: Dictionary) -> void:
	var id: Variant = data.get("id")
	var health: Variant = data.get("health")
	if id is int and _enemies_by_id.has(id) and (health is int or health is float):
		(_enemies_by_id[id] as WaveEnemy).health.mirror_health(float(health))


func _receive_enemy_positions(data: Dictionary) -> void:
	var positions: Variant = data.get("positions")
	if not positions is Dictionary:
		return
	for id: Variant in positions:
		var position: Variant = positions[id]
		if id is int and position is Vector2 and _enemies_by_id.has(id):
			(_enemies_by_id[id] as WaveEnemy).apply_remote_position(position)


func _receive_enemy_removed(data: Dictionary) -> void:
	var id: Variant = data.get("id")
	if not id is int:
		return
	var enemy := _enemies_by_id.get(id) as WaveEnemy
	if enemy == null:
		return
	var attacker: Variant = data.get("attacker", MatchStats.NO_ATTACKER)
	var run_reward: Variant = data.get("run_xp")
	var xp_reward: Variant = data.get("xp")
	var status_kill := bool(data.get("status_kill", false))
	if attacker is int and run_reward is int and xp_reward is int:
		_award_kill(attacker, run_reward, xp_reward, status_kill)
	enemy.queue_free()
	_enemies_by_id.erase(id)


func result_entries() -> Array[ResultsEntry]:
	if net == null:
		var player_name := profile.display_name if profile != null else PlayerProfile.DEFAULT_NAME
		return [ResultsEntry.new(LOCAL_ID, player_name, _race_state.race, PvpMatch.LOCAL_COLOR)]
	return _entries


# --- Run level and cards -------------------------------------------------------------------

func _add_run_xp(amount: int) -> void:
	run_xp += amount
	while run_xp >= WaveRules.run_xp_needed(run_level):
		run_xp -= WaveRules.run_xp_needed(run_level)
		run_level += 1
		_pending_picks += 1
	_offer_cards()


func _offer_cards() -> void:
	while _pending_picks > 0 and not _picker.visible and phase != Phase.OVER:
		var choices := build.draft(RunCatalog.OFFER_COUNT, rng)
		if choices.is_empty():
			_pending_picks = 0 # everything is maxed
			return
		if net == null:
			get_tree().paused = true
		else:
			cat.process_mode = Node.PROCESS_MODE_DISABLED
			_hurtbox.alive = false
		_picker.open(choices, build, run_level - _pending_picks + 1)
		return


func _on_card_chosen(id: StringName) -> void:
	build.pick(id)
	_pending_picks -= 1
	_apply_build()
	if net == null:
		get_tree().paused = false
	else:
		if not _downed.has(local_id()):
			_hurtbox.alive = true
			cat.process_mode = Node.PROCESS_MODE_INHERIT
		net.send_event(&"wave_build", {"id": local_id(), "build": build.to_snapshot()})
	_offer_cards.call_deferred()


## Puts the build's numbers onto the cat's nodes.
func _apply_build() -> void:
	if net == null:
		var previous_max := _vitals.max_health
		_vitals.max_health = BASE_MAX_HEALTH * build.max_health_multiplier()
		_vitals.heal(_vitals.max_health - previous_max)
		_vitals.regen_per_second = _base_regen + build.regen_bonus()
		cat.speed_multiplier = _race_state.race.stats.speed_multiplier() * build.move_speed_multiplier()
		_hurtbox.incoming_multiplier = build.damage_taken_multiplier()
		caster.refresh_form()
	else:
		_apply_player_build(local_id())


func _apply_player_build(id: int) -> void:
	var player_cat := _cats.get(id) as CatController
	var player_build := _builds.get(id) as RunBuild
	var player_vitals := _vitals_by_id.get(id) as CatVitals
	var player_race_state := _race_states.get(id) as CatRaceState
	var player_hurtbox := _hurtboxes.get(id) as CatHurtbox
	var player_caster := _casters.get(id) as ElementalCaster
	if player_cat == null or player_build == null or player_vitals == null or player_race_state == null \
			or player_hurtbox == null or player_caster == null:
		return
	var previous_max := player_vitals.max_health
	player_vitals.max_health = BASE_MAX_HEALTH * player_build.max_health_multiplier()
	player_vitals.heal(player_vitals.max_health - previous_max)
	player_vitals.regen_per_second = float(_base_regens[id]) + player_build.regen_bonus()
	player_cat.speed_multiplier = player_race_state.race.stats.speed_multiplier() * player_build.move_speed_multiplier()
	player_hurtbox.incoming_multiplier = player_build.damage_taken_multiplier()
	player_caster.refresh_form()


# --- End of the run ----------------------------------------------------------------------------

func _on_cat_died() -> void:
	if phase == Phase.OVER:
		return
	phase = Phase.OVER
	stats.record_death(LOCAL_ID, MatchStats.NO_ATTACKER, Time.get_ticks_msec())
	CombatFx.spark(self, cat.global_position, true)
	_hurtbox.alive = false
	cat.process_mode = Node.PROCESS_MODE_DISABLED
	cat.visible = false
	_hud.show_banner("FELL AT WAVE %d" % wave, 0.0)
	get_tree().create_timer(RESULTS_DELAY).timeout.connect(_emit_results)


func _emit_results() -> void:
	if is_inside_tree():
		results_ready.emit(stats, wave)
