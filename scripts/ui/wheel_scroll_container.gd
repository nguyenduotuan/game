class_name WheelScrollContainer
extends ScrollContainer
## A horizontal-only ScrollContainer that also scrolls with the vertical mouse wheel.

const WHEEL_STEP := 64


func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button == null or not button.pressed:
		return
	if button.button_index == MOUSE_BUTTON_WHEEL_DOWN:
		scroll_horizontal += WHEEL_STEP
		accept_event()
	elif button.button_index == MOUSE_BUTTON_WHEEL_UP:
		scroll_horizontal -= WHEEL_STEP
		accept_event()
