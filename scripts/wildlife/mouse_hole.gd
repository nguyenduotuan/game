class_name MouseHole
extends Node2D
## A burrow mound on the ground. Mice come out of and dive back into it. It sits
## in front of the mouse sprite, which hides the mouse's lower body.

const GROUP := &"mouse_holes"


func _ready() -> void:
	add_to_group(GROUP)
	_snap_to_ground()


## Sits the mound on the terrain surface, whatever the level's heights are.
func _snap_to_ground() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	var surface_y := SurfaceProbe.find(self, global_position.x, global_position.y - 24.0, 48.0)
	if not is_nan(surface_y):
		global_position.y = surface_y
