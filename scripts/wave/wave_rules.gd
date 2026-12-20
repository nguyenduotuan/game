class_name WaveRules
extends RefCounted
## How the wave mode gets harder, and how fast the run level rises. Pure functions.
##
## Waves grow in size, toughness, speed and attack damage (speed capped so it stays fair),
## runners join from wave 3 and a brute arrives every fifth wave. More players add
## enemies and health. Run experience (for the cards) is separate from the player's general
## experience (profile level).

const FIRST_RUNNER_WAVE := 3
const BRUTE_EVERY := 5
const MAX_SPEED_SCALE := 1.3

## kind: health, speed, attack damage, run xp, general xp, jump (the tallest ledge it climbs, in
## 16 px tiles), look (an EnemySprite look) and the color of its death burst.
const KINDS := {
	&"grunt": {"health": 16.0, "speed": 30.0, "damage": 4.0, "run_xp": 6, "xp": 8, "jump": 2, "look": &"slime", "color": Color(0.83, 0.33, 0.38)},
	&"runner": {"health": 10.0, "speed": 56.0, "damage": 3.0, "run_xp": 5, "xp": 6, "jump": 3, "look": &"thornfox", "color": Color(0.87, 0.66, 0.25)},
	&"brute": {"health": 90.0, "speed": 22.0, "damage": 9.0, "run_xp": 25, "xp": 40, "jump": 3, "look": &"golem", "color": Color(0.58, 0.38, 0.84)},
}


static func enemy_count(wave: int, players: int = 1) -> int:
	var solo := 5.0 + 2.5 * (wave - 1)
	return roundi(solo * (1.0 + 0.5 * (maxi(1, players) - 1)))


static func health_scale(wave: int, players: int = 1) -> float:
	return (1.0 + 0.1 * (wave - 1)) * (1.0 + 0.25 * (maxi(1, players) - 1))


static func speed_scale(wave: int) -> float:
	return minf(1.0 + 0.015 * (wave - 1), MAX_SPEED_SCALE)


static func damage_scale(wave: int) -> float:
	return 1.0 + 0.04 * (wave - 1)


static func spawn_interval(wave: int) -> float:
	return maxf(0.35, 1.0 - 0.04 * wave)


## The enemies of a wave in spawn order: brutes first, then a mix of grunts and runners.
static func kinds_for_wave(wave: int, players: int = 1) -> Array[StringName]:
	var kinds: Array[StringName] = []
	var total := enemy_count(wave, players)
	if wave % BRUTE_EVERY == 0:
		for i in wave / BRUTE_EVERY:
			kinds.append(&"brute")
	while kinds.size() < total:
		var runner := wave >= FIRST_RUNNER_WAVE and kinds.size() % 3 == 2
		kinds.append(&"runner" if runner else &"grunt")
	return kinds


## Final numbers of one enemy of `kind` in `wave`.
static func stats_for(kind: StringName, wave: int, players: int = 1) -> Dictionary:
	var base: Dictionary = KINDS[kind]
	return {
		"health": float(base["health"]) * health_scale(wave, players),
		"speed": float(base["speed"]) * speed_scale(wave),
		"damage": float(base["damage"]) * damage_scale(wave),
		"run_xp": int(base["run_xp"]),
		"xp": int(base["xp"]),
		"jump": int(base["jump"]),
		"look": base["look"],
		"color": base["color"],
	}


static func run_xp_needed(run_level: int) -> int:
	return 30 + 15 * (run_level - 1)
