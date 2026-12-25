class_name TouchActionButton
extends Control
## On-screen button that presses a single Input Map action while touched.

@export var action: StringName = &"jump"
@export var label_text: String = ""

var _finger: int = -1


func _ready() -> void:
	# A hidden button must not keep an action held or react to touches.
	visibility_changed.connect(_on_visibility_changed)


func _on_visibility_changed() -> void:
	if _finger != -1 and not is_visible_in_tree():
		_release()

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed and _finger == -1 and get_global_rect().has_point(touch.position):
			_finger = touch.index
			Input.action_press(action)
			queue_redraw()
		elif not touch.pressed and touch.index == _finger:
			_release()


func _exit_tree() -> void:
	_release()


func _draw() -> void:
	var pressed := _finger != -1
	var center := size * 0.5
	draw_circle(center, minf(size.x, size.y) * 0.5, Color(1, 1, 1, 0.45 if pressed else 0.2))
	var font := get_theme_default_font()
	var font_size := get_theme_default_font_size()
	var text_size := font.get_string_size(label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
	var baseline := center + Vector2(-text_size.x * 0.5, font.get_ascent(font_size) - text_size.y * 0.5)
	draw_string(font, baseline, label_text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)


func _release() -> void:
	_finger = -1
	Input.action_release(action)
	queue_redraw()
