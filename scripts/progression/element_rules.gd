class_name ElementRules
extends RefCounted
## Balance numbers of the six elements (damage is on the cat's scale: a basic attack deals 10).
## Pure data. Every element has a special (10 s cooldown, poison 1 s) and an effect on every
## third basic attack. A status is a Dictionary read by EnemyHealth.apply_status().

const THIRD_ATTACK_EVERY := 3
## Seconds in which the strike of an empowered swing still carries the element.
const EMPOWER_WINDOW := 0.35

const COOLDOWN := {&"fire": 10.0, &"water": 10.0, &"ground": 10.0, &"air": 10.0, &"lightning": 10.0, &"poison": 1.0}
## Damage per hit of the special (air: per tornado tick).
const SPECIAL_DAMAGE := {&"fire": 30.0, &"water": 22.0, &"ground": 22.0, &"air": 3.0, &"lightning": 28.0, &"poison": 6.0}

const FIRE_BLAST_RADIUS := 40.0
const FIRE_BLAST_FRACTION := 0.65
const GROUND_SPIKES := 8
const GROUND_SPACING := 16.0
const LIGHTNING_TARGETS := 4
const LIGHTNING_RANGE := 110.0
const AIR_PUSH := 150.0

## Third-attack effects.
const ZAP_FRACTION := 0.4
const ZAP_TARGETS := 2
const ZAP_RADIUS := 64.0
const AIR_HIT_PUSH := 90.0


static func special_status(element: StringName) -> Dictionary:
	match element:
		&"fire":
			return {"burn_dps": 4.0, "burn_s": 4.0}
		&"water":
			return {"slow": 0.5, "slow_s": 3.0}
		&"ground":
			return {"slow": 0.3, "slow_s": 2.0}
		&"poison":
			return {"poison_dps": 2.0, "poison_s": 5.0}
	return {}


static func third_attack_status(element: StringName) -> Dictionary:
	match element:
		&"fire":
			return {"burn_dps": 2.0, "burn_s": 3.0}
		&"water", &"ground":
			return {"slow": 0.35, "slow_s": 2.0}
		&"poison":
			return {"poison_dps": 1.5, "poison_s": 4.0}
	return {}
