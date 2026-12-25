class_name SpiritEnemy
extends CharacterBody2D
## A forest spirit: animated sprite (EnemySprite) and a chase-and-strike behaviour. Four kinds
## differ in look and movement (kinds 1 and 3 drift through the air, 0 and 2 follow the ground);
## a boss is a bigger, slower, harder-hitting golden spirit. Ground spirits find their way to the
## cats through the terrain (PathSteering: around obstacles, down and up ledges) and fall onto the
## ledge below when they start in the sky. Floating spirits collide with the terrain too and rise
## over whatever blocks them.
##
## The host simulates it (movement, attacks) and owns its health through SpiritHealth; clients
## only show the position and health the host sends. It never touches inventories or waves:
## World owns those rules.

const EMERGE_SECONDS := 0.48
const GRAVITY := 900.0
const JUMP_TILES := 3
const HOVER_HEIGHT := 14.0
const KNOCKBACK_SPEED := 70.0
const PALETTE: Array[Color] = [Color("#83dfcf"), Color("#b496dd"), Color("#9fc66e"), Color("#f0a36d")]
const BOSS_COLOR := Color("#d5a862")

@export var speed: float = 24.0
@export var attack_damage: float = 8.0
@export var attack_range: float = 18.0
@export var attack_cooldown: float = 1.1
@export var spirit_kind: int = 0
@export var boss: bool = false
@export var health: SpiritHealth

var world: World
var enemy_id: int = -1

var _max_health: float = 24.0
var _attack_left: float = 0.8
var _emerge_left: float = EMERGE_SECONDS
var _facing: float = -1.0
var _knock_speed: float = 0.0
var _flash_left: float = 0.0
var _dropping: bool = false
var _moved: bool = false
var _sprite: EnemySprite
var _steering: PathSteering
var _remote_position: Vector2
var _has_remote_position: bool = false


func setup(owner_world: World, id: int, kind: int, is_boss: bool, max_hp: float, level: int) -> void:
	world = owner_world
	enemy_id = id
	spirit_kind = kind
	boss = is_boss
	_max_health = max_hp
	speed = 20.0 + minf(float(level) * 0.3, 6.0)
	attack_damage = 4.0 + minf(float(level) * 0.3, 6.0)
	if boss:
		speed = 15.0 + minf(float(level) * 0.2, 5.0)
		attack_damage = 9.0 + minf(float(level) * 0.35, 7.0)
		attack_range = 25.0
		attack_cooldown = 1.35
	health = get_node("Health") as SpiritHealth
	health.max_health = max_hp
	health.hit_offset = EnemySprite.hit_center(_look())
	health.hit_radius = maxf(EnemySprite.hit_size(_look()).x * 0.5, 7.0)


func _ready() -> void:
	add_to_group(&"forest_spirits")
	health.health = _max_health
	collision_layer = 4
	collision_mask = 1
	var hit := EnemySprite.hit_size(_look())
	var shape := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = Vector2(minf(hit.x, GroundNav.TILE - 2.0), hit.y) # fits a one tile gap whatever the sprite
	shape.shape = rectangle
	shape.position = Vector2(0.0, -hit.y * 0.5)
	add_child(shape)
	if not is_floating():
		_steering = PathSteering.new(world.nav_for(ceili(hit.y / GroundNav.TILE), JUMP_TILES), GRAVITY)
	_sprite = EnemySprite.new()
	add_child(_sprite)
	_sprite.setup(_look())
	_sprite.strike.connect(_on_strike)
	var top := float((EnemySprite.LOOKS[_look()]["cell"] as Vector2i).y)
	EntityBar.attach(self, health, -top - 2.0, 26.0 if boss else 14.0)
	_dropping = not is_floating() and global_position.y <= ForestMap.SKY_Y + 1.0
	modulate.a = 0.0
	_sprite.scale = Vector2.ZERO
	CombatFx.burst(get_parent(), global_position + Vector2(0.0, -6.0), PALETTE[posmod(spirit_kind, 4)], 8, Vector2.UP, 60.0)


func _look() -> StringName:
	return &"spirit_boss" if boss else StringName("spirit_%d" % posmod(spirit_kind, 4))


func is_floating() -> bool:
	return boss or spirit_kind == 1 or spirit_kind == 3


func _physics_process(delta: float) -> void:
	_flash_left = maxf(0.0, _flash_left - delta)
	_moved = false
	if _emerge_left > 0.0:
		_emerge_left = maxf(0.0, _emerge_left - delta)
		var emerge := 1.0 - _emerge_left / EMERGE_SECONDS
		modulate.a = emerge
		_sprite.scale = Vector2.ONE * emerge
	elif world.net != null and not world.net.is_host():
		_follow_host(delta)
	else:
		_think(delta)
	_sprite.face(_facing)
	_sprite.set_moving(_moved)
	_sprite.modulate = Color(2.2, 2.2, 2.2) if _flash_left > 0.0 else Color.WHITE


func _follow_host(delta: float) -> void:
	if not _has_remote_position:
		return
	var step := _remote_position.x - global_position.x
	if absf(step) > 0.5:
		_facing = signf(step)
		_moved = true
	global_position = global_position.lerp(_remote_position, minf(1.0, delta * 14.0))


func _think(delta: float) -> void:
	_attack_left = maxf(0.0, _attack_left - delta)
	var target := world.nearest_living_cat(global_position)
	var offset := 0.0
	if target != null:
		offset = target.global_position.x - global_position.x
		if not is_zero_approx(offset) and not _sprite.is_attacking():
			_facing = signf(offset)
	var chasing := target != null and _knock_speed == 0.0 and not _dropping and not _sprite.is_attacking()
	var strike_ready := chasing and absf(offset) <= attack_range and _can_reach(target)
	if strike_ready and _attack_left <= 0.0:
		_attack_left = attack_cooldown
		_sprite.attack()
		world.spirit_attack_started(enemy_id)
	var walk := 0.0
	if chasing and not strike_ready:
		walk = _chase_floating(target, delta) if is_floating() else _chase_on_ground(target, delta)
	elif is_floating():
		velocity.y = move_toward(velocity.y, 0.0, speed * 8.0 * delta)
	velocity.x = walk + _knock_speed
	_knock_speed = move_toward(_knock_speed, 0.0, 240.0 * delta)
	if not is_floating() and not is_on_floor():
		velocity.y += GRAVITY * delta
	move_and_slide()
	if _dropping and is_on_floor():
		_dropping = false
		CombatFx.burst(get_parent(), global_position, _color(), 5, Vector2.UP, 120.0)
	_moved = walk != 0.0


## Walking velocity along the planned path to `target` (jumping when the path says so).
func _chase_on_ground(target: CatController, delta: float) -> float:
	_steering.update(delta, global_position, is_on_floor(), is_on_wall(), target.global_position)
	if _steering.jump_speed > 0.0:
		velocity.y = -_steering.jump_speed
	return _steering.move_dir * speed


## Flies toward a spot just above `target`, rising over anything that blocks the way.
func _chase_floating(target: CatController, delta: float) -> float:
	var hover_y := target.global_position.y - (4.0 if boss else HOVER_HEIGHT)
	var fly_up := is_on_wall() or (is_on_floor() and hover_y < global_position.y)
	velocity.y = -speed * 2.0 if fly_up else clampf((hover_y - global_position.y) * 3.0, -speed * 2.0, speed * 2.0)
	var offset := target.global_position.x - global_position.x
	return signf(offset) * speed if absf(offset) > attack_range else 0.0


## The blow lands on the strike frame of the attack animation (the host decides).
func _on_strike() -> void:
	if world.net != null and not world.net.is_host():
		return
	var target := world.nearest_living_cat(global_position)
	if target != null and _can_reach(target):
		world.enemy_attack(target, attack_damage, global_position)


## Clients: the host started an attack.
func play_attack() -> void:
	_sprite.attack()


func _can_reach(target: CatController) -> bool:
	return absf(target.global_position.x - global_position.x) <= attack_range * 1.5 \
			and absf(target.global_position.y - global_position.y) < 26.0


## Hit feedback; the host passes the direction away from the attacker for the knockback.
func show_hit(away: float = 0.0) -> void:
	_flash_left = 0.12
	var center := global_position + EnemySprite.hit_center(_look())
	CombatFx.spark(get_parent(), center, false)
	CombatFx.burst(get_parent(), center, _color(), 5, Vector2(away if away != 0.0 else _facing, -0.3), 160.0)
	if away != 0.0 and not boss:
		_knock_speed = away * KNOCKBACK_SPEED
		_sprite.cancel_attack()


func _color() -> Color:
	return BOSS_COLOR if boss else PALETTE[posmod(spirit_kind, PALETTE.size())]


## Clients: the health the host reported (shows a hit when it dropped).
func apply_health(value: float) -> void:
	if value < health.health:
		show_hit()
	health.health = value


func apply_remote_position(value: Vector2) -> void:
	_remote_position = value
	_has_remote_position = true
