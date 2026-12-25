class_name CatSense
extends RefCounted
## What animals know about the cats: where the nearest one is. Cats join the
## "cats" group, so this works unchanged with several (remote) cats later.

const GROUP := &"cats"
## Height above the cat's feet used as its body centre.
const BODY_CENTER := Vector2(0.0, -7.0)


## Vector from the nearest cat's body to `point`, or Vector2.INF if there is no cat.
static func offset_from_nearest(tree: SceneTree, point: Vector2) -> Vector2:
	var best := Vector2.INF
	for cat: Node in tree.get_nodes_in_group(GROUP):
		var offset := point - ((cat as Node2D).global_position + BODY_CENTER)
		if best == Vector2.INF or offset.length() < best.length():
			best = offset
	return best
