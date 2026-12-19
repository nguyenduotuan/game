class_name CatAttack
extends Node
## The cat's claw attack: press the attack action, swipe, and anything attackable
## in front of the cat takes a hit shortly after (when the paw lands).
##
## Keyboard (K), mouse click and the touch ATK button all press the shared
## `primary_attack` action, so there is no device-specific code here except one
## mobile fix (see _ready).

signal attack_started
signal hit_landed(target: AnimalHealth, killed: bool)

const ACTION := &"primary_attack"

@export var controller: CatController
## The node that mirrors with the cat's facing (scale.x is its sign).
@export var visual: Node2D
@export var animator: CatAnimator
## Optional: gets experience for kills.
@export var vitals: CatVitals
@export var damage: int = 1
@export var reach: float = 24.0
@export var height: float = 20.0
@export var cooldown: float = 0.42
## Seconds from the button press to the paw landing.
@export var strike_delay: float = 0.13

var _cooldown_left: float = 0.0


func _ready() -> void:
	# On phones every touch also fires an emulated left click (menus need that), which
	# would make the joystick attack. The ATK button is the attack control there.
	if OS.has_feature("mobile"):
		remove_mouse_bindings(ACTION)


static func remove_mouse_bindings(action: StringName) -> void:
	for event in InputMap.action_get_events(action):
		if event is InputEventMouseButton:
			InputMap.action_erase_event(action, event)


func _physics_process(delta: float) -> void:
	_cooldown_left = maxf(0.0, _cooldown_left - delta)
	if Input.is_action_just_pressed(ACTION) and _can_attack():
		start_attack()


func start_attack() -> void:
	_cooldown_left = cooldown
	attack_started.emit()
	CombatFx.slash(visual, Vector2(17.0, -9.0))
	get_tree().create_timer(strike_delay).timeout.connect(_strike)


func _can_attack() -> bool:
	if _cooldown_left > 0.0:
		return false
	# Menus (the inventory) switch the cat's input off.
	var input := controller.get_node_or_null(^"LocalInput")
	return input == null or not ("input_enabled" in input) or input.input_enabled


func _strike() -> void:
	if not is_inside_tree():
		return
	var facing := signf(visual.scale.x)
	if facing == 0.0:
		facing = 1.0
	var origin := controller.global_position
	var zone := Rect2(origin + Vector2(-5.0 if facing > 0.0 else -reach + 5.0, -height - 2.0), Vector2(reach, height))
	var hits := 0
	var kills := 0
	for node: Node in get_tree().get_nodes_in_group(AnimalHealth.GROUP):
		var target := node as AnimalHealth
		if not target.can_be_hit() or not zone.grow(target.hit_radius).has_point(target.hit_center()):
			continue
		var reward := target.xp_reward
		var center := target.hit_center()
		var killed := target.take_hit(damage, origin)
		hits += 1
		if killed:
			kills += 1
			if vitals != null:
				vitals.add_xp(reward)
			CombatFx.popup(controller.get_parent(), center + Vector2(0.0, -23.0), "+%d XP" % reward, Color(1.0, 0.82, 0.38))
		hit_landed.emit(target, killed)
	if hits > 0 and animator != null:
		animator.freeze(0.12 if kills > 0 else 0.06)
