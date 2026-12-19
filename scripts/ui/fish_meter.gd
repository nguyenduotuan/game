class_name FishMeter
extends Control
## Minecraft-style meter drawn as a row of fish (full, half, empty).
## It draws a value; it knows nothing about gameplay.

@export var full_texture: Texture2D
@export var half_texture: Texture2D
@export var empty_texture: Texture2D
@export var fish_count: int = 8
@export var spacing: int = 0
## While true the fish flash, e.g. when starving.
@export var alert: bool = false:
	set(value):
		alert = value
		queue_redraw()

var _ratio: float = 1.0


func _ready() -> void:
	custom_minimum_size = Vector2(fish_count * (full_texture.get_width() + spacing) - spacing, full_texture.get_height())


## `ratio` is 0..1.
func set_ratio(ratio: float) -> void:
	_ratio = clampf(ratio, 0.0, 1.0)
	queue_redraw()


func _process(_delta: float) -> void:
	if alert:
		queue_redraw()


func _draw() -> void:
	var halves := ceili(_ratio * fish_count * 2.0)
	var tint := Color(1, 0.55, 0.5) if alert and int(Time.get_ticks_msec() / 300) % 2 == 0 else Color.WHITE
	for i in fish_count:
		var texture := empty_texture
		if halves >= (i + 1) * 2:
			texture = full_texture
		elif halves == i * 2 + 1:
			texture = half_texture
		draw_texture(texture, Vector2(i * (full_texture.get_width() + spacing), 0), tint)
