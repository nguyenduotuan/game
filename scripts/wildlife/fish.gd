class_name Fish
extends Node2D
## A pond fish. It cruises between wander points, turns with a body squash, keeps
## a little distance from other fish, and darts away (faster than a cat walks)
## when a cat comes close. One hit kills it: it turns belly-up with X eyes and
## drifts to the surface.

## Emitted when the fish (alive or dead) is removed, so the level can add another.
signal gone

const SHEET: Texture2D = preload("res://assets/sprites/fish_sheet.png")
const CELL := Vector2i(18, 10)
## The last two species are koi, used by the hub pond.
const SPECIES_COUNT := 5
const ANIMATIONS := {&"swim": [0, 0, 6, 9.0, true]}

const FLEE_DISTANCE := 46.0
const DART_SPEED := 150.0
const DART_SECONDS := 0.9
const EDGE_MARGIN := 5.0
const TURN_RATE := 7.0
const CORPSE_SECONDS := 0.7 # visible only for a split second
const FLOAT_SPEED := -9.0

## World-space rectangle the fish's centre must stay inside. Set before adding to the tree.
var water_rect: Rect2
var species: int = 0

var _velocity: Vector2 = Vector2.ZERO
var _target: Vector2 = Vector2.ZERO
var _retarget_in: float = 0.0
var _cruise_speed: float = 18.0
var _dart_time: float = 0.0
var _dart_direction: Vector2 = Vector2.ZERO
var _dead: bool = false
var _corpse_time: float = 0.0

@onready var _sprite: AnimatedSprite2D = $Sprite
@onready var _health: AnimalHealth = $Health
@onready var _dead_mark: Sprite2D = $DeadMark


func _ready() -> void:
	add_to_group(&"fish")
	_sprite.sprite_frames = SheetFrames.build(SHEET, CELL, ANIMATIONS, species)
	_sprite.play(&"swim")
	_sprite.frame = randi() % 6
	_cruise_speed = randf_range(13.0, 24.0)
	_pick_target()
	_health.died.connect(_on_died)
	EntityBar.attach(self, _health, -9.0, 10.0)


func _physics_process(delta: float) -> void:
	if _dead:
		_update_death(delta)
		return
	var cat_offset := CatSense.offset_from_nearest(get_tree(), global_position)
	if cat_offset != Vector2.INF and cat_offset.length() < FLEE_DISTANCE:
		_start_dart(cat_offset)
	_dart_time = maxf(0.0, _dart_time - delta)

	var desired := _dart_direction * DART_SPEED if _dart_time > 0.0 else _cruise_velocity(delta)
	desired += _separation()
	desired = _steer_off_walls(desired, cat_offset)
	var response := 16.0 if _dart_time > 0.0 else 5.0
	_velocity = _velocity.lerp(desired, 1.0 - exp(-response * delta))
	global_position = _clamped(global_position + _velocity * delta)
	_animate(delta)


func _on_died(direction: Vector2) -> void:
	var world := get_tree().get_first_node_in_group(&"forest_world") as World
	if world != null:
		world.spawn_animal_food("fish_meat", global_position, 0.65)
	_dead = true
	_velocity = Vector2(direction.x * 40.0, -10.0)
	_corpse_time = CORPSE_SECONDS
	_sprite.pause()
	_sprite.flip_v = true
	_dead_mark.visible = true
	_dead_mark.position = Vector2(4.6 * signf(_sprite.scale.x), 0.8)


## Floats up to the surface belly-up, drifting and bobbing, then fades away.
func _update_death(delta: float) -> void:
	_corpse_time -= delta
	var surface_y := water_rect.position.y - 6.0
	var rise := FLOAT_SPEED if global_position.y > surface_y else 0.0
	_velocity = _velocity.lerp(Vector2(_velocity.x * 0.9, rise), 1.0 - exp(-2.0 * delta))
	global_position += _velocity * delta
	global_position.y += sin(Time.get_ticks_msec() * 0.004 + get_instance_id()) * 3.0 * delta
	_sprite.modulate.a = clampf(_corpse_time / CORPSE_SECONDS, 0.0, 1.0)
	_dead_mark.modulate.a = _sprite.modulate.a
	if _corpse_time <= 0.0:
		gone.emit()
		queue_free()


func _start_dart(cat_offset: Vector2) -> void:
	var away := cat_offset.normalized() if cat_offset.length() > 0.1 else Vector2.RIGHT.rotated(randf() * TAU)
	# Dodge mostly sideways, with some dive or climb, so it slips past the cat.
	_dart_direction = (away + Vector2(0.0, randf_range(-0.5, 0.5))).normalized()
	_dart_time = DART_SECONDS


func _cruise_velocity(delta: float) -> Vector2:
	_retarget_in -= delta
	if _retarget_in <= 0.0 or global_position.distance_to(_target) < 4.0:
		_pick_target()
	var drift := (_target - global_position).normalized() * _cruise_speed
	return drift * clampf(global_position.distance_to(_target) / 12.0, 0.25, 1.0)


func _pick_target() -> void:
	_target = Vector2(randf_range(water_rect.position.x, water_rect.end.x),
			randf_range(water_rect.position.y, water_rect.end.y))
	_retarget_in = randf_range(1.5, 4.5)
	_cruise_speed = randf_range(13.0, 24.0)


## Pushes away from other fish that are too close.
func _separation() -> Vector2:
	var push := Vector2.ZERO
	for other: Node in get_tree().get_nodes_in_group(&"fish"):
		if other == self:
			continue
		var offset := global_position - (other as Node2D).global_position
		if offset.length() < 11.0:
			push += offset.normalized() * 22.0 if offset.length() > 0.1 else Vector2.RIGHT * 22.0
	return push


## Near a wall the outward part of the motion is turned back, with a sideways
## escape away from the cat so a cornered fish still slips past.
func _steer_off_walls(desired: Vector2, cat_offset: Vector2) -> Vector2:
	var result := desired
	var away_y := 1.0 if cat_offset == Vector2.INF or cat_offset.y >= 0.0 else -1.0
	var near_left := global_position.x < water_rect.position.x + EDGE_MARGIN
	var near_right := global_position.x > water_rect.end.x - EDGE_MARGIN
	if (near_left and result.x < 0.0) or (near_right and result.x > 0.0):
		result.x = -result.x * 0.6
		if _dart_time > 0.0:
			result.y += away_y * DART_SPEED * 0.5
	var near_top := global_position.y < water_rect.position.y + EDGE_MARGIN * 0.5
	var near_bottom := global_position.y > water_rect.end.y - EDGE_MARGIN * 0.5
	if (near_top and result.y < 0.0) or (near_bottom and result.y > 0.0):
		result.y = -result.y * 0.5
	return result


func _clamped(point: Vector2) -> Vector2:
	return Vector2(clampf(point.x, water_rect.position.x, water_rect.end.x),
			clampf(point.y, water_rect.position.y, water_rect.end.y))


func _animate(delta: float) -> void:
	var speed := _velocity.length()
	_sprite.speed_scale = clampf(0.45 + speed / 24.0, 0.45, 3.0)
	if absf(_velocity.x) > 3.0:
		var facing := signf(_velocity.x)
		# Scale passes through zero for a short body-squash turn instead of a snap flip.
		_sprite.scale.x = move_toward(_sprite.scale.x, facing, TURN_RATE * delta)
