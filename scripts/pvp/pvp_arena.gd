class_name PvpArena
extends Node2D
## A PvP stage: painted tiles, one-way platforms, a themed backdrop, spawn points and the
## blast zone. It is level data and presentation only; the rules (lives, respawns, winner)
## belong to PvpMatch. The camera is fixed, so the whole stage fits the 480 x 270 screen.
##
## Scenes are built by assets/placeholder/generate_arena_scenes.gd (the layouts live
## there); open them in the editor to tweak tiles and platforms afterwards.

## Cats that leave this rectangle lose a life.
@export var blast_zone: Rect2 = Rect2(-64, -96, 608, 430)
@export var camera_center: Vector2 = Vector2(240, 135)


## Where cats land after their balloon releases them (global positions, at the feet).
func spawn_points() -> Array[Vector2]:
	var points: Array[Vector2] = []
	for marker in $Spawns.get_children():
		points.append((marker as Marker2D).global_position)
	return points
