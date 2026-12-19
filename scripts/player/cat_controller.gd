class_name CatController
extends CharacterBody2D
## Classic 2D platformer movement for a cat (TD-011).
##
## This script only simulates movement. It does not read input: whoever drives
## the cat (a local input component now, replicated state for remote players
## later) sets `move_direction` and `jump_requested`.

@export var walk_speed: float = 90.0
@export var acceleration: float = 900.0
@export var jump_velocity: float = -280.0 # ~40 px apex, 2.5 tiles of the 16 px grid

## Horizontal intent in the range -1.0 .. 1.0.
var move_direction: float = 0.0
## Set to true to request a jump; consumed on the next physics tick.
var jump_requested: bool = false

var _gravity: float = ProjectSettings.get_setting("physics/2d/default_gravity")

@onready var _visual: Node2D = $Visual


func _physics_process(delta: float) -> void:
	if not is_on_floor():
		velocity.y += _gravity * delta
	elif jump_requested:
		velocity.y = jump_velocity
	jump_requested = false

	velocity.x = move_toward(velocity.x, move_direction * walk_speed, acceleration * delta)
	if not is_zero_approx(move_direction):
		_visual.scale.x = signf(move_direction)

	move_and_slide()
