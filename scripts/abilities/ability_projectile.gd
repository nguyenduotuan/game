class_name AbilityProjectile
extends Node2D
## A shot thrown by a PROJECTILE ability. It flies straight, stops at the ground layer,
## and hits the first Hittable it touches through the thrower's CatAttack.land_hit(),
## so experience, lifesteal and kills are handled exactly like a claw hit.

const WORLD_MASK := 1
const RADIUS := 4.0

var velocity: Vector2 = Vector2.ZERO
var damage: float = 0.0
var color: Color = Color.WHITE
## The cat that threw it (never hit by its own shot).
var thrower: Node2D
var attack: CatAttack

var _time_left: float = 1.0


func setup(from_attack: CatAttack, from_cat: Node2D, shot_velocity: Vector2, flight_seconds: float,
		shot_damage: float, shot_color: Color) -> void:
	attack = from_attack
	thrower = from_cat
	velocity = shot_velocity
	_time_left = flight_seconds
	damage = shot_damage
	color = shot_color
	z_index = CombatFx.EFFECT_Z


func _physics_process(delta: float) -> void:
	_time_left -= delta
	if _time_left <= 0.0:
		_fizzle()
		return
	var step := velocity * delta
	var query := PhysicsRayQueryParameters2D.create(global_position, global_position + step, WORLD_MASK)
	query.hit_from_inside = true
	if not get_world_2d().direct_space_state.intersect_ray(query).is_empty():
		_fizzle()
		return
	global_position += step
	for target in Hittable.in_circle(get_tree(), global_position, RADIUS, thrower):
		if is_instance_valid(attack):
			attack.land_hit(target, damage)
		_fizzle()
		return


func _draw() -> void:
	var dark := color.darkened(0.45)
	draw_rect(Rect2(-3, -3, 6, 6), dark)
	draw_rect(Rect2(-2, -2, 4, 4), color)
	draw_rect(Rect2(-1, -1, 2, 2), color.lightened(0.6))


func _fizzle() -> void:
	CombatFx.burst(get_parent(), global_position, color, 5, Vector2(signf(velocity.x), 0.0), 60.0)
	queue_free()
