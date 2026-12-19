class_name PixelBar
extends Control
## Segmented pixel-art bar. It draws a value; it knows nothing about gameplay.
## A pale "trail" lingers when the value drops, then slides down to it.

@export var fill_color: Color = Color(0.45, 0.8, 0.4)
## Colour used once the bar is at or below `low_threshold`.
@export var low_color: Color = Color(0.9, 0.25, 0.22)
@export_range(0.0, 1.0) var low_threshold: float = 0.25
@export var back_color: Color = Color(0.05, 0.1, 0.11)
@export var border_color: Color = Color(0.02, 0.04, 0.05)
@export var alert_color: Color = Color(0.95, 0.3, 0.25)
@export var trail_color: Color = Color(0.96, 0.92, 0.8)
## Number of segments (dividers drawn over the fill).
@export var segments: int = 4
## While true the border flashes, e.g. when starving.
@export var alert: bool = false:
	set(value):
		alert = value
		queue_redraw()

var _value: float = 1.0
var _trail: float = 1.0
var _has_value: bool = false


## `ratio` is 0..1.
func set_ratio(ratio: float) -> void:
	_value = clampf(ratio, 0.0, 1.0)
	if _value >= _trail or not _has_value:
		_has_value = true
		_trail = _value
	queue_redraw()


func _process(delta: float) -> void:
	if _trail > _value:
		_trail = move_toward(_trail, _value, 0.35 * delta)
		queue_redraw()
	elif alert:
		queue_redraw() # keeps the border flashing


func _draw() -> void:
	var width := int(size.x)
	var height := int(size.y)
	var flash_on := alert and int(Time.get_ticks_msec() / 300) % 2 == 0
	draw_rect(Rect2(0, 0, width, height), alert_color if flash_on else border_color)
	var inner := Rect2(1, 1, width - 2, height - 2)
	draw_rect(inner, back_color)
	var trail_width := int(roundf(inner.size.x * _trail))
	draw_rect(Rect2(inner.position, Vector2(trail_width, inner.size.y)), trail_color)
	var fill_width := int(roundf(inner.size.x * _value))
	if fill_width > 0:
		var color := low_color if _value <= low_threshold else fill_color
		draw_rect(Rect2(inner.position, Vector2(fill_width, inner.size.y)), color)
		draw_rect(Rect2(inner.position, Vector2(fill_width, 1)), color.lightened(0.4))
		draw_rect(Rect2(inner.position + Vector2(0, inner.size.y - 1), Vector2(fill_width, 1)), color.darkened(0.35))
	for i in range(1, segments):
		var x := inner.position.x + int(inner.size.x * i / segments)
		draw_rect(Rect2(x, inner.position.y, 1, inner.size.y), back_color)
