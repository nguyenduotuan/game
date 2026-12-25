class_name NetHitRules
extends RefCounted
## What the host accepts as a plausible hit request from a client (TD-016). Pure functions,
## no nodes. The host never takes damage numbers at face value: they are capped by what
## the attacker's race can deal, the target must be within reach, and hits cannot repeat
## faster than any attack could.

## Farthest a shot can fly plus a margin for latency (pixels).
const MAX_REACH := 420.0
## Two hits from one attacker on one victim closer together than this are dropped (ms).
const MIN_REPEAT_MSEC := 60
const TOLERANCE := 1.25


## The most damage one hit of `race` can deal on the attacker's scale (a rushing basic attack
## or its strongest ability), with a tolerance for rounding.
static func max_damage(race: CatRace) -> float:
	var base := DamageRules.BASIC_ATTACK_DAMAGE
	if race != null:
		for ability in race.abilities:
			base = maxf(base, ability.damage)
	return DamageRules.outgoing(base, race, true) * TOLERANCE


static func is_plausible(race: CatRace, damage: float, distance: float, msec_since_last: int) -> bool:
	if is_nan(damage) or is_nan(distance) or damage <= 0.0:
		return false
	return damage <= max_damage(race) and distance <= MAX_REACH and msec_since_last >= MIN_REPEAT_MSEC
