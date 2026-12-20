class_name CatBotInput
extends Node
## A simple opponent for testing PvP alone: it drives a CatController through the same
## intents a player uses (movement, jump, attack, ability + aim), so every rule applies to
## it exactly as to a player. It walks toward its target, keeps off ledges, attacks and
## uses abilities at sensible ranges, and tries to recover when it falls below the stage.
## It is deliberately easy to beat.

const ATTACK_RANGE := 24.0
const SPRINT_DISTANCE := 90.0
const SAME_LEVEL := 22.0
const JUMP_IF_TARGET_ABOVE := 20.0
const RECOVERY_Y := 215.0
const WORLD_MASK := 1

@export var controller: CatController
## The cat to fight (set by the match). A null, freed or hidden target makes the bot idle.
var target: CatController
## Where to head when recovering (the stage centre).
var home_x: float = 240.0

var _action_timer: float = 0.5


func _init() -> void:
	# Run before the controller so the intents are applied in the same physics tick.
	process_physics_priority = -1


func _physics_process(delta: float) -> void:
	controller.sprint_requested = false
	controller.jump_requested = false
	if not _target_available():
		controller.move_direction = 0.0
		return
	if _needs_recovery():
		_recover()
		return
	var offset := target.global_position - controller.global_position
	var direction := signf(offset.x)
	if absf(offset.x) > ATTACK_RANGE * 0.7 and not _ledge_ahead(direction):
		controller.move_direction = direction
		controller.sprint_requested = absf(offset.x) > SPRINT_DISTANCE
	else:
		controller.move_direction = direction * 0.05 # just turn to face the target
	controller.jump_requested = (offset.y < -JUMP_IF_TARGET_ABOVE and absf(offset.x) < SPRINT_DISTANCE) or controller.is_on_wall()
	_action_timer -= delta
	if _action_timer <= 0.0:
		_action_timer = randf_range(0.3, 0.6)
		_act(offset)


func _target_available() -> bool:
	return target != null and is_instance_valid(target) and target.visible and target.process_mode != Node.PROCESS_MODE_DISABLED


func _needs_recovery() -> bool:
	return not controller.is_on_floor() and controller.global_position.y > RECOVERY_Y


func _recover() -> void:
	controller.move_direction = signf(home_x - controller.global_position.x)
	controller.aim = Vector2(0.0, -1.0)
	controller.ability_requested = true # the up special; its cooldown decides whether it fires


func _act(offset: Vector2) -> void:
	if absf(offset.y) > SAME_LEVEL:
		return
	var distance := absf(offset.x)
	if distance < ATTACK_RANGE:
		if randf() < 0.2:
			_use_ability(Vector2(0.0, 1.0)) # down special up close
		else:
			controller.attack_requested = true
	elif distance < 80.0 and randf() < 0.35:
		_use_ability(Vector2(signf(offset.x), 0.0)) # side special to close in
	elif distance < 170.0 and randf() < 0.4:
		_use_ability(Vector2.ZERO) # neutral special from a distance


func _use_ability(aim: Vector2) -> void:
	controller.aim = aim
	controller.ability_requested = true


## True when walking `direction` would step off the platform the bot stands on.
func _ledge_ahead(direction: float) -> bool:
	if not controller.is_on_floor() or is_zero_approx(direction):
		return false
	var from := controller.global_position + Vector2(direction * 10.0, -4.0)
	var query := PhysicsRayQueryParameters2D.create(from, from + Vector2(0.0, 28.0), WORLD_MASK)
	return controller.get_world_2d().direct_space_state.intersect_ray(query).is_empty()
