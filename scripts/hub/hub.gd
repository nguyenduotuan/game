class_name Hub
extends Node2D
## Placeholder side-scrolling hub: a handcrafted test space for the local cat.
## Remote players, class selection and session UI will be added in later phases.

signal exit_requested

const WORLD_SIZE := Vector2i(960, 270)

@onready var _player: CatController = $Cat
@onready var _camera: Camera2D = $Camera2D


func _ready() -> void:
	_camera.limit_left = 0
	_camera.limit_top = 0
	_camera.limit_right = WORLD_SIZE.x
	_camera.limit_bottom = WORLD_SIZE.y
	_camera.global_position = _player.global_position


func _physics_process(_delta: float) -> void:
	_camera.global_position = _player.global_position


func _unhandled_input(event: InputEvent) -> void:
	# "pause" doubles as "back to menu" until a real pause/menu flow exists.
	if event.is_action_pressed(&"pause"):
		exit_requested.emit()
