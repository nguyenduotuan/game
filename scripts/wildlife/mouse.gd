class_name Mouse
extends Node2D
## A field mouse that lives at a burrow. It pops out, sniffs, sits up to look
## around, scurries and dashes nearby, and goes home on its own. When a cat comes
## close it bolts for the nearest hole (faster than the cat walks) and dives in.
## It can be hit: the first hit stuns and throws it back, then it panics; it dies
## in two hits, flipping through the air and landing belly-up.

## Emitted when the mouse (alive or dead) is removed, so the level can bring a new one later.
signal gone

enum State { HIDDEN, EMERGING, SNIFFING, SITTING, WALKING, DASHING, FLEEING, RETURNING, DUCKING, STUNNED, DEAD }

const SHEET: Texture2D = preload("res://assets/sprites/mouse_sheet.png")
const CELL := Vector2i(20, 12)
## name: [row, first column, frame count, frames per second, loops]
const ANIMATIONS := {
	&"idle": [0, 0, 4, 5.0, true], &"walk": [1, 0, 6, 12.0, true], &"run": [2, 0, 6, 20.0, true],
	&"sit": [3, 0, 4, 4.0, true], &"emerge": [4, 0, 5, 9.0, false], &"duck": [5, 0, 5, 14.0, false],
}

const WALK_SPEED := 30.0
const DASH_SPEED := 68.0
const FLEE_SPEED := 120.0 # faster than the cat walks
const ALERT_DISTANCE := 56.0
const SAFE_DISTANCE := 96.0 # a mouse only comes out while the cat is farther than this
const LEASH := 450.0 # how far from its burrow a mouse may roam
const MAX_STEP := 5.0 # tallest ledge a mouse can climb
const ARRIVE_DISTANCE := 2.0
const STUN_SECONDS := 0.55
const KNOCKBACK_SPEED := 75.0
const CORPSE_SECONDS := 0.6 # visible only for a split second
const DEATH_GRAVITY := 420.0

## The burrow this mouse lives in. Set before adding to the tree.
var home: MouseHole

var _state: State = State.HIDDEN
var _timer: float = 0.0
var _forage_left: float = 0.0
var _direction: float = 1.0
var _target_x: float = 0.0
var _hole: MouseHole
var _knock_speed: float = 0.0
var _death_velocity: Vector2 = Vector2.ZERO
var _airborne: bool = false
var _corpse_time: float = 0.0
var _bounced: bool = false

@onready var _sprite: AnimatedSprite2D = $Sprite
@onready var _health: AnimalHealth = $Health
@onready var _dead_mark: Sprite2D = $DeadMark


func _ready() -> void:
	_sprite.sprite_frames = SheetFrames.build(SHEET, CELL, ANIMATIONS)
	_sprite.animation_finished.connect(_on_animation_finished)
	_health.damaged.connect(_on_damaged)
	EntityBar.attach(self, _health, -13.0, 10.0).hide_with = _sprite
	_health.died.connect(_on_died)
	_hole = home
	global_position = home.global_position
	_sprite.visible = false
	_timer = randf_range(1.0, 5.0)


## Hidden or ducking mice cannot be hit.
func is_hittable() -> bool:
	return _sprite.visible and _state != State.HIDDEN and _state != State.DUCKING and _state != State.DEAD


func _physics_process(delta: float) -> void:
	if _state == State.DEAD:
		_update_death(delta)
		return
	var cat_offset := CatSense.offset_from_nearest(get_tree(), global_position)
	match _state:
		State.HIDDEN:
			_timer -= delta
			if _timer <= 0.0 and cat_offset.length() > SAFE_DISTANCE:
				_emerge()
		State.SNIFFING, State.SITTING:
			_timer -= delta
			if cat_offset.length() < ALERT_DISTANCE:
				_flee(cat_offset)
			elif _timer <= 0.0:
				_next_forage_step()
		State.WALKING, State.DASHING:
			if cat_offset.length() < ALERT_DISTANCE:
				_flee(cat_offset)
			elif not _move_towards(_target_x, WALK_SPEED if _state == State.WALKING else DASH_SPEED, delta):
				_next_forage_step()
		State.STUNNED:
			_timer -= delta
			_slide(delta)
			if _timer <= 0.0:
				_flee(CatSense.offset_from_nearest(get_tree(), global_position))
		State.FLEEING:
			_run_home(FLEE_SPEED, delta)
		State.RETURNING:
			_run_home(DASH_SPEED, delta)


func _emerge() -> void:
	global_position = home.global_position
	_direction = [-1.0, 1.0].pick_random()
	_forage_left = randf_range(30.0, 60.0)
	_state = State.EMERGING
	_face(_direction)
	_sprite.visible = true
	_sprite.play(&"emerge")


func _next_forage_step() -> void:
	if _forage_left <= 0.0:
		_state = State.RETURNING
		_hole = home
		_sprite.play(&"run")
		return
	var roll := randf()
	if roll < 0.3:
		_state = State.SNIFFING
		_timer = randf_range(1.0, 2.5)
		_sprite.play(&"idle")
	elif roll < 0.5:
		_state = State.SITTING
		_timer = randf_range(1.5, 3.2)
		_sprite.play(&"sit")
	else:
		var dashing := roll > 0.8
		_state = State.DASHING if dashing else State.WALKING
		var reach := randf_range(40.0, 120.0) if dashing else randf_range(25.0, 90.0)
		_direction = signf(home.global_position.x + randf_range(-LEASH, LEASH) - global_position.x)
		if _direction == 0.0:
			_direction = 1.0
		_target_x = clampf(global_position.x + _direction * reach, home.global_position.x - LEASH, home.global_position.x + LEASH)
		_face(_direction)
		_sprite.play(&"run" if dashing else &"walk")
	_forage_left -= 1.5


func _flee(cat_offset: Vector2) -> void:
	_hole = _best_hole(cat_offset)
	_state = State.FLEEING
	_sprite.play(&"run")


## The nearest hole on this mouse's ground level, preferring one that does not
## mean running past the cat.
func _best_hole(cat_offset: Vector2) -> MouseHole:
	var best: MouseHole = home
	var best_score := INF
	for node: Node in get_tree().get_nodes_in_group(MouseHole.GROUP):
		var hole := node as MouseHole
		var distance := hole.global_position.x - global_position.x
		if absf(hole.global_position.y - global_position.y) > 10.0 or absf(distance) > 2.0 * LEASH:
			continue
		var cat_x := -cat_offset.x # cat is at -offset from us
		var through_cat := signf(distance) == signf(cat_x) and absf(distance) > absf(cat_x)
		var score := absf(distance) + (200.0 if through_cat else 0.0)
		if score < best_score:
			best_score = score
			best = hole
	return best


func _run_home(speed: float, delta: float) -> void:
	var goal_x := _hole.global_position.x
	if absf(goal_x - global_position.x) <= ARRIVE_DISTANCE:
		global_position.x = goal_x
		_state = State.DUCKING
		_sprite.play(&"duck")
	elif not _move_towards(goal_x, speed, delta):
		if _hole != home:
			_hole = home # blocked by a ledge: try the home hole instead
		else:
			_state = State.SITTING # cornered: freeze
			_timer = 1.0
			_sprite.play(&"sit")


## Steps towards `x` along the ground. Returns false once it arrives or is blocked by a cliff or tall ledge.
func _move_towards(x: float, speed: float, delta: float) -> bool:
	var distance := x - global_position.x
	if absf(distance) <= ARRIVE_DISTANCE:
		return false
	var step := signf(distance) * minf(speed * delta, absf(distance))
	var surface_y := SurfaceProbe.find(self, global_position.x + step, global_position.y - 10.0, 22.0)
	if is_nan(surface_y) or absf(surface_y - global_position.y) > MAX_STEP:
		return false
	_face(signf(step))
	global_position = Vector2(global_position.x + step, surface_y)
	return true


func _on_damaged(direction: Vector2, _remaining: float) -> void:
	_state = State.STUNNED
	_timer = STUN_SECONDS
	_knock_speed = direction.x * KNOCKBACK_SPEED
	_sprite.play(&"idle")
	_sprite.pause()


## Skids along the ground with the knockback, slowing down.
func _slide(delta: float) -> void:
	var step := _knock_speed * delta
	var surface_y := SurfaceProbe.find(self, global_position.x + step, global_position.y - 10.0, 22.0)
	if not is_nan(surface_y) and absf(surface_y - global_position.y) <= MAX_STEP:
		global_position = Vector2(global_position.x + step, surface_y)
	_knock_speed = move_toward(_knock_speed, 0.0, 260.0 * delta)


func _on_died(direction: Vector2) -> void:
	var world := get_tree().get_first_node_in_group(&"forest_world") as World
	if world != null:
		world.spawn_animal_food("mouse_meat", global_position, 0.7)
	_state = State.DEAD
	_sprite.play(&"idle")
	_sprite.pause()
	_airborne = false
	_sprite.flip_v = true
	_dead_mark.visible = true
	_dead_mark.position = _sprite.position + Vector2(4.1 * (-1.0 if _sprite.flip_h else 1.0), -0.6)
	_corpse_time = CORPSE_SECONDS


## Flips through the air, bounces once, then lies belly-up with X eyes and fades away.
func _update_death(delta: float) -> void:
	if _airborne:
		_death_velocity.y += DEATH_GRAVITY * delta
		global_position += _death_velocity * delta
		_sprite.rotation += signf(_death_velocity.x) * TAU * 2.0 * delta
		var surface_y := SurfaceProbe.find(self, global_position.x, global_position.y - 14.0, 60.0)
		var landed := not is_nan(surface_y) and global_position.y >= surface_y and _death_velocity.y > 0.0
		if landed:
			global_position.y = surface_y
			if not _bounced:
				_bounced = true
				_death_velocity = Vector2(_death_velocity.x * 0.4, -_death_velocity.y * 0.3)
			else:
				_airborne = false
				_sprite.rotation = 0.0
				_sprite.flip_v = true
				_dead_mark.visible = true
				var flip_x := -1.0 if _sprite.flip_h else 1.0
				_dead_mark.position = _sprite.position + Vector2(4.1 * flip_x, -0.6)
		elif global_position.y > 400.0:
			_remove()
		return
	_corpse_time -= delta
	_sprite.modulate.a = clampf(_corpse_time / CORPSE_SECONDS, 0.0, 1.0)
	_dead_mark.modulate.a = _sprite.modulate.a
	if _corpse_time <= 0.0:
		_remove()


func _remove() -> void:
	gone.emit()
	queue_free()


func _face(direction: float) -> void:
	_sprite.flip_h = direction < 0.0


func _on_animation_finished() -> void:
	match _state:
		State.EMERGING:
			_state = State.SITTING
			_timer = randf_range(1.0, 2.2)
			_sprite.play(&"sit")
		State.DUCKING:
			_state = State.HIDDEN
			_sprite.visible = false
			global_position.x = _hole.global_position.x
			global_position.y = _hole.global_position.y
			home = _hole
			_timer = randf_range(6.0, 14.0)
