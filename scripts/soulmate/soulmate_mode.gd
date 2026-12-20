class_name SoulmateMode
extends Node2D
## Host-authoritative two-player platform levels. Cat movement and attacks use the shared
## player/combat components; this mode owns its level rules, hazards and heart objective.

signal exit_requested
signal completed(stats: Dictionary)

const CAT_SCENE: PackedScene = preload("res://scenes/player/cat.tscn")
const TOUCH_CONTROLS_SCENE: PackedScene = preload("res://scenes/ui/touch_controls.tscn")
const HEART_TEXTURE: Texture2D = preload("res://assets/ui/icon_heart.png")
const STAGE_WIDTH := 920.0
const STAGE_HEIGHT := 270.0
const HEART_RADIUS := 38.0
const HAZARD_COOLDOWN := 0.85
const HEALTH_SYNC_SECONDS := 0.25
const PROJECTILE_SPEED := 125.0
const LEVELS: Array[Dictionary] = [
	{
		"name": "Cinder Bridge",
		"background": Color(0.16, 0.12, 0.2),
		"solids": [
			Rect2(0, 222, 220, 48), Rect2(296, 222, 172, 48), Rect2(558, 222, 362, 48),
			Rect2(334, 120, 18, 102), Rect2(352, 120, 96, 10), Rect2(500, 177, 68, 10),
		],
		"lava": [Rect2(220, 222, 76, 48), Rect2(468, 222, 90, 48)],
		"spikes": [Rect2(620, 212, 52, 10)],
		"turrets": [Vector2(402, 108), Vector2(704, 206)],
	},
	{
		"name": "Moonlit Mill",
		"background": Color(0.1, 0.19, 0.22),
		"solids": [
			Rect2(0, 222, 190, 48), Rect2(264, 222, 182, 48), Rect2(522, 222, 398, 48),
			Rect2(190, 138, 18, 84), Rect2(208, 138, 92, 10), Rect2(340, 174, 76, 10),
			Rect2(470, 120, 18, 102), Rect2(488, 120, 104, 10), Rect2(630, 163, 76, 10),
		],
		"lava": [Rect2(190, 222, 74, 48), Rect2(446, 222, 76, 48)],
		"spikes": [Rect2(302, 212, 42, 10), Rect2(730, 212, 48, 10)],
		"turrets": [Vector2(278, 124), Vector2(652, 149)],
	},
	{
		"name": "Heart's Gate",
		"background": Color(0.22, 0.13, 0.17),
		"solids": [
			Rect2(0, 222, 176, 48), Rect2(252, 222, 220, 48), Rect2(552, 222, 368, 48),
			Rect2(176, 152, 18, 70), Rect2(194, 152, 76, 10), Rect2(318, 112, 18, 110),
			Rect2(336, 112, 94, 10), Rect2(486, 172, 18, 50), Rect2(504, 172, 88, 10),
			Rect2(646, 132, 18, 90), Rect2(664, 132, 84, 10),
		],
		"lava": [Rect2(176, 222, 76, 48), Rect2(472, 222, 80, 48)],
		"spikes": [Rect2(360, 212, 46, 10), Rect2(592, 212, 48, 10)],
		"turrets": [Vector2(232, 142), Vector2(380, 102), Vector2(706, 122)],
	},
]


class EnemyTarget:
	extends Hittable

	var mode: SoulmateMode
	var enemy_id: int
	var max_health: float = 20.0
	var health: float = 20.0

	func can_be_hit() -> bool:
		return health > 0.0

	func take_hit(damage: float, _attacker_position: Vector2, _attacker: Node = null) -> bool:
		if mode == null or not mode.net.is_host() or not can_be_hit():
			return false
		health = maxf(0.0, health - damage)
		mode._enemy_health_changed(enemy_id, health)
		return health <= 0.0


var race: CatRace
var profile: PlayerProfile
var net: NetSession

var _cats: Dictionary = {}
var _combat: NetCombat
var _level_root: Node2D
var _camera: Camera2D
var _hud: Label
var _touch_controls: TouchControls
var _stage_index: int = 0
var _heart_position: Vector2
var _background: Color
var _hazards: Array[Dictionary] = []
var _enemy_targets: Dictionary = {}
var _turret_positions: Dictionary = {}
var _turret_timers: Dictionary = {}
var _projectiles: Array[Dictionary] = []
var _ready_players: Dictionary = {}
var _ready_count: int = 0
var _hazard_timers: Dictionary = {}
var _respawning: Dictionary = {}
var _elapsed_seconds: float = 0.0
var _health_sync_left: float = 0.0
var _deaths: int = 0
var _enemies_defeated: int = 0
var _finished: bool = false


func _ready() -> void:
	if net == null or not net.is_active() or net.player_ids().size() != 2:
		push_error("Soulmate requires an active two-player LAN party.")
		call_deferred("_request_exit")
		return
	_setup_cats()
	_setup_camera()
	_setup_hud()
	_build_level(_stage_index)
	net.game_event.connect(_on_net_event)
	net.player_left.connect(_on_player_left)


func _request_exit() -> void:
	exit_requested.emit()


func _setup_cats() -> void:
	_combat = NetCombat.new()
	_combat.name = "NetCombat"
	add_child(_combat)
	_combat.hits_enabled = false
	_combat.setup(net)
	var ids := net.player_ids()
	for index in ids.size():
		var id := ids[index]
		var cat := CAT_SCENE.instantiate() as CatController
		if id != net.local_id():
			(cat.get_node("LocalInput") as LocalCatInput).free()
		cat.wall_climb_enabled = true
		cat.collision_mask = 3
		var vitals := cat.get_node("Vitals") as CatVitals
		vitals.hunger_enabled = false
		(cat.get_node("Hurtbox") as CatHurtbox).alive = false
		if net.is_host():
			vitals.died.connect(_respawn_cat.bind(id))
		add_child(cat)
		var cat_race := net.race_of(id)
		if cat_race != null:
			(cat.get_node("Race") as CatRaceState).apply(cat_race)
		_cats[id] = cat
		_combat.register(id, cat, str(net.players[id]["name"]), NetCombat.player_color(index, id == net.local_id()))


func _setup_camera() -> void:
	_camera = Camera2D.new()
	_camera.limit_left = 0
	_camera.limit_top = 0
	_camera.limit_right = int(STAGE_WIDTH)
	_camera.limit_bottom = int(STAGE_HEIGHT)
	add_child(_camera)
	_camera.make_current()


func _setup_hud() -> void:
	var canvas := CanvasLayer.new()
	canvas.name = "UI"
	add_child(canvas)
	_hud = Label.new()
	_hud.position = Vector2(8, 6)
	_hud.add_theme_font_size_override(&"font_size", 8)
	_hud.add_theme_color_override(&"font_color", Color(1.0, 0.91, 0.7))
	canvas.add_child(_hud)
	_touch_controls = TOUCH_CONTROLS_SCENE.instantiate() as TouchControls
	canvas.add_child(_touch_controls)


func _build_level(level_index: int) -> void:
	if _level_root != null:
		_level_root.queue_free()
	_level_root = Node2D.new()
	_level_root.name = "Level%d" % (level_index + 1)
	_level_root.z_index = -1
	add_child(_level_root)
	_stage_index = level_index
	var definition: Dictionary = LEVELS[_stage_index]
	_background = definition["background"]
	_heart_position = Vector2(STAGE_WIDTH - 54.0, 196.0)
	_hazards.clear()
	_enemy_targets.clear()
	_turret_positions.clear()
	_turret_timers.clear()
	_projectiles.clear()
	_ready_players.clear()
	_ready_count = 0
	queue_redraw()
	var background := Polygon2D.new()
	background.position = Vector2(STAGE_WIDTH * 0.5, STAGE_HEIGHT * 0.5)
	background.polygon = _rectangle_points(Vector2(STAGE_WIDTH, STAGE_HEIGHT))
	background.color = _background
	background.z_index = -20
	_level_root.add_child(background)

	for rect: Rect2 in definition["solids"]:
		_add_solid(rect)
	for rect: Rect2 in definition["lava"]:
		_hazards.append({"rect": rect, "damage": 35.0})
		_add_visual_rect(rect, Color(0.95, 0.25, 0.08))
		_add_visual_rect(Rect2(rect.position.x, rect.position.y, rect.size.x, 5.0), Color(1.0, 0.72, 0.13))
	for rect: Rect2 in definition["spikes"]:
		_hazards.append({"rect": rect, "damage": 20.0})
		_add_spikes(rect)
	for index in definition["turrets"].size():
		var enemy_id: int = level_index * 10 + index
		var position: Vector2 = definition["turrets"][index]
		_add_turret(enemy_id, position)
		_turret_positions[enemy_id] = position
		_turret_timers[enemy_id] = 1.2 + index * 0.9
	for index in net.player_ids().size():
		var id := net.player_ids()[index]
		var cat := _cats[id] as CatController
		cat.global_position = Vector2(38.0 + index * 20.0, 221.0)
		cat.velocity = Vector2.ZERO
		var link := _combat.link_of(id)
		if link != null:
			link.reset()
	_update_hud()


func _add_solid(rect: Rect2) -> void:
	var body := StaticBody2D.new()
	body.position = rect.position + rect.size * 0.5
	body.collision_layer = 1
	var collision := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = rect.size
	collision.shape = shape
	body.add_child(collision)
	var visual := Polygon2D.new()
	visual.polygon = _rectangle_points(rect.size)
	visual.color = Color(0.29, 0.32, 0.29)
	body.add_child(visual)
	_level_root.add_child(body)
	_add_visual_rect(Rect2(rect.position, Vector2(rect.size.x, 3.0)), Color(0.58, 0.69, 0.5))


func _add_turret(enemy_id: int, position: Vector2) -> void:
	var body := Node2D.new()
	body.position = position
	var visual := Polygon2D.new()
	visual.polygon = PackedVector2Array([
		Vector2(-10, -8), Vector2(8, -8), Vector2(12, 0), Vector2(8, 8), Vector2(-10, 8),
	])
	visual.color = Color(0.7, 0.28, 0.4)
	body.add_child(visual)
	var target := EnemyTarget.new()
	target.mode = self
	target.enemy_id = enemy_id
	body.add_child(target)
	EntityBar.attach(body, target, -14.0, 16.0)
	_level_root.add_child(body)
	_enemy_targets[enemy_id] = target


func _add_visual_rect(rect: Rect2, color: Color) -> void:
	var visual := Polygon2D.new()
	visual.position = rect.position
	visual.position += rect.size * 0.5
	visual.polygon = _rectangle_points(rect.size)
	visual.color = color
	_level_root.add_child(visual)


func _add_spikes(rect: Rect2) -> void:
	var count := maxi(1, floori(rect.size.x / 12.0))
	for index in count:
		var spike := Polygon2D.new()
		spike.position = rect.position + Vector2(index * rect.size.x / count, 0)
		var width := rect.size.x / count
		spike.polygon = PackedVector2Array([Vector2(0, rect.size.y), Vector2(width * 0.5, 0), Vector2(width, rect.size.y)])
		spike.color = Color(0.78, 0.82, 0.68)
		_level_root.add_child(spike)


func _rectangle_points(size: Vector2) -> PackedVector2Array:
	var half := size * 0.5
	return PackedVector2Array([Vector2(-half.x, -half.y), Vector2(half.x, -half.y), Vector2(half.x, half.y), Vector2(-half.x, half.y)])


func _physics_process(delta: float) -> void:
	if _finished:
		return
	_elapsed_seconds += delta
	_update_camera()
	_update_hazards(delta)
	_update_turrets(delta)
	_update_projectiles(delta)
	_sync_health(delta)
	_update_ready_players()
	var local_id := net.local_id()
	_touch_controls.set_interact_visible(_is_near_heart(local_id))
	if Input.is_action_just_pressed(&"interact") and _is_near_heart(local_id):
		_request_heart_interaction()
	_update_hud()


func _update_camera() -> void:
	if _cats.is_empty():
		return
	var center := Vector2.ZERO
	for cat: CatController in _cats.values():
		center += cat.global_position
	_camera.global_position = center / float(_cats.size())


func _update_hazards(delta: float) -> void:
	if not net.is_host():
		return
	for id: int in net.player_ids():
		var cat := _cats.get(id) as CatController
		if cat == null or (_respawning.has(id) and _respawning[id]):
			continue
		if cat.global_position.y > STAGE_HEIGHT + 45.0:
			_deaths += 1
			_respawn_cat(id)
			continue
		var in_hazard := false
		for hazard: Dictionary in _hazards:
			var hazard_rect: Rect2 = hazard["rect"]
			if hazard_rect.has_point(cat.global_position + Vector2(0, -5)):
				in_hazard = true
				break
		var cooldown := float(_hazard_timers.get(id, 0.0)) - delta
		if in_hazard and cooldown <= 0.0:
			_damage_cat(id, 25.0)
			cooldown = HAZARD_COOLDOWN
		_hazard_timers[id] = cooldown if in_hazard else 0.0


func _update_turrets(delta: float) -> void:
	if not net.is_host():
		return
	for enemy_id: int in _turret_positions:
		var target := _enemy_targets[enemy_id] as EnemyTarget
		if not target.can_be_hit():
			continue
		var cooldown := float(_turret_timers[enemy_id]) - delta
		if cooldown <= 0.0:
			_fire_turret(enemy_id)
			cooldown = 2.3 + float(enemy_id % 3) * 0.35
		_turret_timers[enemy_id] = cooldown


func _fire_turret(enemy_id: int) -> void:
	var origin: Vector2 = _turret_positions[enemy_id]
	var nearest: CatController
	var nearest_distance := INF
	for cat: CatController in _cats.values():
		var distance := origin.distance_to(cat.global_position)
		if distance < nearest_distance:
			nearest = cat
			nearest_distance = distance
	if nearest == null:
		return
	var velocity := Vector2(signf(nearest.global_position.x - origin.x) * PROJECTILE_SPEED, 0.0)
	_spawn_projectile(origin, velocity)
	net.send_event(&"soulmate_shot", {"stage": _stage_index, "position": origin, "velocity": velocity})


func _spawn_projectile(position: Vector2, velocity: Vector2) -> void:
	_projectiles.append({"position": position, "velocity": velocity, "life": 4.0})
	queue_redraw()


func _update_projectiles(delta: float) -> void:
	for index in range(_projectiles.size() - 1, -1, -1):
		var projectile: Dictionary = _projectiles[index]
		var previous: Vector2 = projectile["position"]
		var next: Vector2 = previous + projectile["velocity"] * delta
		projectile["position"] = next
		projectile["life"] = float(projectile["life"]) - delta
		var hit := _projectile_hits_solid(previous, next)
		if net.is_host():
			for id: int in net.player_ids():
				var cat := _cats.get(id) as CatController
				if not hit and cat != null and _distance_to_segment(cat.global_position + Vector2(0, -5), previous, next) < 9.0:
					_damage_cat(id, 6.0)
					hit = true
					break
		if hit or float(projectile["life"]) <= 0.0 or next.x < -10.0 or next.x > STAGE_WIDTH + 10.0:
			_projectiles.remove_at(index)
	queue_redraw()


func _projectile_hits_solid(start: Vector2, finish: Vector2) -> bool:
	var query := PhysicsRayQueryParameters2D.create(start, finish, 1)
	return not get_world_2d().direct_space_state.intersect_ray(query).is_empty()


func _sync_health(delta: float) -> void:
	if not net.is_host():
		return
	_health_sync_left -= delta
	if _health_sync_left > 0.0:
		return
	_health_sync_left = HEALTH_SYNC_SECONDS
	var health: Dictionary = {}
	for id: int in net.player_ids():
		health[id] = (_cats[id].get_node("Vitals") as CatVitals).health
	net.send_event(&"soulmate_health_snapshot", {"health": health})


func _distance_to_segment(point: Vector2, start: Vector2, finish: Vector2) -> float:
	var segment := finish - start
	var weight := clampf((point - start).dot(segment) / maxf(segment.length_squared(), 0.001), 0.0, 1.0)
	return point.distance_to(start + weight * segment)


func _damage_cat(id: int, amount: float) -> void:
	if not net.is_host() or not _cats.has(id):
		return
	var vitals := (_cats[id].get_node("Vitals") as CatVitals)
	if vitals.take_damage(amount):
		_deaths += 1
		_respawn_cat(id)
	else:
		net.send_event(&"soulmate_health", {"id": id, "health": vitals.health})


func _respawn_cat(id: int) -> void:
	if not net.is_host() or not _cats.has(id) or (_respawning.has(id) and _respawning[id]):
		return
	_respawning[id] = true
	var cat := _cats[id] as CatController
	cat.visible = false
	cat.process_mode = Node.PROCESS_MODE_DISABLED
	get_tree().create_timer(0.8).timeout.connect(_finish_respawn.bind(id))


func _finish_respawn(id: int) -> void:
	if not is_inside_tree() or not _cats.has(id):
		return
	var cat := _cats[id] as CatController
	var spawn_index := net.player_ids().find(id)
	var position := Vector2(38.0 + spawn_index * 20.0, 221.0)
	cat.global_position = position
	cat.velocity = Vector2.ZERO
	cat.visible = true
	cat.process_mode = Node.PROCESS_MODE_INHERIT
	(cat.get_node("Vitals") as CatVitals).revive()
	var link := _combat.link_of(id)
	if link != null:
		link.reset()
	_respawning[id] = false
	net.send_event(&"soulmate_respawn", {"id": id, "position": position})


func _enemy_health_changed(enemy_id: int, health: float) -> void:
	if health <= 0.0:
		_enemies_defeated += 1
	_set_enemy_appearance(enemy_id, health)
	net.send_event(&"soulmate_enemy_health", {
		"stage": _stage_index,
		"id": enemy_id,
		"health": health,
	})


func _is_near_heart(id: int) -> bool:
	var cat := _cats.get(id) as CatController
	return cat != null and cat.global_position.distance_to(_heart_position) <= HEART_RADIUS


func _request_heart_interaction() -> void:
	if net.is_host():
		_mark_heart_ready(net.local_id(), _stage_index)
	else:
		net.send_event(&"soulmate_interact", {"stage": _stage_index}, NetSession.HOST_ID)


func _mark_heart_ready(id: int, requested_stage: int) -> void:
	if not net.is_host() or requested_stage != _stage_index or not net.players.has(id) or not _is_near_heart(id):
		return
	_ready_players[id] = true
	_ready_count = _ready_players.size()
	net.send_event(&"soulmate_ready", {"stage": _stage_index, "count": _ready_count})
	_try_complete_level()


func _update_ready_players() -> void:
	if not net.is_host() or _ready_players.is_empty():
		return
	var changed := false
	for id: int in _ready_players.keys():
		if not _is_near_heart(id):
			_ready_players.erase(id)
			changed = true
	if changed:
		_ready_count = _ready_players.size()
		net.send_event(&"soulmate_ready", {"stage": _stage_index, "count": _ready_count})


func _try_complete_level() -> void:
	if _ready_players.size() != 2:
		return
	for id: int in net.player_ids():
		if not _ready_players.has(id) or not _is_near_heart(id):
			return
	if _stage_index + 1 == LEVELS.size():
		_finished = true
		var stats := {
			"time_seconds": _elapsed_seconds,
			"deaths": _deaths,
			"enemies_defeated": _enemies_defeated,
			"levels": LEVELS.size(),
		}
		net.send_event(&"soulmate_complete", stats)
		completed.emit(stats)
	else:
		_stage_index += 1
		_build_level(_stage_index)
		net.send_event(&"soulmate_level", {"stage": _stage_index})


func _on_net_event(sender_id: int, kind: StringName, data: Dictionary) -> void:
	if kind == &"attack":
		if net.is_host() and sender_id != net.local_id() and _cats.has(sender_id):
			(_cats[sender_id] as CatController).attack_requested = true
		return
	if net.is_host():
		if kind == &"soulmate_interact":
			_mark_heart_ready(sender_id, int(data.get("stage", -1)))
		return
	if sender_id != NetSession.HOST_ID:
		return
	match kind:
		&"soulmate_ready":
			if int(data.get("stage", -1)) == _stage_index:
				_ready_count = int(data.get("count", 0))
		&"soulmate_level":
			var new_stage := int(data.get("stage", -1))
			if new_stage >= 0 and new_stage < LEVELS.size():
				_build_level(new_stage)
		&"soulmate_shot":
			if int(data.get("stage", -1)) == _stage_index and data.get("position") is Vector2 and data.get("velocity") is Vector2:
				_spawn_projectile(data["position"], data["velocity"])
		&"soulmate_health":
			_mirror_health(data)
		&"soulmate_health_snapshot":
			_mirror_health_snapshot(data)
		&"soulmate_respawn":
			_apply_remote_respawn(data)
		&"soulmate_enemy_health":
			_apply_enemy_health(data)
		&"soulmate_complete":
			_finished = true
			completed.emit(data)


func _on_player_left(id: int) -> void:
	if _cats.has(id):
		exit_requested.emit()


func _mirror_health(data: Dictionary) -> void:
	var id: Variant = data.get("id")
	var health: Variant = data.get("health")
	if id is int and health is float and _cats.has(id):
		((_cats[id].get_node("Vitals")) as CatVitals).mirror_health(health)


func _mirror_health_snapshot(data: Dictionary) -> void:
	var health: Variant = data.get("health")
	if not health is Dictionary:
		return
	for id: Variant in health:
		var value: Variant = health[id]
		if id is int and (value is float or value is int) and _cats.has(id):
			((_cats[id].get_node("Vitals")) as CatVitals).mirror_health(float(value))


func _apply_remote_respawn(data: Dictionary) -> void:
	var id: Variant = data.get("id")
	var position: Variant = data.get("position")
	if not id is int or not position is Vector2 or not _cats.has(id):
		return
	var cat := _cats[id] as CatController
	cat.global_position = position
	cat.velocity = Vector2.ZERO
	cat.visible = true
	cat.process_mode = Node.PROCESS_MODE_INHERIT
	(cat.get_node("Vitals") as CatVitals).revive()
	_respawning[id] = false
	var link := _combat.link_of(id)
	if link != null:
		link.reset()


func _apply_enemy_health(data: Dictionary) -> void:
	if int(data.get("stage", -1)) != _stage_index:
		return
	var enemy_id: Variant = data.get("id")
	var health: Variant = data.get("health")
	if enemy_id is int and health is float and _enemy_targets.has(enemy_id):
		(_enemy_targets[enemy_id] as EnemyTarget).health = health
		_set_enemy_appearance(enemy_id, health)


func _set_enemy_appearance(enemy_id: int, health: float) -> void:
	if not _enemy_targets.has(enemy_id):
		return
	var target := _enemy_targets[enemy_id] as EnemyTarget
	var visual := target.get_parent().get_child(0) as Polygon2D
	visual.color = Color(0.7, 0.28, 0.4) if health > 0.0 else Color(0.32, 0.32, 0.32)


func _update_hud() -> void:
	if _hud == null or net == null:
		return
	var local_cat := _cats.get(net.local_id()) as CatController
	if local_cat == null:
		return
	var title: String = LEVELS[_stage_index]["name"]
	var health := roundi((local_cat.get_node("Vitals") as CatVitals).health)
	_hud.text = "SOULMATE  %d/3  %s\nHEART %d/2   HP %d   ATK: K / USE: E" % [
		_stage_index + 1, title, _ready_count, health,
	]
	_hud.queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		exit_requested.emit()


func _draw() -> void:
	draw_texture_rect(HEART_TEXTURE, Rect2(_heart_position - Vector2(8, 12), Vector2(16, 16)), false)
	for projectile: Dictionary in _projectiles:
		draw_circle(projectile["position"], 4.0, Color(1.0, 0.77, 0.2))
		draw_circle(projectile["position"], 2.0, Color(1.0, 0.95, 0.68))
