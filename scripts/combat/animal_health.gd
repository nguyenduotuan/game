class_name AnimalHealth
extends Node
## Health and hit feedback for an attackable animal (a child of the animal).
##
## Owns the damage rule (hit points) and the hit presentation: white flash,
## impact spark, debris and floating text. The animal itself decides how it
## reacts by listening to `damaged` and `died` (knock back, flee, tumble ...).

signal damaged(direction: Vector2, remaining: int)
signal died(direction: Vector2)

const GROUP := &"attackable"
const FLASH_SHADER: Shader = preload("res://assets/shaders/hit_flash.gdshader")
const FLASH_SECONDS := 0.16

@export var max_health: int = 1
## Experience the cat gets for killing it.
@export var xp_reward: int = 5
## Offset from the animal's origin to the middle of its body.
@export var hit_offset: Vector2 = Vector2.ZERO
## Extra reach around the body centre, so fast or small animals are still hittable.
@export var hit_radius: float = 7.0
## The sprite that flashes white.
@export var sprite: CanvasItem
@export var debris_color: Color = Color(0.8, 0.7, 0.6)
## Debris gravity; negative makes it rise (bubbles).
@export var debris_gravity: float = 220.0

var health: int
var alive: bool = true

var _body: Node2D
var _material: ShaderMaterial


func _ready() -> void:
	health = max_health
	_body = get_parent() as Node2D
	add_to_group(GROUP)
	_material = ShaderMaterial.new()
	_material.shader = FLASH_SHADER
	sprite.material = _material


func hit_center() -> Vector2:
	return _body.global_position + hit_offset


## The animal can say it is currently untouchable (hidden in a hole ...) with `is_hittable()`.
func can_be_hit() -> bool:
	return alive and (not _body.has_method(&"is_hittable") or _body.is_hittable())


## Returns true when this hit killed the animal.
func take_hit(damage: int, attacker_position: Vector2) -> bool:
	if not can_be_hit():
		return false
	health -= damage
	var center := hit_center()
	var away := Vector2(signf(center.x - attacker_position.x), 0.0)
	if away.x == 0.0:
		away.x = 1.0
	var killed := health <= 0
	CombatFx.hit_sound(_body.get_parent(), center)
	var effects_parent := _body.get_parent()
	if killed:
		# A kill is quiet: the animal just glows softly as it goes down.
		alive = false
		remove_from_group(GROUP)
		_glow()
		died.emit(away)
	else:
		_flash()
		_shake()
		CombatFx.spark(effects_parent, center, false)
		CombatFx.burst(effects_parent, center, debris_color, 7, away, debris_gravity)
		CombatFx.popup(effects_parent, center + Vector2(0.0, -10.0), str(damage), Color(1.0, 1.0, 0.92))
		damaged.emit(away, health)
	return killed


func _glow() -> void:
	var tween := create_tween()
	tween.tween_property(_material, "shader_parameter/flash", 0.4, 0.12)
	tween.tween_property(_material, "shader_parameter/flash", 0.0, 0.4)


## A quick left-right jolt so the hit reads even on a small sprite.
func _shake() -> void:
	if not (sprite is AnimatedSprite2D):
		return
	var animated := sprite as AnimatedSprite2D
	var tween := create_tween()
	for offset in [2.0, -2.0, 1.0, 0.0]:
		tween.tween_property(animated, "offset:x", offset, 0.03)


func _flash() -> void:
	_material.set_shader_parameter(&"flash", 1.0)
	create_tween().tween_property(_material, "shader_parameter/flash", 0.0, FLASH_SECONDS)
