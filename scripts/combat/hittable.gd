class_name Hittable
extends Node
## Anything a cat's attack or ability can hit: an animal (AnimalHealth) or another cat
## (CatHurtbox). It sits as a child of the thing that gets hit, joins the `attackable`
## group, and the attacker only talks to this interface.
##
## Damage is expressed on the cat's scale (a cat has 100 health, a basic attack deals 10).

const GROUP := &"attackable"

## Experience the attacker gets for killing it.
@export var xp_reward: int = 0
## Offset from the owner's origin to the middle of its body.
@export var hit_offset: Vector2 = Vector2.ZERO
## Extra reach around the body centre, so fast or small targets are still hittable.
@export var hit_radius: float = 7.0

var alive: bool = true


## The thing this hittable belongs to.
func body() -> Node2D:
	return get_parent() as Node2D


func hit_center() -> Vector2:
	return body().global_position + hit_offset


func can_be_hit() -> bool:
	return alive


## Applies `damage` (already adjusted by the attacker). Returns true when this hit killed the target.
## `attacker` is the attacking body (a cat) when there is one, so a target never hits itself.
func take_hit(_damage: float, _attacker_position: Vector2, _attacker: Node = null) -> bool:
	return false


## Every hittable whose centre is inside `rect` (grown by its own reach), skipping `ignore`'s own.
static func in_rect(tree: SceneTree, rect: Rect2, ignore: Node = null) -> Array[Hittable]:
	var found: Array[Hittable] = []
	for node: Node in tree.get_nodes_in_group(GROUP):
		var target := node as Hittable
		if target.body() != ignore and target.can_be_hit() and rect.grow(target.hit_radius).has_point(target.hit_center()):
			found.append(target)
	return found


## Every hittable within `radius` of `center` (plus its own reach), skipping `ignore`'s own.
static func in_circle(tree: SceneTree, center: Vector2, radius: float, ignore: Node = null) -> Array[Hittable]:
	var found: Array[Hittable] = []
	for node: Node in tree.get_nodes_in_group(GROUP):
		var target := node as Hittable
		if target.body() != ignore and target.can_be_hit() and target.hit_center().distance_to(center) <= radius + target.hit_radius:
			found.append(target)
	return found
