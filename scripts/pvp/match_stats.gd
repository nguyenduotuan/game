class_name MatchStats
extends RefCounted
## Per-match combat totals. Times are monotonic milliseconds.

const ASSIST_WINDOW_MS := 10000
const NO_ATTACKER := -1

var totals: Dictionary = {}
var _recent_hits: Dictionary = {}


func _init(ids: Array[int]) -> void:
	for id in ids:
		totals[id] = {"damage_dealt": 0.0, "damage_received": 0.0, "kills": 0, "deaths": 0, "assists": 0}
		_recent_hits[id] = {}


func record_hit(victim: int, attacker: int, damage: float, time_ms: int) -> void:
	if not totals.has(victim) or damage <= 0.0:
		return
	totals[victim]["damage_received"] += damage
	if totals.has(attacker) and attacker != victim:
		totals[attacker]["damage_dealt"] += damage
		_recent_hits[victim][attacker] = time_ms


## Damage dealt to something that is not a fighter (an Infinite enemy).
func record_damage_dealt(attacker: int, damage: float) -> void:
	if totals.has(attacker) and damage > 0.0:
		totals[attacker]["damage_dealt"] += damage


## A kill of something that is not a fighter (an Infinite enemy).
func record_kill(attacker: int) -> void:
	if totals.has(attacker):
		totals[attacker]["kills"] += 1


## Replaces the totals with the ones the host sent, keeping only known fighters and numbers.
func apply_received(received: Variant) -> void:
	if not received is Dictionary:
		return
	for id: int in totals:
		var values: Variant = (received as Dictionary).get(id)
		if not values is Dictionary:
			continue
		for key: String in totals[id]:
			var value: Variant = (values as Dictionary).get(key)
			if value is int or value is float:
				totals[id][key] = int(value) if totals[id][key] is int else float(value)


func record_death(victim: int, killer: int, time_ms: int) -> void:
	if not totals.has(victim):
		return
	totals[victim]["deaths"] += 1
	if totals.has(killer) and killer != victim:
		totals[killer]["kills"] += 1
		for attacker: int in _recent_hits[victim]:
			var age: int = time_ms - _recent_hits[victim][attacker]
			if attacker != killer and age >= 0 and age <= ASSIST_WINDOW_MS:
				totals[attacker]["assists"] += 1
	_recent_hits[victim].clear()
