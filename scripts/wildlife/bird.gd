class_name Bird
extends Node2D
## A small bird crossing the screen in bounding flight: a few wingbeats that climb,
## then wings tucked while it drops, giving the undulating path real finches fly.
## It spawns just outside one screen edge and frees itself past the other. One hit
## knocks it out of the sky: it tumbles down, lands on its back and fades.

## Emitted when the bird (alive or dead) is removed.
signal gone

enum Phase { FLAP, TUCK, GLIDE }

const SHEET: Texture2D = preload("res://assets/sprites/bird_sheet.png")
const CELL := Vector2i(24, 16)
const SPECIES_COUNT := 3
## name: [row, first column, frame count, frames per second, loops]; row is offset by species
const ANIMATIONS := {&"flap": [0, 0, 6, 16.0, true], &"glide": [0, 6, 1, 1.0, true], &"tuck": [0, 7, 1, 1.0, true]}

const CLIMB_SPEED := -38.0
const DROP_SPEED := 34.0
## How strongly the climb or drop is corrected per pixel away from the cruising height.
const ALTITUDE_GAIN := 2.0
const VERTICAL_ACCEL := 300.0
const OFFSCREEN_MARGIN := 40.0
const FALL_GRAVITY := 420.0
const CORPSE_SECONDS := 0.6 # fades while it drops, gone in a split second
## Feather colours per species, for the hit burst.
const FEATHER_COLORS: Array[Color] = [Color(0.3, 0.52, 0.85), Color(0.84, 0.28, 0.3), Color(0.62, 0.44, 0.3)]

var _direction: float = 1.0
var _speed: float = 180.0
var _home_y: float = 100.0
var _vy: float = 0.0
var _phase: Phase = Phase.FLAP
var _phase_time: float = 0.0
var _age: float = 0.0
var _dead: bool = false
var _fall_velocity: Vector2 = Vector2.ZERO
var _corpse_time: float = 0.0
var _landed: bool = false

@onready var _sprite: AnimatedSprite2D = $Sprite
@onready var _health: AnimalHealth = $Health
@onready var _dead_mark: Sprite2D = $DeadMark


## Call before adding to the tree. `home_y` is the altitude the bird bobs around.
func setup(species: int, direction: float, speed: float, home_y: float) -> void:
	set_meta(&"species", species)
	_direction = direction
	_speed = speed
	_home_y = home_y


func _ready() -> void:
	_sprite.sprite_frames = SheetFrames.build(SHEET, CELL, ANIMATIONS, get_meta(&"species", 0))
	_sprite.flip_h = _direction < 0.0
	_health.debris_color = FEATHER_COLORS[get_meta(&"species", 0)]
	_health.died.connect(_on_died)
	EntityBar.attach(self, _health, -12.0, 12.0)
	_phase_time = randf_range(0.2, 0.5)
	_start(Phase.FLAP)


func _physics_process(delta: float) -> void:
	if _dead:
		_update_death(delta)
		return
	_age += delta
	_phase_time -= delta
	var error := global_position.y - _home_y # positive = too low
	match _phase:
		Phase.FLAP:
			_vy = move_toward(_vy, clampf(CLIMB_SPEED - ALTITUDE_GAIN * error, -70.0, 0.0), VERTICAL_ACCEL * delta)
		Phase.TUCK:
			_vy = move_toward(_vy, clampf(DROP_SPEED - ALTITUDE_GAIN * error, 0.0, 60.0), VERTICAL_ACCEL * delta)
		Phase.GLIDE:
			_vy = move_toward(_vy, clampf(6.0 - ALTITUDE_GAIN * error, -20.0, 20.0), 120.0 * delta)
	if _phase_time <= 0.0:
		_next_phase()
	global_position += Vector2(_direction * _speed, _vy) * delta
	if _is_gone():
		queue_free()


func _on_died(direction: Vector2) -> void:
	var world := get_tree().get_first_node_in_group(&"forest_world") as World
	if world != null:
		world.spawn_animal_food("bird_meat", global_position, 0.55)
	_dead = true
	_fall_velocity = Vector2(direction.x * 20.0, 0.0)
	_corpse_time = CORPSE_SECONDS
	_sprite.play(&"tuck")
	_sprite.flip_v = true


## Drops down, lands belly-up with X eyes, then fades. Over water it just falls away.
func _update_death(delta: float) -> void:
	_corpse_time -= delta
	_sprite.modulate.a = clampf(_corpse_time / CORPSE_SECONDS, 0.0, 1.0)
	_dead_mark.modulate.a = _sprite.modulate.a
	if _corpse_time <= 0.0:
		_remove()
		return
	if not _landed:
		_fall_velocity.y += FALL_GRAVITY * delta
		_fall_velocity.x = move_toward(_fall_velocity.x, 0.0, 40.0 * delta)
		global_position += _fall_velocity * delta
		var surface_y := SurfaceProbe.find(self, global_position.x, global_position.y - 8.0, 40.0)
		if not is_nan(surface_y) and global_position.y >= surface_y - 3.0 and _fall_velocity.y > 0.0:
			_landed = true
			global_position.y = surface_y - 3.0
			_sprite.rotation = 0.0
			_sprite.flip_v = true
			_dead_mark.visible = true
			_dead_mark.position = Vector2(5.0 * (-1.0 if _sprite.flip_h else 1.0), 2.4)
		elif global_position.y > 400.0:
			_remove()


func _remove() -> void:
	gone.emit()
	queue_free()


func _next_phase() -> void:
	if _phase == Phase.FLAP:
		_start(Phase.GLIDE if randf() < 0.15 else Phase.TUCK)
	else:
		_start(Phase.FLAP)


func _start(phase: Phase) -> void:
	_phase = phase
	match phase:
		Phase.FLAP:
			_phase_time = randf_range(0.38, 0.6) # one or two wingbeats
			_sprite.play(&"flap")
		Phase.TUCK:
			_phase_time = randf_range(0.2, 0.3)
			_sprite.play(&"tuck")
		Phase.GLIDE:
			_phase_time = randf_range(0.2, 0.4)
			_sprite.play(&"glide")


func _is_gone() -> bool:
	if _age > 25.0:
		return true
	var camera := get_viewport().get_camera_2d()
	if camera == null or _age < 1.0:
		return false
	var half_width := get_viewport_rect().size.x * 0.5 + OFFSCREEN_MARGIN
	var offset := global_position.x - camera.get_screen_center_position().x
	return offset * _direction > half_width
