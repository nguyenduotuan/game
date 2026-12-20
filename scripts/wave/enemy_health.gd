class_name EnemyHealth
extends Hittable
## Health, hit feedback and the element statuses (burn, poison, slow) of one wave enemy
## (a child of the WaveEnemy). Damage over time ticks here; what a death means belongs to
## the mode, which listens to `died` (any death) and `died_from_status` (killed by burn/poison,
## where no hit reported the kill).

signal damaged(direction: Vector2)
signal pushed(impulse: Vector2)
signal died(health: EnemyHealth)
signal died_from_status(health: EnemyHealth)
signal health_changed(current: float)

const TICK_SECONDS := 0.5
const STATUS_FADE := 0.5
const MAX_SLOW := 0.8
const FLASH_SECONDS := 0.12
const BURN_COLOR := Color(1.0, 0.6, 0.25)
const POISON_COLOR := Color(0.55, 0.9, 0.3)

var max_health: float = 30.0
var health: float = 30.0
var mode: WaveMode
var last_attacker_id: int = MatchStats.NO_ATTACKER
var killed_by_status: bool = false

var _burn_dps: float = 0.0
var _burn_left: float = 0.0
var _poison_dps: float = 0.0
var _poison_left: float = 0.0
var _slow: float = 0.0
var _slow_left: float = 0.0
var _tick_left: float = TICK_SECONDS


func _ready() -> void:
	health = max_health
	add_to_group(GROUP)
	var enemy := get_parent() as WaveEnemy
	if mode == null and enemy != null:
		mode = enemy.mode


## Multiplier for the enemy's walking speed (1 when not slowed).
func speed_factor() -> float:
	return 1.0 - _slow if _slow_left > 0.0 else 1.0


func is_burning() -> bool:
	return _burn_left > 0.0


func is_poisoned() -> bool:
	return _poison_left > 0.0


func is_slowed() -> bool:
	return _slow_left > 0.0


## 1 while a status is running, fading to 0 over its last STATUS_FADE seconds (for its visual).
func burn_fade() -> float:
	return clampf(_burn_left / STATUS_FADE, 0.0, 1.0)


func poison_fade() -> float:
	return clampf(_poison_left / STATUS_FADE, 0.0, 1.0)


func slow_fade() -> float:
	return clampf(_slow_left / STATUS_FADE, 0.0, 1.0)


## Status ids for the overhead EntityBar.
func statuses() -> Array[StringName]:
	var active: Array[StringName] = []
	if is_burning():
		active.append(&"burn")
	if is_poisoned():
		active.append(&"poison")
	if is_slowed():
		active.append(&"slow")
	return active


## Applies a status Dictionary (see ElementRules); durations are scaled by `duration_scale`
## and damage or slow by `strength_scale`. Statuses refresh rather than stack, keeping the stronger value.
func apply_status(status: Dictionary, duration_scale: float = 1.0, strength_scale: float = 1.0) -> void:
	if not alive or (mode != null and not mode.is_authoritative()):
		return
	if status.has("burn_dps"):
		_burn_dps = maxf(_burn_dps if _burn_left > 0.0 else 0.0, float(status["burn_dps"]) * strength_scale)
		_burn_left = maxf(_burn_left, float(status["burn_s"]) * duration_scale)
	if status.has("poison_dps"):
		_poison_dps = maxf(_poison_dps if _poison_left > 0.0 else 0.0, float(status["poison_dps"]) * strength_scale)
		_poison_left = maxf(_poison_left, float(status["poison_s"]) * duration_scale)
	if status.has("slow"):
		_slow = maxf(_slow if _slow_left > 0.0 else 0.0, minf(MAX_SLOW, float(status["slow"]) * strength_scale))
		_slow_left = maxf(_slow_left, float(status["slow_s"]) * duration_scale)


func push(impulse: Vector2) -> void:
	if alive:
		pushed.emit(impulse)


## Returns true when this hit killed the enemy.
func take_hit(damage: float, attacker_position: Vector2, attacker: Node = null) -> bool:
	if not can_be_hit() or (mode != null and not mode.is_authoritative()):
		return false
	killed_by_status = false
	if mode != null:
		last_attacker_id = mode.player_id_for_cat(attacker)
	health -= damage
	var center := hit_center()
	var away := Vector2(signf(center.x - attacker_position.x), 0.0)
	if away.x == 0.0:
		away.x = 1.0
	var effects := body().get_parent()
	CombatFx.hit_sound(effects, center)
	health_changed.emit(maxf(health, 0.0))
	if health <= 0.0:
		_die()
		return true
	_flash()
	CombatFx.spark(effects, center, false)
	CombatFx.popup(effects, center + Vector2(0.0, -10.0), str(roundi(damage)), Color(1.0, 1.0, 0.92))
	damaged.emit(away)
	return false


func _physics_process(delta: float) -> void:
	if not alive or (mode != null and not mode.is_authoritative()):
		return
	_burn_left = maxf(0.0, _burn_left - delta)
	_poison_left = maxf(0.0, _poison_left - delta)
	_slow_left = maxf(0.0, _slow_left - delta)
	_tick_left -= delta
	if _tick_left > 0.0:
		return
	_tick_left += TICK_SECONDS
	if _burn_left > 0.0:
		_damage_over_time(_burn_dps * TICK_SECONDS, BURN_COLOR)
	if alive and _poison_left > 0.0:
		_damage_over_time(_poison_dps * TICK_SECONDS, POISON_COLOR)


func _damage_over_time(amount: float, color: Color) -> void:
	health -= amount
	health_changed.emit(maxf(health, 0.0))
	CombatFx.popup(body().get_parent(), hit_center() + Vector2(0.0, -10.0), str(roundi(amount)), color)
	if health <= 0.0:
		killed_by_status = true
		_die()
		died_from_status.emit(self)


func _die() -> void:
	alive = false
	remove_from_group(GROUP)
	died.emit(self)


func mirror_health(value: float) -> void:
	health = clampf(value, 0.0, max_health)
	if health <= 0.0:
		alive = false
		remove_from_group(GROUP)


func _flash() -> void:
	var sprite := body() as CanvasItem
	sprite.modulate = Color(2.0, 2.0, 2.0)
	create_tween().tween_property(sprite, "modulate", Color.WHITE, FLASH_SECONDS)
