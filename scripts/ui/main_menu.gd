class_name MainMenu
extends Control
## Presentation only: forwards the player's intent as signals. The Main scene
## decides what happens next. Everything else here is decorative animation.

signal play_requested
signal card_games_requested
signal profile_requested
signal quit_requested

## Cat sheet layout; keep in sync with CatAnimator.ANIMATIONS.
const SHEET_COLUMNS := 12
const SHEET_ROWS := 13
const WALK := [1, 8, 11.0]
const SIT_DOWN := [6, 4, 9.0]
const SIT_IDLE := [7, 8, 5.0]
const GROUND_Y := 262.0
## [sheet, start x, sit x, delay]
const CAT_ENTRANCES := [
	["res://assets/sprites/cat_sheet.png", -24.0, 112.0, 0.6],
	["res://assets/sprites/cat_sheet_siamese.png", 504.0, 372.0, 1.2],
	["res://assets/sprites/cat_sheet_russian_blue.png", -24.0, 66.0, 2.0],
	["res://assets/sprites/cat_sheet_bengal.png", 504.0, 418.0, 2.6],
]
const WALK_SPEED := 34.0

@onready var _play_button: Button = %PlayButton
@onready var _card_games_button: Button = %CardGamesButton
@onready var _profile_button: Button = %ProfileButton
@onready var _quit_button: Button = %QuitButton
@onready var _sign: Control = %Sign
@onready var _buttons: Control = %Buttons
@onready var _fog: Control = %Fog
@onready var _rays: Control = %Rays
@onready var _cats: Node2D = %Cats

var _cat_states: Array[Dictionary] = []
var _time := 0.0


func _ready() -> void:
	_play_button.pressed.connect(play_requested.emit)
	_card_games_button.pressed.connect(card_games_requested.emit)
	_profile_button.pressed.connect(profile_requested.emit)
	_quit_button.pressed.connect(quit_requested.emit)
	_play_button.grab_focus()
	_play_intro.call_deferred()
	for entrance: Array in CAT_ENTRANCES:
		_spawn_cat(entrance[0], entrance[1], entrance[2], entrance[3])


func _process(delta: float) -> void:
	_time += delta
	_fog.position.x = -20.0 + sin(_time * 0.15) * 20.0
	_rays.modulate.a = 0.45 + sin(_time * 0.6) * 0.15
	for cat in _cat_states:
		_update_cat(cat, delta)


## Runs after containers have laid out, so the sign and buttons have final positions.
func _play_intro() -> void:
	var sign_rest := _sign.position
	_sign.position.y -= 160.0
	var tween := create_tween()
	tween.tween_property(_sign, "position", sign_rest, 0.9) \
			.set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	var offset := 280.0
	for button: Control in _buttons.get_children():
		var rest := button.position
		button.position.x += offset
		button.modulate.a = 0.0
		var slide := create_tween().set_parallel()
		slide.tween_property(button, "position", rest, 0.5).set_delay(0.5 + offset / 1400.0) \
				.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		slide.tween_property(button, "modulate:a", 1.0, 0.4).set_delay(0.5 + offset / 1400.0)
		offset += 70.0
	tween.tween_callback(_start_sign_sway)


func _start_sign_sway() -> void:
	_sign.pivot_offset = Vector2(_sign.size.x / 2.0, 0.0)
	var sway := create_tween().set_loops()
	sway.tween_property(_sign, "rotation", deg_to_rad(1.2), 1.8).set_trans(Tween.TRANS_SINE)
	sway.tween_property(_sign, "rotation", deg_to_rad(-1.2), 1.8).set_trans(Tween.TRANS_SINE)


func _spawn_cat(sheet_path: String, start_x: float, sit_x: float, delay: float) -> void:
	var sprite := Sprite2D.new()
	sprite.texture = load(sheet_path)
	sprite.hframes = SHEET_COLUMNS
	sprite.vframes = SHEET_ROWS
	sprite.centered = true
	sprite.offset = Vector2(0, -12)
	sprite.position = Vector2(start_x, GROUND_Y)
	sprite.flip_h = sit_x < start_x
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_cats.add_child(sprite)
	_cat_states.append({
		"sprite": sprite, "target_x": sit_x, "delay": delay,
		"anim": WALK, "frame_time": 0.0,
	})


func _update_cat(cat: Dictionary, delta: float) -> void:
	if cat.delay > 0.0:
		cat.delay -= delta
		return
	var sprite: Sprite2D = cat.sprite
	var anim: Array = cat.anim
	cat.frame_time += delta
	var frame := int(cat.frame_time * anim[2])
	if anim == SIT_DOWN and frame >= anim[1]:
		cat.anim = SIT_IDLE
		cat.frame_time = 0.0
		frame = 0
		anim = SIT_IDLE
	sprite.frame = anim[0] * SHEET_COLUMNS + frame % anim[1]
	if anim == WALK:
		sprite.position.x = move_toward(sprite.position.x, cat.target_x, WALK_SPEED * delta)
		if is_equal_approx(sprite.position.x, cat.target_x):
			cat.anim = SIT_DOWN
			cat.frame_time = 0.0
			# Settled cats face the sign in the middle.
			sprite.flip_h = sprite.position.x > size.x / 2.0
