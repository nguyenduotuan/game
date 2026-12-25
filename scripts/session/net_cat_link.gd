class_name NetCatLink
extends Node
## Replicates one cat's pose between peers (a child of the cat).
##
## On the cat this peer plays, it sends position, facing and animation about 30 times a
## second, and announces swipes and abilities. On every other peer's copy of that cat it
## applies what arrives: the copy is not simulated, it just follows (smoothed) and shows the
## same pose and effects. It decides nothing about gameplay: damage and health belong to the
## host (NetCombat).

const SEND_EVERY_TICKS := 2
const FOLLOW_SPEED := 20.0
const MAX_ANIMATION_SPEED := 3.0

var session: NetSession
var is_local: bool = false
var controller: CatController
var visual: Node2D
var animator: CatAnimator
var attack: CatAttack
var abilities: CatAbilities

var _target: Vector2 = Vector2.ZERO
var _has_target: bool = false
var _tick: int = 0


func setup(new_session: NetSession, local: bool, cat: CatController) -> void:
	session = new_session
	is_local = local
	controller = cat
	visual = cat.get_node("Visual") as Node2D
	animator = cat.get_node("Visual/Animator") as CatAnimator
	attack = cat.get_node("Attack") as CatAttack
	abilities = cat.get_node("Abilities") as CatAbilities
	if is_local:
		attack.attack_started.connect(func() -> void: session.send_event(&"attack"))
		abilities.ability_used.connect(func(slot: int, _ability: CatAbility) -> void:
			session.send_event(&"ability", {"slot": slot}))
	else:
		controller.set_physics_process(false)
		animator.driven = true


## Forget the last received position, so the next one is taken as is (after a respawn).
func reset() -> void:
	_has_target = false


func _physics_process(delta: float) -> void:
	if is_local:
		_tick += 1
		if _tick % SEND_EVERY_TICKS == 0:
			session.send_state({
				"p": controller.global_position,
				"f": visual.scale.x,
				"a": animator.animation,
				"s": animator.speed_scale,
			})
	elif _has_target:
		controller.global_position = controller.global_position.lerp(_target, clampf(delta * FOLLOW_SPEED, 0.0, 1.0))


## Applies a pose received from the cat's owner. Anything malformed is ignored.
func apply_state(state: Dictionary) -> void:
	if is_local or not state.get("p") is Vector2:
		return
	_target = state["p"]
	if not _has_target:
		controller.global_position = _target
		_has_target = true
	var facing: Variant = state.get("f")
	if facing is float and not is_zero_approx(facing):
		visual.scale.x = signf(facing)
	var animation: Variant = state.get("a")
	var speed: Variant = state.get("s")
	if animation is StringName or animation is String:
		animator.play_driven(StringName(animation), clampf(float(speed) if speed is float else 1.0, 0.0, MAX_ANIMATION_SPEED))


## Shows a swipe or ability the owner announced.
func present_event(kind: StringName, data: Dictionary) -> void:
	if is_local:
		return
	if kind == &"attack":
		attack.show_swipe()
	elif kind == &"ability" and data.get("slot") is int:
		abilities.present_remote(clampi(data["slot"], 0, CatAbilities.SLOT_COUNT - 1) as CatAbility.Slot)
