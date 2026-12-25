class_name TouchControls
extends Control
## Container for the on-screen controls. Hidden on devices without a touch
## screen unless `always_show` is enabled (useful when testing on desktop with
## "Emulate Touch From Mouse" turned on).

@export var always_show: bool = false


func _ready() -> void:
	visible = always_show or DisplayServer.is_touchscreen_available()


## Shows the USE button only while something can be interacted with.
func set_interact_visible(is_visible_now: bool) -> void:
	$InteractButton.visible = is_visible_now
