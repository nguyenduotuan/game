class_name MatchRules
extends RefCounted
## Lives and winner of a PvP match. Pure data and rules (no nodes), so it is easy to test
## and the host can own it later. Every fighter starts with LIVES_PER_CAT lives; the last
## fighter with lives left wins.

const LIVES_PER_CAT := 3
const NO_WINNER := -1

var _lives: Dictionary = {}


func _init(fighter_ids: Array[int], lives: int = LIVES_PER_CAT) -> void:
	for id in fighter_ids:
		_lives[id] = lives


func lives_of(id: int) -> int:
	return _lives.get(id, 0)


func is_out(id: int) -> bool:
	return lives_of(id) <= 0


## Takes one life (never below zero) and returns how many are left.
func lose_life(id: int) -> int:
	if _lives.has(id):
		_lives[id] = maxi(0, _lives[id] - 1)
	return lives_of(id)


## Takes every remaining life (a player who left the match).
func eliminate(id: int) -> void:
	if _lives.has(id):
		_lives[id] = 0


func fighters_left() -> Array[int]:
	var left: Array[int] = []
	for id: int in _lives:
		if not is_out(id):
			left.append(id)
	return left


## Over once at most one fighter has lives left (nobody left means a draw).
func is_over() -> bool:
	return fighters_left().size() <= 1


func winner() -> int:
	var left := fighters_left()
	return left[0] if left.size() == 1 else NO_WINNER
