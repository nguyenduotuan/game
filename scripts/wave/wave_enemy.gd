class_name WaveEnemy
extends CharacterBody2D
## A hostile enemy of the wave mode: it finds its way to the nearest cat through the terrain
## (PathSteering over the map's GroundNav: around obstacles, down ledges, up ledges by jumping)
## and, when close, attacks; the blow lands on the strike frame of its attack animation (EnemySprite). It may
## start in the sky and fall onto a ledge. Numbers come from WaveRules.stats_for(), its body from
## EnemySprite.LOOKS. Set `kind`, `wave` and `players` before adding it to the tree.

const GRAVITY := 900.0
const ATTACK_COOLDOWN := 0.8
## How far past its own body a cat may stand to be attacked, and the extra reach a cat gets to
## step away before the strike frame.
const REACH_X := 7.0
const STRIKE_FORGIVENESS := 6.0
const PUSH_DECAY := 500.0
const APPEAR_SECONDS := 0.25

var kind: StringName = &"grunt"
var wave: int = 1
var players: int = 1
var run_xp: int = 0
var enemy_id: int = -1
var mode: WaveMode

var health: EnemyHealth

var _stats: Dictionary
var _hit: Vector2
var _push: float = 0.0
var _attack_wait: float = 0.0
var _facing: float = 1.0
var _sprite: EnemySprite
var _steering: PathSteering
var _remote_position: Vector2
var _has_remote_position: bool = false


func _ready() -> void:
	_stats = WaveRules.stats_for(kind, wave, players)
	run_xp = _stats["run_xp"]
	collision_layer = 4
	collision_mask = 1
	var look: StringName = _stats["look"]
	_hit = EnemySprite.hit_size(look)
	var map := get_tree().get_first_node_in_group(&"forest_map") as ForestMap
	if map != null:
		var clearance := ceili(_hit.y / GroundNav.TILE)
		_steering = PathSteering.new(map.nav_for(clearance, _stats["jump"]), GRAVITY)
	var shape := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = Vector2(minf(_hit.x, GroundNav.TILE - 2.0), _hit.y) # fits a one tile gap whatever the sprite
	shape.shape = rectangle
	shape.position = Vector2(0.0, -_hit.y * 0.5)
	add_child(shape)
	_sprite = EnemySprite.new()
	add_child(_sprite)
	_sprite.setup(look)
	_sprite.strike.connect(_on_strike)
	health = EnemyHealth.new()
	health.max_health = _stats["health"]
	health.xp_reward = _stats["xp"]
	health.hit_offset = EnemySprite.hit_center(look)
	health.hit_radius = maxf(_hit.x * 0.5, 5.0)
	health.mode = mode
	add_child(health)
	var status_fx := StatusFx.new()
	add_child(status_fx)
	status_fx.setup(health, _hit, _sprite)
	var top := float((EnemySprite.LOOKS[look]["cell"] as Vector2i).y)
	EntityBar.attach(self, health, -top - 2.0, 8.0 + _hit.x * 0.4)
	health.damaged.connect(_on_damaged)
	health.pushed.connect(_on_pushed)
	health.died.connect(_on_died)
	CombatFx.burst(get_parent(), global_position + Vector2(0.0, -_hit.y * 0.5), _stats["color"], 6, Vector2.UP, 60.0)
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, APPEAR_SECONDS)


func _physics_process(delta: float) -> void:
	if mode != null and not mode.is_authoritative():
		_follow_host(delta)
		return
	_attack_wait = maxf(0.0, _attack_wait - delta)
	if not is_on_floor():
		velocity.y += GRAVITY * delta
	var target := _nearest_target()
	var walk := 0.0
	if target != null and not _sprite.is_attacking():
		var offset := target.global_position - global_position
		if is_on_floor() and _attack_wait <= 0.0 and _in_reach(target, 0.0):
			_attack_wait = ATTACK_COOLDOWN
			_sprite.attack()
			_facing = signf(offset.x) if offset.x != 0.0 else _facing
			if mode != null:
				mode.enemy_attack_started(enemy_id)
		else:
			walk = _steer_toward(target, delta)
	_push = move_toward(_push, 0.0, PUSH_DECAY * delta)
	velocity.x = walk + _push
	move_and_slide()
	_sprite.face(_facing)
	_sprite.speed_scale = health.speed_factor()
	_sprite.set_moving(walk != 0.0 and is_on_floor())


## Walking velocity toward `target` along the planned path (jumping when the path says so).
func _steer_toward(target: CatController, delta: float) -> float:
	if _steering == null:
		return signf(target.global_position.x - global_position.x) * float(_stats["speed"]) * health.speed_factor()
	_steering.update(delta, global_position, is_on_floor(), is_on_wall(), target.global_position)
	if _steering.jump_speed > 0.0:
		velocity.y = -_steering.jump_speed
	if _steering.move_dir != 0.0:
		_facing = _steering.move_dir
	return _steering.move_dir * float(_stats["speed"]) * health.speed_factor()


func _nearest_target() -> CatController:
	var best: CatController
	var best_distance := INF
	for node in get_tree().get_nodes_in_group(&"cats"):
		var cat := node as CatController
		var hurtbox := cat.get_node_or_null("Hurtbox") as CatHurtbox
		if hurtbox == null or not hurtbox.alive or (cat.get_node("Vitals") as CatVitals).is_dead():
			continue
		var distance := cat.global_position.distance_to(global_position)
		if distance < best_distance:
			best_distance = distance
			best = cat
	return best


## Whether `cat` stands close enough (plus `extra` px) for a blow to reach it.
func _in_reach(cat: CatController, extra: float) -> bool:
	var offset := (cat.global_position - global_position).abs()
	return offset.x <= _hit.x * 0.5 + REACH_X + extra and offset.y <= _hit.y * 0.6 + 8.0 + extra


func _on_strike() -> void:
	var target := _nearest_target()
	if target == null or not _in_reach(target, STRIKE_FORGIVENESS):
		return
	if mode != null:
		mode.enemy_attack(self, target, float(_stats["damage"]))
		return
	var hurtbox := target.get_node("Hurtbox") as CatHurtbox
	if hurtbox.can_be_hit():
		hurtbox.take_hit(float(_stats["damage"]), global_position, self)


func push(impulse: Vector2) -> void:
	_on_pushed(impulse)


func _on_pushed(impulse: Vector2) -> void:
	_push = impulse.x
	if impulse.y != 0.0:
		velocity.y = impulse.y


func _on_damaged(direction: Vector2) -> void:
	_push = direction.x * 60.0


func _on_died(_health: EnemyHealth) -> void:
	CombatFx.burst(get_parent(), global_position + Vector2(0.0, -_hit.y * 0.5), _stats["color"], 10, Vector2.UP, 200.0)
	queue_free()


func _follow_host(delta: float) -> void:
	if not _has_remote_position:
		return
	var offset := _remote_position - global_position
	if offset.length() > 0.5:
		_facing = signf(offset.x) if not is_zero_approx(offset.x) else _facing
		global_position = global_position.lerp(_remote_position, minf(1.0, delta * 14.0))
	_sprite.face(_facing)
	_sprite.set_moving(offset.length() > 0.5)


func apply_remote_position(value: Vector2) -> void:
	_remote_position = value
	if not _has_remote_position:
		global_position = value
		_has_remote_position = true


func play_attack() -> void:
	_sprite.attack()
