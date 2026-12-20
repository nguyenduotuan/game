class_name CatAbilities
extends Node
## Runs a cat's four Smash-style abilities (a child `Abilities` node of the cat).
##
## One button (`controller.ability_requested`) plus the aim direction picks the slot:
## neutral, side, up or down. The race (CatRaceState) supplies the ability for each slot;
## this node owns the cooldowns and the effect of each ability kind. Hits go through
## CatAttack.land_hit() so rewards work the same everywhere; the UI only reads
## `cooldown_left()` / `cooldown_ratio()` and the `ability_used` signal.

signal ability_used(slot: int, ability: CatAbility)

const SLOT_COUNT := 4
const LUNGE_REACH := 20.0
const LUNGE_HEIGHT := 22.0
const AIM_THRESHOLD := 0.5

@export var controller: CatController
@export var visual: Node2D
@export var race_state: CatRaceState
@export var attack: CatAttack
@export var hurtbox: CatHurtbox
@export var vitals: CatVitals

var _cooldown_left: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _cooldown_total: Array[float] = [0.0, 0.0, 0.0, 0.0]
var _lunge_time_left: float = 0.0
var _lunge_damage: float = 0.0
var _lunge_hits: Array[Hittable] = []


## Direction to slot: up and down win over sideways, no direction is the neutral special.
static func slot_for_aim(aim: Vector2) -> CatAbility.Slot:
	if aim.y < -AIM_THRESHOLD:
		return CatAbility.Slot.UP
	if aim.y > AIM_THRESHOLD:
		return CatAbility.Slot.DOWN
	if absf(aim.x) > AIM_THRESHOLD:
		return CatAbility.Slot.SIDE
	return CatAbility.Slot.NEUTRAL


func cooldown_left(slot: CatAbility.Slot) -> float:
	return _cooldown_left[slot]


## 0 when ready, 1 right after use.
func cooldown_ratio(slot: CatAbility.Slot) -> float:
	if _cooldown_total[slot] <= 0.0:
		return 0.0
	return clampf(_cooldown_left[slot] / _cooldown_total[slot], 0.0, 1.0)


func reset_cooldowns() -> void:
	for slot in SLOT_COUNT:
		_cooldown_left[slot] = 0.0
		_cooldown_total[slot] = 0.0
	_lunge_time_left = 0.0


func _physics_process(delta: float) -> void:
	for slot in SLOT_COUNT:
		_cooldown_left[slot] = maxf(0.0, _cooldown_left[slot] - delta)
	if _lunge_time_left > 0.0:
		_lunge_time_left -= delta
		_hit_along_lunge()
	var requested := controller.ability_requested
	controller.ability_requested = false
	if requested and (vitals == null or not vitals.is_dead()):
		use_slot(slot_for_aim(controller.aim))


## Uses the ability in `slot` if the race has one and it is off cooldown.
func use_slot(slot: CatAbility.Slot) -> bool:
	var ability := race_state.race.ability_for(slot) if race_state.race != null else null
	if ability == null or _cooldown_left[slot] > 0.0:
		return false
	_cooldown_total[slot] = ability.cooldown * race_state.cooldown_multiplier()
	_cooldown_left[slot] = _cooldown_total[slot]
	match ability.kind:
		CatAbility.Kind.PROJECTILE:
			_cast_projectile(ability)
		CatAbility.Kind.LUNGE:
			_cast_lunge(ability)
		CatAbility.Kind.RECOVERY:
			_cast_recovery(ability)
		CatAbility.Kind.SLAM:
			_cast_slam(ability)
		CatAbility.Kind.GUARD:
			hurtbox.guard(ability.duration, ability.guard_reduction)
			CombatFx.burst(_effects_parent(), _center(), ability.color, 8, Vector2.UP, -40.0)
	ability_used.emit(slot, ability)
	return true


## Shows the ability another player used (multiplayer): effects only. Damage comes from the
## player who cast it; a guard is applied so the host computes damage with it.
func present_remote(slot: CatAbility.Slot) -> void:
	var ability := race_state.race.ability_for(slot) if race_state.race != null else null
	if ability == null:
		return
	match ability.kind:
		CatAbility.Kind.PROJECTILE:
			var projectile := AbilityProjectile.new()
			var shot_speed := ability.speed * (1.0 + race_state.projectile_speed_bonus())
			projectile.setup(null, controller, Vector2(_facing() * shot_speed, 0.0), ability.duration, 0.0, ability.color)
			_effects_parent().add_child(projectile)
			projectile.global_position = _center() + Vector2(_facing() * 10.0, -2.0)
		CatAbility.Kind.GUARD:
			hurtbox.guard(ability.duration, ability.guard_reduction)
			CombatFx.burst(_effects_parent(), _center(), ability.color, 8, Vector2.UP, -40.0)
		CatAbility.Kind.SLAM:
			CombatFx.spark(_effects_parent(), _center(), true)
			CombatFx.burst(_effects_parent(), controller.global_position, ability.color, 14, Vector2.RIGHT, 80.0)
			CombatFx.burst(_effects_parent(), controller.global_position, ability.color, 14, Vector2.LEFT, 80.0)
		CatAbility.Kind.RECOVERY:
			CombatFx.burst(_effects_parent(), controller.global_position, ability.color, 8, Vector2.DOWN, 120.0)


func _facing() -> float:
	var facing := signf(visual.scale.x)
	return facing if facing != 0.0 else 1.0


func _center() -> Vector2:
	return controller.global_position + Vector2(0.0, -6.0)


func _effects_parent() -> Node:
	return controller.get_parent()


func _cast_projectile(ability: CatAbility) -> void:
	var facing := _facing()
	var shot_speed := ability.speed * (1.0 + race_state.projectile_speed_bonus())
	var projectile := AbilityProjectile.new()
	projectile.setup(attack, controller, Vector2(facing * shot_speed, 0.0), ability.duration,
			race_state.outgoing_damage(ability.damage), ability.color)
	_effects_parent().add_child(projectile)
	projectile.global_position = _center() + Vector2(facing * 10.0, -2.0)


func _cast_lunge(ability: CatAbility) -> void:
	var direction := signf(controller.aim.x) if not is_zero_approx(controller.aim.x) else _facing()
	controller.start_burst(direction, ability.speed, ability.duration)
	_lunge_time_left = ability.duration + 0.04
	_lunge_damage = race_state.outgoing_damage(ability.damage)
	_lunge_hits.clear()


func _hit_along_lunge() -> void:
	var origin := controller.global_position
	var left := origin.x - (LUNGE_REACH if _facing() < 0.0 else 4.0)
	var zone := Rect2(Vector2(left, origin.y - LUNGE_HEIGHT), Vector2(LUNGE_REACH + 4.0, LUNGE_HEIGHT + 4.0))
	for target in Hittable.in_rect(get_tree(), zone, controller):
		if not _lunge_hits.has(target):
			_lunge_hits.append(target)
			attack.land_hit(target, _lunge_damage)


func _cast_recovery(ability: CatAbility) -> void:
	controller.launch_up(ability.speed)
	CombatFx.burst(_effects_parent(), controller.global_position, ability.color, 8, Vector2.DOWN, 120.0)
	if ability.damage > 0.0 and ability.radius > 0.0:
		var damage := race_state.outgoing_damage(ability.damage)
		for target in Hittable.in_circle(get_tree(), _center() + Vector2(0.0, -8.0), ability.radius, controller):
			attack.land_hit(target, damage)


func _cast_slam(ability: CatAbility) -> void:
	CombatFx.spark(_effects_parent(), _center(), true)
	CombatFx.burst(_effects_parent(), controller.global_position, ability.color, 14, Vector2.RIGHT, 80.0)
	CombatFx.burst(_effects_parent(), controller.global_position, ability.color, 14, Vector2.LEFT, 80.0)
	var damage := race_state.outgoing_damage(ability.damage)
	for target in Hittable.in_circle(get_tree(), _center(), ability.radius, controller):
		attack.land_hit(target, damage)
