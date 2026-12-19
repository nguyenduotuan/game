class_name GameModeMenu
extends Control
## Presentation only: lets the player pick a game mode and forwards the intent
## as signals. The Main scene decides what happens next. Placeholder cards in
## the scene are non-interactive until their modes exist.

signal mode_selected(mode_id: StringName)
signal back_requested

const MODE_INFINITE: StringName = &"infinite"

@onready var _infinite_button: Button = %InfiniteButton
@onready var _back_button: Button = %BackButton


func _ready() -> void:
	_infinite_button.pressed.connect(mode_selected.emit.bind(MODE_INFINITE))
	_back_button.pressed.connect(back_requested.emit)
	_infinite_button.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		back_requested.emit()
