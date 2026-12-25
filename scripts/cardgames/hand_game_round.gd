class_name HandGameRound
extends RefCounted
## The shared bones of the turn-based hand games (Mau Mau, Uno, Go Fish): the seats in turn order,
## whose turn it is, every hand, the stock, the winners and the running win tally. Like
## BlackjackRound it is the single source of truth, lives only on the host (or in a solo game) and
## knows nothing about scenes, timers or networking.
##
## A new table starts in RESULTS (nothing dealt yet; `round_number` is 0).
##
## A game is played through `apply(id, action)`, where an action is a plain Dictionary such as
## {"t": "play", "card": 12} (see each game for its actions). `legal_actions(id)` lists everything
## the player may do now, which is also what a bot chooses from. Every player gets a private view
## from `snapshot_for(id)`: hands of the others are only counts.

enum Phase { PLAYING, RESULTS }

var phase: Phase = Phase.RESULTS
var round_number: int = 0
## Seat ids in turn order.
var order: Array[int] = []
var current: int = -1
## +1 or -1; Uno's reverse card flips it.
var direction: int = 1
var hands: Dictionary = {}
var stock: Array[int] = []
var discard: Array[int] = []
var winners: Array[int] = []
var wins: Dictionary = {}
## The host's setting for the game (see CardGames.option_settings): cards dealt to each player in
## Mau Mau and Uno, the stock pile in Skip-Bo. 0 means the game's default.
var option: int = 0

var _rng := RandomNumberGenerator.new()


func _init() -> void:
	_rng.randomize()


func add_seat(id: int) -> void:
	if not order.has(id):
		order.append(id)
		order.sort()
		wins[id] = 0


## A player leaves: their cards go back to the stock and the game carries on without them.
func remove_seat(id: int) -> void:
	var index := order.find(id)
	if index < 0:
		return
	var was_current := id == current
	_release_cards(id)
	order.remove_at(index)
	hands.erase(id)
	wins.erase(id)
	if phase != Phase.PLAYING:
		return
	if order.size() < 2:
		_finish(order.duplicate())
	elif was_current:
		current = order[index % order.size()]
		_on_turn_changed()


## Deals a new round. `stacked_stock` is for tests: the stock is drawn in exactly that order.
## Returns false when fewer than two players sit at the table.
func start_round(stacked_stock: Array[int] = []) -> bool:
	if order.size() < 2:
		return false
	round_number += 1
	phase = Phase.PLAYING
	winners = []
	direction = 1
	hands = {}
	for id in order:
		hands[id] = [] as Array[int]
	discard = []
	if stacked_stock.is_empty():
		stock = _build_stock()
		_shuffle(stock)
	else:
		stock = stacked_stock.duplicate()
		stock.reverse()
	current = order[(round_number - 1) % order.size()]
	_deal()
	return true


## Everything `id` may do right now; empty when it is not their turn.
func legal_actions(_id: int) -> Array[Dictionary]:
	return []


## Performs `action` for `id` and returns true, or returns false and changes nothing when it is
## not allowed.
func apply(_id: int, _action: Dictionary) -> bool:
	return false


## A simple computer move: a random card play when there is one, otherwise the plain action.
func bot_action(id: int) -> Dictionary:
	var actions := legal_actions(id)
	if actions.is_empty():
		return {}
	var plays := actions.filter(func(action: Dictionary) -> bool: return action["t"] == "play")
	if not plays.is_empty():
		return plays[_rng.randi_range(0, plays.size() - 1)]
	return actions[0]


## What `id` may see: counts for everybody, the cards only for themselves.
func snapshot_for(id: int) -> Dictionary:
	var counts := {}
	for seat_id in order:
		counts[seat_id] = (hands[seat_id] as Array).size() if hands.has(seat_id) else 0
	return {
		"phase": int(phase),
		"round": round_number,
		"order": order.duplicate(),
		"current": current,
		"direction": direction,
		"counts": counts,
		"hand": (hands[id] as Array).duplicate() if hands.has(id) else [],
		"stock": stock.size(),
		"winners": winners.duplicate(),
		"wins": wins.duplicate(),
	}


# ---------------------------------------------------------------- for the games

func _build_stock() -> Array[int]:
	var cards: Array[int] = []
	for card in CardDeck.CARDS_PER_DECK:
		cards.append(card)
	return cards


## Each game deals its own opening hands here.
func _deal() -> void:
	pass


func _release_cards(id: int) -> void:
	if hands.has(id):
		stock.append_array(hands[id] as Array)
		_shuffle(stock)


func _on_turn_changed() -> void:
	pass


func _hand(id: int) -> Array[int]:
	return hands[id]


func _shuffle(cards: Array[int]) -> void:
	for i in range(cards.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var swap := cards[i]
		cards[i] = cards[j]
		cards[j] = swap


## The next card of the stock. When it runs out the discard pile (except its top card) is shuffled
## back in. Returns -1 when no card is left anywhere.
func _draw() -> int:
	if stock.is_empty() and discard.size() > 1:
		var top: int = discard.pop_back()
		stock.assign(discard)
		_shuffle(stock)
		discard = [top]
	if stock.is_empty():
		return -1
	return stock.pop_back()


func _give(id: int, count: int) -> void:
	for _i in count:
		var card := _draw()
		if card >= 0:
			_hand(id).append(card)


## The turn passes `steps` seats along the current direction.
func _advance(steps: int = 1) -> void:
	var index := order.find(current)
	current = order[posmod(index + direction * steps, order.size())]
	_on_turn_changed()


func _finish(ids: Array[int]) -> void:
	winners = ids
	for id in ids:
		wins[id] = int(wins.get(id, 0)) + 1
	phase = Phase.RESULTS
