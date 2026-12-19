class_name SurfaceProbe
extends RefCounted
## Finds the ground surface under a point, so walking animals follow the terrain
## instead of using hard-coded heights.

const WORLD_LAYER_MASK := 1


## Returns the y of the first world collider between from_y and from_y + reach
## at `x`, or NAN when there is none (a cliff or a pond).
static func find(node: Node2D, x: float, from_y: float, reach: float = 40.0) -> float:
	var query := PhysicsRayQueryParameters2D.create(Vector2(x, from_y), Vector2(x, from_y + reach), WORLD_LAYER_MASK)
	var hit := node.get_world_2d().direct_space_state.intersect_ray(query)
	return NAN if hit.is_empty() else (hit["position"] as Vector2).y
