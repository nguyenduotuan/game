class_name MainMenu
extends Control
## Presentation only: forwards the player's intent as signals. The Main scene
## decides what happens next.

signal play_requested
signal quit_requested

@onready var _play_button: Button = %PlayButton
@onready var _quit_button: Button = %QuitButton


func _ready() -> void:
	_play_button.pressed.connect(play_requested.emit)
	_quit_button.pressed.connect(quit_requested.emit)
	_play_button.grab_focus()
