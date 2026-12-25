class_name CatAttack
extends Node
## The cat's claw attack: when `controller.attack_requested` is set (LocalCatInput does
## it for the shared `primary_attack` action; a bot does it directly), swipe, and
## anything attackable in front of the cat takes a hit shortly after (when the paw lands).
##
## `land_hit()` is the single place where a hit on a target is applied and rewarded
## (experience, lifesteal); abilities and projectiles use it too.
## Keyboard (K), mouse click and the touch ATK button all press `primary_attack`,
## so there is no device-specific code here except one mobile fix (see _ready).

signal attack_started
signal hit_landed(target: Hittable, killed: bool)
## The damage of every hit that landed (after crit and card scaling), for run statistics.
signal damage_dealt(amount: float)

const ACTION := &"primary_attack"

@export var controller: CatController
## The node that mirrors with the cat's facing (scale.x is its sign).
@export var visual: Node2D
@export var animator: CatAnimator
## Optional: gets experience for kills and lifesteal healing.
@export var vitals: CatVitals
## Optional: the race scales damage and cooldown.
@export var race_state: CatRaceState
@export var equipment: CatEquipment
## Base damage of one swipe (on the cat's damage scale, see Hittable).
@export var damage: float = DamageRules.BASIC_ATTACK_DAMAGE
@export var reach: float = 28.0
## Covers the body and reaches a little below the feet and above the head, so low animals can be hit.
@export var height: float = 36.0
@export var cooldown: float = DamageRules.BASIC_ATTACK_COOLDOWN
## Seconds from the button press to the paw landing.
@export var strike_delay: float = 0.13

## Optional: the cards of a wave-mode run (damage, crit, lifesteal, attack speed).
var build: RunBuild
## Colour of the claw swipe (an elemental third attack tints it).
var swipe_tint: Color = Color.WHITE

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
	var requested := controller.attack_requested
	controller.attack_requested = false
	if requested and _cooldown_left <= 0.0:
		start_attack()


func start_attack() -> void:
	_cooldown_left = cooldown * (race_state.cooldown_multiplier() if race_state != null else 1.0)
	if build != null:
		_cooldown_left *= build.attack_cooldown_multiplier()
	attack_started.emit()
	show_swipe()
	get_tree().create_timer(strike_delay).timeout.connect(_strike)


## The claw swipe effect alone (also shown for other players' cats, which deal no damage here).
func show_swipe() -> void:
	var slash := CombatFx.slash(visual, Vector2(19.0, -8.0))
	slash.scale = Vector2(1.15, 1.6)
	slash.modulate = swipe_tint


func _strike() -> void:
	if not is_inside_tree() or (vitals != null and vitals.is_dead()):
		return
	var facing := signf(visual.scale.x)
	if facing == 0.0:
		facing = 1.0
	var origin := controller.global_position
	var zone := Rect2(origin + Vector2(-5.0 if facing > 0.0 else -reach + 5.0, -height + 8.0), Vector2(reach, height))
	var base_damage := damage + (equipment.attack_bonus() if equipment != null else 0.0)
	var final_damage := race_state.outgoing_damage(base_damage) if race_state != null else base_damage
	var crit := equipment != null and randf() < equipment.crit_chance()
	if crit:
		final_damage *= CatEquipment.CRIT_MULTIPLIER
	var hits := 0
	for target in Hittable.in_rect(get_tree(), zone, controller):
		land_hit(target, final_damage)
		if crit:
			CombatFx.popup(controller.get_parent(), target.hit_center() + Vector2(0.0, -18.0), "CRIT", Color(1.0, 0.85, 0.3))
		hits += 1
	if hits > 0 and animator != null:
		animator.freeze(0.06)


## Applies one hit of `final_damage` (already scaled by the attacker's stats) to `target`
## and handles the rewards. Returns true when the target was killed.
func land_hit(target: Hittable, final_damage: float) -> bool:
	if build != null:
		var crit := randf() < build.crit_chance()
		final_damage = build.damage_after(final_damage, crit)
		if crit:
			CombatFx.popup(controller.get_parent(), target.hit_center() + Vector2(0.0, -20.0), "CRIT", Color(1.0, 0.85, 0.3))
	var reward := target.xp_reward
	var killed := target.take_hit(final_damage, controller.global_position, controller)
	if vitals != null:
		if killed:
			vitals.add_xp(reward)
		var lifesteal := race_state.lifesteal() if race_state != null else 0.0
		if equipment != null:
			lifesteal += equipment.lifesteal_bonus()
		if build != null:
			lifesteal += build.lifesteal()
		if lifesteal > 0.0:
			vitals.heal(final_damage * lifesteal)
	damage_dealt.emit(final_damage)
	hit_landed.emit(target, killed)
	return killed
