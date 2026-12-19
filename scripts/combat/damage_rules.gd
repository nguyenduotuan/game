class_name DamageRules
extends RefCounted
## The one place that turns base damage into final damage. Pure functions, no nodes,
## so the balance is easy to test and the same rules serve PvP and PvE (and the host later).
##
## Attacker side: base x strength x rush bonus. Defender side: x defense, low-health
## passive and guard. A hit never does less than MIN_DAMAGE.

const MIN_DAMAGE := 1.0
const BASIC_ATTACK_DAMAGE := 10.0
const BASIC_ATTACK_COOLDOWN := 0.42


## `rushing` is true while the attacker sprints or dashes (a passive may reward it).
static func outgoing(base: float, race: CatRace, rushing: bool) -> float:
	if race == null:
		return base
	var multiplier := race.stats.damage_multiplier()
	if rushing and race.passive != null:
		multiplier *= 1.0 + race.passive.rush_damage_bonus
	return base * multiplier


## `guard_reduction` is the fraction blocked by an active guard (0 when not guarding).
static func incoming(damage: float, race: CatRace, health_ratio: float, guard_reduction: float = 0.0) -> float:
	var multiplier := 1.0 - clampf(guard_reduction, 0.0, 1.0)
	if race != null:
		multiplier *= race.stats.damage_taken_multiplier()
		var passive := race.passive
		if passive != null and health_ratio <= passive.low_health_threshold:
			multiplier *= 1.0 - passive.low_health_reduction
	return maxf(MIN_DAMAGE, damage * multiplier)


## Basic attack damage per second of `attacker` against `defender` (balance checks).
static func basic_attack_dps(attacker: CatRace, defender: CatRace) -> float:
	var cooldown := BASIC_ATTACK_COOLDOWN * (attacker.stats.cooldown_multiplier() if attacker != null else 1.0)
	return incoming(outgoing(BASIC_ATTACK_DAMAGE, attacker, false), defender, 1.0) / cooldown
