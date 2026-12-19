class_name CatRaceState
extends Node
## Runtime state of which race this cat is (a child `Race` node of the cat).
##
## `CatRace` is shared, static data; this node applies it to the cat (movement speed,
## fur, regeneration) and answers "what do the stats mean right now?" for the combat
## components. Without an applied race the cat plays like a neutral Tabby.

signal race_changed(race: CatRace)

@export var controller: CatController
@export var animator: CatAnimator
@export var vitals: CatVitals

var race: CatRace


func _ready() -> void:
	if race == null:
		apply(RaceCatalog.default_race())


func apply(new_race: CatRace) -> void:
	race = new_race
	controller.speed_multiplier = race.stats.speed_multiplier()
	if animator != null and race.sheet != null:
		animator.set_sheet(race.sheet)
	if vitals != null:
		var passive := race.passive
		vitals.regen_per_second = passive.regen_per_second if passive != null else 0.0
		vitals.regen_delay = passive.regen_delay if passive != null else 4.0
	race_changed.emit(race)


func cooldown_multiplier() -> float:
	return race.stats.cooldown_multiplier() if race != null else 1.0


## True while the cat sprints (clearly faster than a walk) or dashes.
func is_rushing() -> bool:
	if controller.is_dashing():
		return true
	return controller.sprint_requested and absf(controller.velocity.x) > controller.walk_speed * controller.speed_multiplier * 1.1


## Base damage after this race's strength and passive.
func outgoing_damage(base: float) -> float:
	return DamageRules.outgoing(base, race, is_rushing())


func lifesteal() -> float:
	return race.passive.lifesteal if race != null and race.passive != null else 0.0


func projectile_speed_bonus() -> float:
	return race.passive.projectile_speed_bonus if race != null and race.passive != null else 0.0
