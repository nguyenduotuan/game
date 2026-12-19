class_name CatStats
extends Resource
## The four Brawlhalla-style stats of a race. Static configuration only.
##
## 5 is neutral (multiplier 1.0). Every race spends the same BUDGET of points,
## so a race that is strong in one stat is weaker in another. The multipliers are
## linear in the points, which keeps the trade-offs easy to reason about and test.

const NEUTRAL := 5
const MIN_POINTS := 2
const MAX_POINTS := 8
const BUDGET := 20

const DAMAGE_PER_POINT := 0.06
const COOLDOWN_PER_POINT := 0.05
const DEFENSE_PER_POINT := 0.05
const SPEED_PER_POINT := 0.05

## Damage dealt.
@export_range(2, 8) var strength: int = NEUTRAL
## Attack and ability cooldown speed.
@export_range(2, 8) var dexterity: int = NEUTRAL
## Damage reduction.
@export_range(2, 8) var defense: int = NEUTRAL
## Movement speed.
@export_range(2, 8) var speed: int = NEUTRAL


func total() -> int:
	return strength + dexterity + defense + speed


func is_valid() -> bool:
	for points in [strength, dexterity, defense, speed]:
		if points < MIN_POINTS or points > MAX_POINTS:
			return false
	return total() == BUDGET


func damage_multiplier() -> float:
	return 1.0 + (strength - NEUTRAL) * DAMAGE_PER_POINT


## Multiplies attack and ability cooldowns: below 1.0 means they come back sooner.
func cooldown_multiplier() -> float:
	return 1.0 - (dexterity - NEUTRAL) * COOLDOWN_PER_POINT


## Multiplies damage taken: below 1.0 means the cat takes less.
func damage_taken_multiplier() -> float:
	return 1.0 - (defense - NEUTRAL) * DEFENSE_PER_POINT


func speed_multiplier() -> float:
	return 1.0 + (speed - NEUTRAL) * SPEED_PER_POINT
