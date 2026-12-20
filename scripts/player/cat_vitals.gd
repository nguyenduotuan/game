class_name CatVitals
extends Node
## Runtime survival state for one cat: health, hunger and experience.
##
## It only holds numbers and rules and emits signals; it has no UI and does not
## touch movement. Hunger drains with activity (read from the CatController, or
## fed to tick() directly in tests). With no hunger left the cat slowly loses
## health. Hits arrive through take_damage() (the amount is already final: see
## DamageRules). Dying only emits `died`: what happens next belongs to the game mode.

signal health_changed(current: float, maximum: float)
signal hunger_changed(current: float, maximum: float)
signal xp_changed(xp: int, needed: int, level: int)
signal died

const XP_FIRST_LEVEL := 100
const XP_PER_LEVEL_STEP := 50
## Seconds for the jumping factor to build up or fade, so single hops do not flicker.
const JUMP_FACTOR_SECONDS := 0.4

@export var controller: CatController
@export var equipment: CatEquipment
@export var max_health: float = 100.0
@export var max_hunger: float = 100.0
## Minutes from full to empty hunger while standing still.
@export var minutes_to_starve_idle: float = 15.0
## Minutes from full to empty hunger while running and jumping all the time.
@export var minutes_to_starve_active: float = 3.0
## Health lost per second while hunger is empty (100 health lasts ~17 minutes).
@export var starvation_damage_per_second: float = 0.1
## Game modes without survival (PvP) turn hunger off.
@export var hunger_enabled: bool = true
## Passive regeneration, set from the race: health per second after `regen_delay` seconds unhurt.
var regen_per_second: float = 0.0
var regen_delay: float = 4.0

var health: float
var hunger: float
var xp: int = 0
var level: int = 1

var _jump_factor: float = 0.0
var _dead: bool = false
var _seconds_since_damage: float = 0.0


func _ready() -> void:
	health = max_health
	hunger = max_hunger


func is_starving() -> bool:
	return hunger <= 0.0


func is_dead() -> bool:
	return _dead


func xp_needed() -> int:
	return xp_needed_for(level)


static func xp_needed_for(at_level: int) -> int:
	return XP_FIRST_LEVEL + XP_PER_LEVEL_STEP * (at_level - 1)


## Hunger lost per second at `activity` (0 = standing still, 1 = running and jumping).
func hunger_drain_per_second(activity: float) -> float:
	var idle_rate := max_hunger / (minutes_to_starve_idle * 60.0)
	var active_rate := max_hunger / (minutes_to_starve_active * 60.0)
	return lerpf(idle_rate, active_rate, clampf(activity, 0.0, 1.0))


## Advances the rules by `delta` seconds. Deterministic, so it is easy to test.
func tick(delta: float, activity: float) -> void:
	if _dead:
		return
	_seconds_since_damage += delta
	var regen := regen_per_second + (equipment.regen_bonus() if equipment != null else 0.0)
	if regen > 0.0 and _seconds_since_damage >= regen_delay and health < max_health:
		heal(regen * delta)
	if not hunger_enabled:
		return
	var previous_hunger := hunger
	var drain := hunger_drain_per_second(activity)
	hunger = maxf(0.0, hunger - drain * delta)
	if hunger != previous_hunger:
		hunger_changed.emit(hunger, max_hunger)
	if is_starving():
		# Only the part of this tick after hunger ran out counts as starving.
		var starving_seconds := delta - previous_hunger / drain if previous_hunger > 0.0 else delta
		health = maxf(0.0, health - starvation_damage_per_second * starving_seconds)
		health_changed.emit(health, max_health)
		if health <= 0.0:
			_dead = true
			died.emit()


## Takes `amount` health. Returns true when this killed the cat (`died` is emitted once).
func take_damage(amount: float) -> bool:
	if _dead or amount <= 0.0:
		return false
	_seconds_since_damage = 0.0
	health = maxf(0.0, health - amount)
	health_changed.emit(health, max_health)
	if health <= 0.0:
		_dead = true
		died.emit()
		return true
	return false


func heal(amount: float) -> void:
	if _dead or amount <= 0.0:
		return
	health = minf(max_health, health + amount)
	health_changed.emit(health, max_health)


## Shows the health the host decided (multiplayer clients). Never emits `died`: the host owns that.
func mirror_health(value: float) -> void:
	health = clampf(value, 0.0, max_health)
	health_changed.emit(health, max_health)


## Brings a dead cat back with full health (a respawn). Experience and level are kept.
func revive() -> void:
	_dead = false
	_seconds_since_damage = 0.0
	health = max_health
	health_changed.emit(health, max_health)


func restore_hunger(amount: float) -> void:
	hunger = minf(max_hunger, hunger + amount)
	hunger_changed.emit(hunger, max_hunger)


func add_xp(amount: int) -> void:
	xp += amount
	while xp >= xp_needed():
		xp -= xp_needed()
		level += 1
	xp_changed.emit(xp, xp_needed(), level)


## Sets level and experience from saved progress (a profile). Clamped so a damaged save cannot break the bar.
func restore_progress(saved_level: int, saved_xp: int) -> void:
	level = maxi(1, saved_level)
	xp = clampi(saved_xp, 0, xp_needed() - 1)
	xp_changed.emit(xp, xp_needed(), level)


## Re-sends every value, e.g. for a HUD that connects after the cat exists.
func emit_all() -> void:
	health_changed.emit(health, max_health)
	hunger_changed.emit(hunger, max_hunger)
	xp_changed.emit(xp, xp_needed(), level)


func _physics_process(delta: float) -> void:
	var airborne_target := 0.0 if controller.is_on_floor() else 1.0
	_jump_factor = move_toward(_jump_factor, airborne_target, delta / JUMP_FACTOR_SECONDS)
	var speed_ratio := clampf(absf(controller.velocity.x) / controller.walk_speed, 0.0, 1.0)
	tick(delta, 0.5 * speed_ratio + 0.5 * _jump_factor)
