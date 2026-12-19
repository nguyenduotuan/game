class_name CombatFx
extends RefCounted
## Short-lived hit effects: claw slash, impact spark, debris bursts and floating
## text. Each one adds itself to `parent` and removes itself when finished.

const SLASH_SHEET: Texture2D = preload("res://assets/sprites/claw_slash.png")
const SPARK_SHEET: Texture2D = preload("res://assets/sprites/hit_spark.png")
const X_EYES: Texture2D = preload("res://assets/sprites/x_eyes.png")
const EFFECT_Z := 20
## Swap this file for any sound you have the rights to.
const HIT_SOUND: AudioStream = preload("res://assets/audio/hit.wav")


static func hit_sound(parent: Node, world_position: Vector2) -> void:
	var player := AudioStreamPlayer2D.new()
	player.stream = HIT_SOUND
	player.volume_db = -4.0
	player.pitch_scale = randf_range(0.9, 1.12)
	parent.add_child(player)
	player.global_position = world_position
	player.finished.connect(player.queue_free)
	player.play()


## The cat's claw swipe, in the local space of `parent` (so it mirrors with the cat).
static func slash(parent: Node2D, local_position: Vector2) -> AnimatedSprite2D:
	return _one_shot(parent, SLASH_SHEET, Vector2i(32, 24), 4, 24.0, local_position)


static func spark(parent: Node, world_position: Vector2, big: bool) -> void:
	var sprite := _one_shot(parent, SPARK_SHEET, Vector2i(16, 16), 4, 22.0, Vector2.ZERO)
	sprite.global_position = world_position
	if big:
		sprite.scale = Vector2(1.5, 1.5)


## A one-shot puff of pixels thrown away from the hit. `gravity` can be negative (bubbles).
static func burst(parent: Node, world_position: Vector2, color: Color, amount: int, direction: Vector2,
		gravity: float = 220.0) -> void:
	var particles := CPUParticles2D.new()
	particles.emitting = false
	particles.one_shot = true
	particles.explosiveness = 1.0
	particles.amount = amount
	particles.lifetime = 0.55
	particles.direction = Vector2(direction.x, -0.7).normalized()
	particles.spread = 55.0
	particles.gravity = Vector2(0.0, gravity)
	particles.initial_velocity_min = 30.0
	particles.initial_velocity_max = 90.0
	particles.scale_amount_min = 1.0
	particles.scale_amount_max = 2.0
	var fade := Gradient.new()
	fade.colors = PackedColorArray([color, Color(color, 0.0)])
	particles.color_ramp = fade
	particles.z_index = EFFECT_Z
	parent.add_child(particles)
	particles.global_position = world_position
	particles.finished.connect(particles.queue_free)
	particles.emitting = true


static func popup(parent: Node, world_position: Vector2, text: String, color: Color) -> void:
	var label := Label.new()
	var settings := LabelSettings.new()
	settings.font_size = 8
	settings.font_color = color
	settings.outline_size = 3
	settings.outline_color = Color(0.05, 0.08, 0.09)
	label.label_settings = settings
	label.text = text
	label.z_index = EFFECT_Z
	parent.add_child(label)
	label.reset_size()
	label.global_position = world_position - label.size * 0.5
	label.pivot_offset = label.size * 0.5
	label.scale = Vector2(1.6, 1.6)
	var tween := label.create_tween().set_parallel(true)
	tween.tween_property(label, "scale", Vector2.ONE, 0.12)
	tween.tween_property(label, "position:y", label.position.y - 14.0, 0.9)
	tween.tween_property(label, "modulate:a", 0.0, 0.35).set_delay(0.6)
	tween.chain().tween_callback(label.queue_free)


static func _one_shot(parent: Node, sheet: Texture2D, cell: Vector2i, count: int, fps: float,
		local_position: Vector2) -> AnimatedSprite2D:
	var frames := SpriteFrames.new()
	frames.remove_animation(&"default")
	frames.add_animation(&"play")
	frames.set_animation_speed(&"play", fps)
	frames.set_animation_loop(&"play", false)
	for i in count:
		var frame := AtlasTexture.new()
		frame.atlas = sheet
		frame.region = Rect2(Vector2(i * cell.x, 0), cell)
		frames.add_frame(&"play", frame)
	var sprite := AnimatedSprite2D.new()
	sprite.sprite_frames = frames
	sprite.z_index = EFFECT_Z
	sprite.position = local_position
	parent.add_child(sprite)
	sprite.animation_finished.connect(sprite.queue_free)
	sprite.play(&"play")
	return sprite
