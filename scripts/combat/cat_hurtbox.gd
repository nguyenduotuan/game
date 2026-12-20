class_name CatHurtbox
extends Hittable
## Makes a cat hittable by other cats (a child `Hurtbox` node of the cat).
##
## The defender's half of the damage rule: it turns the incoming damage into the final
## amount with DamageRules (defense stat, passive, guard), applies it to CatVitals, and
## shows the hit (flash, spark, number, knockback). It never decides what a death
## means; the game mode listens to CatVitals.died.

signal hit_taken(damage: float, attacker: Node)
signal hit_applying(health_loss: float, attacker: Node)
## Emitted after a hit was applied: the host broadcasts it so other peers can show it.
signal hit_resolved(final_damage: float, impulse: Vector2, killed: bool)
## Emitted instead of applying the hit while `forward_hits` is set.
signal hit_forwarded(damage: float, attacker_position: Vector2, attacker: Node)

const FLASH_SHADER: Shader = preload("res://assets/shaders/hit_flash.gdshader")
const FLASH_SECONDS := 0.16
const BASE_KNOCKBACK := 70.0
const KNOCKBACK_PER_DAMAGE := 5.0
const KNOCKBACK_LIFT := 70.0
const GUARD_TINT := Color(0.7, 0.9, 1.3)
const BLINK_HZ := 10.0

@export var controller: CatController
@export var vitals: CatVitals
@export var race_state: CatRaceState
@export var equipment: CatEquipment
## The sprite that flashes (the cat's animator).
@export var sprite: CanvasItem
## True for a remote player's cat on a client: the hit is not decided here but sent to the
## host (NetCombat), which owns damage and health in multiplayer.
var forward_hits: bool = false
## Extra damage factor from run cards (1 = none).
var incoming_multiplier: float = 1.0

var _invulnerable_left: float = 0.0
var _guard_left: float = 0.0
var _guard_reduction: float = 0.0
var _material: ShaderMaterial


func _ready() -> void:
	hit_offset = Vector2(0.0, -6.0)
	add_to_group(GROUP)
	_material = ShaderMaterial.new()
	_material.shader = FLASH_SHADER


func can_be_hit() -> bool:
	return alive and not vitals.is_dead() and _invulnerable_left <= 0.0


## Blocks every hit for `seconds` (spawn protection); the sprite blinks meanwhile.
func make_invulnerable(seconds: float) -> void:
	_invulnerable_left = seconds


## Cuts incoming damage by `reduction` (0..1) for `seconds`.
func guard(seconds: float, reduction: float) -> void:
	_guard_left = seconds
	_guard_reduction = reduction
	sprite.self_modulate = GUARD_TINT


func is_guarding() -> bool:
	return _guard_left > 0.0


func is_invulnerable() -> bool:
	return _invulnerable_left > 0.0


func take_hit(damage: float, attacker_position: Vector2, attacker: Node = null) -> bool:
	if not can_be_hit():
		return false
	if forward_hits:
		hit_forwarded.emit(damage, attacker_position, attacker)
		return false
	var health_ratio := vitals.health / vitals.max_health
	var reduction := _guard_reduction if is_guarding() else 0.0
	var final_damage := DamageRules.incoming(damage, race_state.race if race_state != null else null, health_ratio, reduction)
	if equipment != null:
		final_damage = maxf(DamageRules.MIN_DAMAGE, final_damage * (1.0 - equipment.defense_reduction()))
	final_damage = maxf(DamageRules.MIN_DAMAGE, final_damage * incoming_multiplier)
	var center := hit_center()
	var away := signf(center.x - attacker_position.x)
	if away == 0.0:
		away = 1.0
	# Record the hit before take_damage emits died, so a lethal hit is in the result.
	hit_applying.emit(minf(final_damage, vitals.health), attacker)
	var killed := vitals.take_damage(final_damage)
	var impulse := Vector2.ZERO
	if not killed:
		# The lower the health, the further a hit throws the cat (it can fly off the stage).
		var throw := (BASE_KNOCKBACK + final_damage * KNOCKBACK_PER_DAMAGE) * (2.0 - health_ratio) * (1.0 - reduction)
		impulse = Vector2(away * throw, -KNOCKBACK_LIFT * (1.0 - reduction))
	present_hit(final_damage, killed, impulse)
	hit_taken.emit(final_damage, attacker)
	hit_resolved.emit(final_damage, impulse, killed)
	return killed


## Shows a hit that has been decided (sound, spark, number, flash, knockback). Also used by
## clients to show a hit the host resolved.
func present_hit(final_damage: float, killed: bool, impulse: Vector2) -> void:
	var center := hit_center()
	var effects_parent := body().get_parent()
	CombatFx.hit_sound(effects_parent, center)
	CombatFx.spark(effects_parent, center, killed)
	CombatFx.popup(effects_parent, center + Vector2(0.0, -12.0), str(roundi(final_damage)), Color(1.0, 0.55, 0.45))
	_flash()
	if not killed:
		controller.knock_back(impulse)


func _physics_process(delta: float) -> void:
	if _guard_left > 0.0:
		_guard_left -= delta
		if _guard_left <= 0.0:
			sprite.self_modulate = Color.WHITE
	if _invulnerable_left > 0.0:
		_invulnerable_left = maxf(0.0, _invulnerable_left - delta)
		sprite.visible = _invulnerable_left <= 0.0 or int(_invulnerable_left * BLINK_HZ * 2.0) % 2 == 0


func _flash() -> void:
	sprite.material = _material
	_material.set_shader_parameter(&"flash", 1.0)
	var tween := create_tween()
	tween.tween_property(_material, "shader_parameter/flash", 0.0, FLASH_SECONDS)
	tween.tween_callback(func() -> void: sprite.material = null)
