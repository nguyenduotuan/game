class_name TouchJoystick
extends Control
## On-screen joystick that presses the move_left / move_right Input Map actions, and
## aim_up / aim_down when pushed far up or down (the direction of Smash-style abilities).
##
## Gameplay never reads this node; it only sees the actions, exactly as if a
## keyboard was used (TD-026, TD-028).

@export var left_action: StringName = &"move_left"
@export var right_action: StringName = &"move_right"
@export var up_action: StringName = &"aim_up"
@export var down_action: StringName = &"aim_down"
@export_range(0.0, 1.0) var dead_zone: float = 0.25
## How far the stick must be pushed vertically to aim up or down.
@export_range(0.0, 1.0) var aim_threshold: float = 0.55

var _finger: int = -1
var _knob_offset: Vector2 = Vector2.ZERO

@onready var _radius: float = minf(size.x, size.y) * 0.5


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed and _finger == -1 and get_global_rect().has_point(touch.position):
			_finger = touch.index
			_update_knob(touch.position)
		elif not touch.pressed and touch.index == _finger:
			_release()
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == _finger:
			_update_knob(drag.position)


func _exit_tree() -> void:
	_release()


func _draw() -> void:
	var center := size * 0.5
	draw_circle(center, _radius, Color(1, 1, 1, 0.15))
	draw_circle(center + _knob_offset, _radius * 0.4, Color(1, 1, 1, 0.4))


func _update_knob(screen_position: Vector2) -> void:
	var center := get_global_rect().get_center()
	_knob_offset = (screen_position - center).limit_length(_radius)
	var horizontal := _knob_offset.x / _radius
	if absf(horizontal) < dead_zone:
		Input.action_release(left_action)
		Input.action_release(right_action)
	elif horizontal < 0.0:
		Input.action_release(right_action)
		Input.action_press(left_action, -horizontal)
	else:
		Input.action_release(left_action)
		Input.action_press(right_action, horizontal)
	var vertical := _knob_offset.y / _radius
	_set_action(up_action, vertical < -aim_threshold)
	_set_action(down_action, vertical > aim_threshold)
	queue_redraw()


func _set_action(action: StringName, pressed: bool) -> void:
	if pressed:
		Input.action_press(action)
	else:
		Input.action_release(action)


func _release() -> void:
	_finger = -1
	_knob_offset = Vector2.ZERO
	Input.action_release(left_action)
	Input.action_release(right_action)
	Input.action_release(up_action)
	Input.action_release(down_action)
	queue_redraw()
