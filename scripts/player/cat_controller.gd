class_name CatController
extends CharacterBody2D
## Classic 2D platformer movement for a cat (TD-011).
##
## This script only simulates movement. It does not read input: whoever drives
## the cat (a local input component now, replicated state for remote players
## later) sets `move_direction` and `jump_requested`.

@export var walk_speed: float = 90.0
@export var acceleration: float = 900.0
@export var walk_jump_velocity: float = -250.0 # ~32 px apex (2 tiles), ~45 px far at walk speed
@export var jump_velocity: float = -280.0 # sprint/dash jump: ~40 px apex (2.5 tiles), ~80 px far

@export var sprint_speed: float = 140.0
@export var dash_speed: float = 300.0
@export var dash_duration: float = 0.12 # ~36 px
## Horizontal speed of a jump started during a dash (~125 px far).
@export var lunge_speed: float = 220.0
@export var dash_cooldown: float = 0.8 # counted from the start of the dash
@export var wall_climb_enabled: bool = false
@export var wall_climb_speed: float = 72.0
@export var wall_jump_horizontal_speed: float = 180.0

const KNOCKBACK_SECONDS := 0.3
const KNOCKBACK_FRICTION := 260.0

## Horizontal intent in the range -1.0 .. 1.0.
var move_direction: float = 0.0
## Set to true to request a jump; consumed on the next physics tick.
var jump_requested: bool = false
## True while the cat should run at sprint speed.
var sprint_requested: bool = false
## Set to true to request a dash; consumed on the next physics tick.
var dash_requested: bool = false
## Set to true to request a basic attack / an ability; consumed by CatAttack / CatAbilities.
var attack_requested: bool = false
var ability_requested: bool = false
## Direction held when an ability is requested (x -1..1, y -1 = up, 1 = down); picks the ability slot.
var aim: Vector2 = Vector2.ZERO
## Scales every ground and dash speed; set from the race's speed stat.
var speed_multiplier: float = 1.0
## Seconds until the next dash is allowed (0 when ready).
var dash_cooldown_left: float = 0.0

var _dash_time_left: float = 0.0
var _dash_direction: float = 1.0
var _dash_speed: float = 0.0
## True while the current dash is an ability burst (it cannot be turned into a dash-jump).
var _burst: bool = false
var _knockback_left: float = 0.0
## Horizontal speed held while airborne; fixed at take-off so a jump keeps its momentum.
var _air_speed: float = 0.0
var _gravity: float = ProjectSettings.get_setting("physics/2d/default_gravity")

@onready var _visual: Node2D = $Visual


func is_dashing() -> bool:
	return _dash_time_left > 0.0


## Rushes horizontally at `speed` for `duration` seconds, like a dash (used by lunge abilities).
func start_burst(direction: float, speed: float, duration: float) -> void:
	_dash_direction = direction if not is_zero_approx(direction) else signf(_visual.scale.x)
	_dash_speed = speed
	_dash_time_left = duration
	_burst = true
	_knockback_left = 0.0
	_visual.scale.x = _dash_direction


## Throws the cat with `impulse`; for `seconds` the cat cannot steer (it still falls).
func knock_back(impulse: Vector2, seconds: float = KNOCKBACK_SECONDS) -> void:
	velocity = impulse
	_knockback_left = seconds
	_dash_time_left = 0.0
	_burst = false


## Throws the cat upward at `speed` and ends any knockback, so it can steer back (recovery abilities).
func launch_up(speed: float) -> void:
	velocity.y = -speed
	_knockback_left = 0.0


func is_knocked_back() -> bool:
	return _knockback_left > 0.0


func _physics_process(delta: float) -> void:
	dash_cooldown_left = maxf(dash_cooldown_left - delta, 0.0)
	if dash_requested and not is_dashing() and is_zero_approx(dash_cooldown_left):
		_dash_time_left = dash_duration
		_dash_speed = dash_speed * speed_multiplier
		_burst = false
		dash_cooldown_left = dash_cooldown
		_dash_direction = signf(move_direction) if not is_zero_approx(move_direction) else signf(_visual.scale.x)
		_visual.scale.x = _dash_direction
	dash_requested = false

	if _knockback_left > 0.0:
		_knockback_left -= delta
		_dash_time_left = 0.0
		if not is_on_floor():
			velocity.y += _gravity * delta
		velocity.x = move_toward(velocity.x, 0.0, KNOCKBACK_FRICTION * delta)
		jump_requested = false
		move_and_slide()
		return

	if is_dashing() and jump_requested and is_on_floor() and not _burst:
		# Dash-jump: cut the dash short and lunge through the air.
		_dash_time_left = 0.0
		velocity.y = jump_velocity
		_air_speed = lunge_speed * speed_multiplier
		move_direction = _dash_direction
		jump_requested = false
		velocity.x = _dash_direction * _air_speed
		move_and_slide()
		return

	if is_dashing():
		_dash_time_left -= delta
		velocity = Vector2(_dash_direction * _dash_speed, 0.0)
		jump_requested = false
		move_and_slide()
		if not is_dashing():
			velocity.x = 0.0 # stop at the end of the dash instead of sliding on
		return

	if wall_climb_enabled and is_on_wall():
		var wall_normal := get_wall_normal()
		if jump_requested:
			velocity = Vector2(wall_normal.x * wall_jump_horizontal_speed, jump_velocity)
			_air_speed = wall_jump_horizontal_speed
			_visual.scale.x = wall_normal.x
			jump_requested = false
			move_and_slide()
			return
		if move_direction * wall_normal.x < 0.0:
			velocity = Vector2(0.0, -wall_climb_speed)
			jump_requested = false
			move_and_slide()
			return

	var ground_speed := (sprint_speed if sprint_requested else walk_speed) * speed_multiplier
	if not is_on_floor():
		velocity.y += _gravity * delta
	else:
		_air_speed = ground_speed
		if jump_requested:
			velocity.y = jump_velocity if sprint_requested else walk_jump_velocity
	jump_requested = false

	var top_speed := ground_speed if is_on_floor() else _air_speed
	velocity.x = move_toward(velocity.x, move_direction * top_speed, acceleration * delta)
	if not is_zero_approx(move_direction):
		_visual.scale.x = signf(move_direction)

	move_and_slide()
