class_name CatAnimator
extends AnimatedSprite2D
## Chooses the cat's animation from its movement state (presentation only).
##
## It reads a CatController but never changes it, so physics and input are
## untouched. After `rest_delay` seconds of standing still the cat sits or
## lies down at random, and wakes as soon as it moves or leaves the floor.

const SHEET: Texture2D = preload("res://assets/sprites/cat_sheet.png")
const CELL_SIZE := Vector2i(32, 24)

## name: [row in the sheet, frame count, frames per second, loops]
## Keep in sync with assets/placeholder/generate_cat_sheet.py.
const ANIMATIONS: Dictionary = {
	&"idle": [0, 12, 6.0, true],
	&"walk": [1, 8, 11.0, true],
	&"run": [2, 8, 16.0, true],
	&"jump_up": [3, 3, 6.5, false],
	&"fall": [4, 4, 9.0, true],
	&"land": [5, 3, 14.0, false],
	&"sit_down": [6, 4, 9.0, false],
	&"sit_idle": [7, 8, 5.0, true],
	&"lay_down": [8, 5, 8.0, false],
	&"lay_idle": [9, 8, 3.0, true],
	&"shake": [10, 10, 16.0, false],
	&"attack": [11, 6, 18.0, false],
	&"sprint": [12, 8, 22.0, true],
}
const REST_POSES: Array[StringName] = [&"sit", &"lay"]
const MIN_MOVING_SPEED := 4.0
## Seconds a wet cat stands still before shaking itself dry.
const SHAKE_DELAY := 0.3

@export var controller: CatController
## Optional: when set, a wet cat shakes itself dry after standing still.
@export var wetness: CatWetness
## Optional: plays the attack animation when the cat attacks.
@export var attack: CatAttack
## Seconds of standing still before the cat sits or lies down.
@export var rest_delay: float = 5.0
## Horizontal speed (fraction of walk_speed) from which the walk becomes a run.
@export_range(0.1, 1.0) var run_speed_ratio: float = 0.75

## True for another player's cat: the pose is set by `play_driven`, not by the controller.
var driven: bool = false

var _idle_time: float = 0.0
var _was_airborne: bool = false
var _resting: bool = false


func _ready() -> void:
	sprite_frames = build_frames(SHEET)
	animation_finished.connect(_on_animation_finished)
	if attack != null:
		attack.attack_started.connect(_on_attack_started)
	play(&"idle")


## Swaps the fur (a race's sheet has the same layout), keeping the current animation and frame.
func set_sheet(sheet: Texture2D) -> void:
	var current := animation
	var current_frame := frame
	var was_playing := is_playing()
	sprite_frames = build_frames(sheet)
	play(current)
	set_frame_and_progress(current_frame, 0.0)
	if not was_playing:
		pause()


## Shows the pose another player's client sent (multiplayer) instead of working it out here.
func play_driven(animation_name: StringName, speed: float) -> void:
	driven = true
	if sprite_frames.has_animation(animation_name):
		_play(animation_name)
	speed_scale = speed


func _physics_process(delta: float) -> void:
	if driven:
		return
	if animation == &"attack" and is_playing():
		return # the swipe plays out whatever the cat is doing
	if controller.is_on_floor():
		_update_grounded(delta)
	else:
		_idle_time = 0.0
		_was_airborne = true
		_resting = false
		speed_scale = 1.0
		_play(&"jump_up" if controller.velocity.y < 0.0 else &"fall")


func _update_grounded(delta: float) -> void:
	if _was_airborne:
		_was_airborne = false
		_idle_time = 0.0
		_play(&"land")
		return

	var speed := absf(controller.velocity.x)
	if speed > MIN_MOVING_SPEED or not is_zero_approx(controller.move_direction):
		_idle_time = 0.0
		_resting = false
		if controller.sprint_requested and speed > controller.walk_speed * 1.1:
			speed_scale = 1.0
			_play(&"sprint")
		elif speed >= controller.walk_speed * run_speed_ratio:
			speed_scale = 1.0
			_play(&"run")
		else:
			speed_scale = clampf(speed / 50.0, 0.6, 1.3)
			_play(&"walk")
		return

	speed_scale = 1.0
	if animation in [&"land", &"shake"] and is_playing():
		return # let the landing or shake finish while standing still
	_idle_time += delta
	if wetness != null and not _resting and wetness.wants_to_shake() and _idle_time >= SHAKE_DELAY:
		wetness.start_spray()
		_play(&"shake")
		return
	if not _resting:
		if animation != &"idle":
			_play(&"idle")
		if _idle_time >= rest_delay:
			_start_resting()


func _start_resting() -> void:
	_resting = true
	_play(StringName("%s_down" % REST_POSES.pick_random()))


func _play(animation_name: StringName) -> void:
	if animation != animation_name:
		play(animation_name)


## Holds the current frame for a moment: the "hit stop" that makes a hit feel solid.
func freeze(seconds: float) -> void:
	speed_scale = 0.0
	get_tree().create_timer(seconds).timeout.connect(func() -> void: speed_scale = 1.0)


func _on_attack_started() -> void:
	_idle_time = 0.0
	_resting = false
	speed_scale = 1.0
	play(&"attack")


func _on_animation_finished() -> void:
	match animation:
		&"attack":
			play(&"idle")
		&"land":
			play(&"idle")
		&"shake":
			if wetness != null:
				wetness.finish_shake()
			_idle_time = 0.0
			play(&"idle")
		&"sit_down":
			play(&"sit_idle")
		&"lay_down":
			play(&"lay_idle")


static func build_frames(sheet: Texture2D) -> SpriteFrames:
	var frames := SpriteFrames.new()
	frames.remove_animation(&"default")
	for animation_name: StringName in ANIMATIONS:
		var info: Array = ANIMATIONS[animation_name]
		frames.add_animation(animation_name)
		frames.set_animation_speed(animation_name, info[2])
		frames.set_animation_loop(animation_name, info[3])
		for column: int in info[1]:
			var frame := AtlasTexture.new()
			frame.atlas = sheet
			frame.region = Rect2(Vector2(column * CELL_SIZE.x, info[0] * CELL_SIZE.y), CELL_SIZE)
			frames.add_frame(animation_name, frame)
	return frames
