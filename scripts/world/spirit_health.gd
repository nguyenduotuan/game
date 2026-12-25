class_name SpiritHealth
extends Hittable
## Host-owned health for one forest spirit.

@export var max_health: float = 24.0

var world: World
var enemy_id: int = -1
var is_boss: bool = false
var health: float = 0.0


func _ready() -> void:
	health = max_health
	add_to_group(GROUP)
	var spirit := get_parent() as SpiritEnemy
	world = spirit.world
	enemy_id = spirit.enemy_id
	is_boss = spirit.boss
	xp_reward = 20 if is_boss else 6


func take_hit(damage: float, attacker_position: Vector2, attacker: Node = null) -> bool:
	if world == null or not world.is_authoritative() or not can_be_hit():
		return false
	health = maxf(0.0, health - damage)
	var spirit := body() as SpiritEnemy
	var away := signf(spirit.global_position.x - attacker_position.x)
	CombatFx.hit_sound(spirit.get_parent(), hit_center())
	CombatFx.popup(spirit.get_parent(), hit_center() + Vector2(0.0, -10.0), str(roundi(damage)), Color(1.0, 1.0, 0.92))
	world.spirit_health_changed(enemy_id, health)
	if health <= 0.0:
		alive = false
		remove_from_group(GROUP)
		CombatFx.spark(spirit.get_parent(), hit_center(), true)
		world.spirit_defeated(enemy_id, is_boss, spirit.global_position, xp_reward, attacker)
		return true
	spirit.show_hit(away)
	return false
