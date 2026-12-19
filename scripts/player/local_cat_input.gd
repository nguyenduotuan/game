class_name LocalCatInput
extends Node
## Feeds the local player's Input Map actions into a CatController (movement, attack and
## ability intents).
##
## Keyboard/mouse and touch controls both trigger the same actions, so this
## node never needs to know which device is used. Remote cats and bots simply do not
## get this node and set the controller's intents themselves.

@export var controller: CatController
## Turned off while menus such as the inventory are open; the cat then stands still.
@export var input_enabled: bool = true


func _init() -> void:
	# Run before the controller so input is applied in the same physics tick.
	process_physics_priority = -1


func _physics_process(_delta: float) -> void:
	if not input_enabled:
		controller.move_direction = 0.0
		controller.jump_requested = false
		controller.sprint_requested = false
		controller.attack_requested = false
		controller.ability_requested = false
		return
	controller.move_direction = Input.get_axis(&"move_left", &"move_right")
	# Holding jump keeps requesting it; the controller only acts on it while on
	# the floor, so the cat re-jumps on each landing.
	controller.jump_requested = Input.is_action_pressed(&"jump")
	controller.sprint_requested = Input.is_action_pressed(&"sprint")
	if Input.is_action_just_pressed(&"dash"):
		controller.dash_requested = true
	if Input.is_action_just_pressed(&"primary_attack"):
		controller.attack_requested = true
	if Input.is_action_just_pressed(&"ability_primary"):
		controller.ability_requested = true
		controller.aim = Vector2(Input.get_axis(&"move_left", &"move_right"), Input.get_axis(&"aim_up", &"aim_down"))
