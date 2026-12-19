class_name LocalCatInput
extends Node
## Feeds the local player's Input Map actions into a CatController.
##
## Keyboard/mouse and touch controls both trigger the same actions, so this
## node never needs to know which device is used. Remote cats simply do not
## get this node.

@export var controller: CatController


func _init() -> void:
	# Run before the controller so input is applied in the same physics tick.
	process_physics_priority = -1


func _physics_process(_delta: float) -> void:
	controller.move_direction = Input.get_axis(&"move_left", &"move_right")
	# Holding jump keeps requesting it; the controller only acts on it while on
	# the floor, so the cat re-jumps on each landing.
	controller.jump_requested = Input.is_action_pressed(&"jump")
