class_name TouchControls
extends Control
## Container for the on-screen controls. Hidden on devices without a touch
## screen unless `always_show` is enabled (useful when testing on desktop with
## "Emulate Touch From Mouse" turned on).

@export var always_show: bool = false


func _ready() -> void:
	visible = always_show or DisplayServer.is_touchscreen_available()
