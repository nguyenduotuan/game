class_name CatEquipment
extends Node
## Applies a PlayerInventory's equipped bonuses to the cat (a child `Equipment` node).
##
## Static gear data lives in ItemCatalog and the saved loadout in PlayerInventory; this node
## only turns the totals into the numbers the combat and vitals components ask for. A cat
## with no inventory bound (PvP, bots) is left completely untouched.

const DEFENSE_REDUCTION_PER_POINT := 0.05
const MAX_DEFENSE_REDUCTION := 0.6
const CRIT_MULTIPLIER := 1.75
const MAX_CRIT_CHANCE := 0.6

@export var controller: CatController
@export var vitals: CatVitals
@export var race_state: CatRaceState

var inventory: PlayerInventory

var _stats: Dictionary = {}
var _base_max_health: float = 100.0


func _ready() -> void:
	if vitals != null:
		_base_max_health = vitals.max_health
	if race_state != null:
		race_state.race_changed.connect(_on_race_changed)


## Starts (or restarts, after an equipment change) applying `new_inventory`'s gear.
func bind(new_inventory: PlayerInventory) -> void:
	inventory = new_inventory
	_refresh()


func _on_race_changed(_race: CatRace) -> void:
	_refresh()


func _refresh() -> void:
	if inventory == null:
		return
	_stats = inventory.equipped_stats()
	if vitals != null:
		var old_max := vitals.max_health
		vitals.max_health = _base_max_health + float(_stats.get("health", 0.0))
		# New health from gear is available immediately; losing gear never leaves health above the cap.
		vitals.health = clampf(vitals.health + maxf(0.0, vitals.max_health - old_max), 0.0, vitals.max_health)
		vitals.health_changed.emit(vitals.health, vitals.max_health)
	if controller != null:
		var base_speed := race_state.race.stats.speed_multiplier() if race_state != null and race_state.race != null else 1.0
		controller.speed_multiplier = base_speed + float(_stats.get("speed", 0.0))


func attack_bonus() -> float:
	return float(_stats.get("attack", 0.0))


## Fraction of incoming damage removed by armour.
func defense_reduction() -> float:
	return clampf(float(_stats.get("defense", 0.0)) * DEFENSE_REDUCTION_PER_POINT, 0.0, MAX_DEFENSE_REDUCTION)


func regen_bonus() -> float:
	return float(_stats.get("regen", 0.0))


func lifesteal_bonus() -> float:
	return float(_stats.get("lifesteal", 0.0))


func crit_chance() -> float:
	return clampf(float(_stats.get("crit", 0.0)), 0.0, MAX_CRIT_CHANCE)
