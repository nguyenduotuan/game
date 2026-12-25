class_name CatPassive
extends Resource
## A race's always-on ability, as a set of optional numbers (0 = unused).
##
## The rules that read them live in DamageRules (damage), CatVitals (regeneration)
## and CatAbilities (projectile speed); this resource only holds the numbers.

@export var display_name: String = ""
@export_multiline var description: String = ""
## Health restored per second once `regen_delay` seconds passed without taking damage.
@export var regen_per_second: float = 0.0
@export var regen_delay: float = 4.0
## Fraction of the damage dealt that heals the attacker (0..1).
@export_range(0.0, 1.0) var lifesteal: float = 0.0
## While health is at or below this fraction, incoming damage is reduced by `low_health_reduction`.
@export_range(0.0, 1.0) var low_health_threshold: float = 0.4
@export_range(0.0, 1.0) var low_health_reduction: float = 0.0
## Extra damage fraction while sprinting or dashing (0.25 = +25%).
@export var rush_damage_bonus: float = 0.0
## Extra speed fraction for projectile abilities (0.3 = +30%).
@export var projectile_speed_bonus: float = 0.0
