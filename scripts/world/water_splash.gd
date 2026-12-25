class_name WaterSplash
extends Node2D
## One-shot splash at the water surface: an animated crown plus flying droplets.
## Spawned by WaterZone; frees itself when finished.

const SHEET: Texture2D = preload("res://assets/sprites/water_splash.png")
const CELL_SIZE := Vector2i(32, 24)
const FRAME_COUNT := 6
const BIG_STRENGTH := 0.7

@onready var _sprite: AnimatedSprite2D = $Sprite
@onready var _droplets: CPUParticles2D = $Droplets


## strength ~0.3 (gentle) to 1.4 (hard landing). Call before adding to the tree.
func setup(strength: float) -> void:
	set_meta(&"strength", strength)


func _ready() -> void:
	var strength: float = get_meta(&"strength", 1.0)
	_sprite.sprite_frames = _build_frames(1 if strength >= BIG_STRENGTH else 0)
	_sprite.play(&"splash")
	scale = Vector2.ONE * 0.8
	_droplets.amount = clampi(int(6 + strength * 8), 6, 18)
	_droplets.initial_velocity_min = 35.0 * strength
	_droplets.initial_velocity_max = 85.0 * strength
	_droplets.emitting = true
	get_tree().create_timer(1.2).timeout.connect(queue_free)


func _build_frames(row: int) -> SpriteFrames:
	var frames := SpriteFrames.new()
	frames.remove_animation(&"default")
	frames.add_animation(&"splash")
	frames.set_animation_speed(&"splash", 18.0)
	frames.set_animation_loop(&"splash", false)
	for column in FRAME_COUNT:
		var frame := AtlasTexture.new()
		frame.atlas = SHEET
		frame.region = Rect2(Vector2(column * CELL_SIZE.x, row * CELL_SIZE.y), CELL_SIZE)
		frames.add_frame(&"splash", frame)
	return frames
