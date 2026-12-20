class_name PokerRound
extends RefCounted
## Host-owned fixed-limit Texas Hold'em state. It has no scene, timer, or networking dependency.

enum Phase { WAITING, PREFLOP, FLOP, TURN, RIVER, RESULTS }

const STARTING_CHIPS := 500
const SMALL_BLIND := 5
const BIG_BLIND := 10
const MAX_RAISES_PER_STREET := 4
const RAISING_BY_PHASE := {
	Phase.PREFLOP: 10,
	Phase.FLOP: 10,
	Phase.TURN: 20,
	Phase.RIVER: 20,
}


class Seat:
	extends RefCounted

	var cards: Array[int] = []
	var chips: int = STARTING_CHIPS
	var chips_at_start: int = STARTING_CHIPS
	var street_bet: int = 0
	var total_bet: int = 0
	var folded: bool = false
	var departed: bool = false
	var last_action: String = ""
	var outcome: String = ""
	var wins: int = 0
	var losses: int = 0
	var pushes: int = 0


var phase: Phase = Phase.WAITING
var round_number: int = 0
var dealer_button: int = -1
var to_act: int = -1
var pot: int = 0
var community: Array[int] = []
var deck: CardDeck = CardDeck.new()
var seats: Dictionary = {}

var _current_bet: int = 0
var _raise_count: int = 0
var _pending: Dictionary = {}


func add_seat(id: int) -> void:
	if not seats.has(id):
		seats[id] = Seat.new()


func remove_seat(id: int) -> void:
	if not seats.has(id):
		return
	var seat := seats[id] as Seat
	if phase in [Phase.WAITING, Phase.RESULTS]:
		seats.erase(id)
		return
	seat.departed = true
	seat.folded = true
	seat.last_action = "FOLD"
	_pending.erase(id)
	_continue_after(id if to_act == id else to_act)


func seat_ids() -> Array[int]:
	var ids: Array[int] = []
	for id: int in seats:
		ids.append(id)
	ids.sort()
	return ids


func open_hand() -> bool:
	var ids := seat_ids()
	if ids.size() < 2 or phase not in [Phase.WAITING, Phase.RESULTS]:
		return false
	if round_number > 0:
		for id: int in ids:
			if (seats[id] as Seat).departed:
				seats.erase(id)
		ids = seat_ids()
	if ids.size() < 2:
		return false
	round_number += 1
	var old_button_index := ids.find(dealer_button)
	dealer_button = ids[posmod(old_button_index + 1, ids.size())]
	community.clear()
	pot = 0
	_current_bet = 0
	_raise_count = 0
	_pending.clear()
	to_act = -1
	phase = Phase.PREFLOP
	for id: int in ids:
		var seat := seats[id] as Seat
		if seat.chips < BIG_BLIND:
			seat.chips = STARTING_CHIPS
		seat.chips_at_start = seat.chips
		seat.cards.clear()
		seat.street_bet = 0
		seat.total_bet = 0
		seat.folded = false
		seat.departed = false
		seat.last_action = ""
		seat.outcome = ""
	if deck.remaining() < ids.size() * 2 + 8:
		deck.shuffle()
	var deal_order := _order_after(dealer_button)
	var small_blind_id: int = deal_order[0]
	var big_blind_id: int = deal_order[1]
	if ids.size() == 2:
		small_blind_id = dealer_button
		big_blind_id = deal_order[0]
		deal_order = [dealer_button, big_blind_id]
	_post_blind(small_blind_id, SMALL_BLIND)
	_post_blind(big_blind_id, BIG_BLIND)
	for _pass in 2:
		for id: int in deal_order:
			(seats[id] as Seat).cards.append(deck.draw())
	for id: int in ids:
		_pending[id] = true
	_current_bet = BIG_BLIND
	to_act = _next_pending_after(big_blind_id)
	return true


func is_betting() -> bool:
	return phase in [Phase.PREFLOP, Phase.FLOP, Phase.TURN, Phase.RIVER]


func call_amount(id: int) -> int:
	if not seats.has(id):
		return 0
	return maxi(0, _current_bet - (seats[id] as Seat).street_bet)


func can_check(id: int) -> bool:
	return is_betting() and id == to_act and call_amount(id) == 0


func can_call(id: int) -> bool:
	return is_betting() and id == to_act and call_amount(id) > 0 \
			and (seats[id] as Seat).chips >= call_amount(id)


func raise_amount() -> int:
	return int(RAISING_BY_PHASE.get(phase, 0))


func can_raise(id: int) -> bool:
	if not is_betting() or id != to_act or _raise_count >= MAX_RAISES_PER_STREET:
		return false
	var seat := seats[id] as Seat
	return seat.chips >= call_amount(id) + raise_amount()


func act(id: int, action: String) -> bool:
	if not is_betting() or id != to_act or not seats.has(id):
		return false
	var seat := seats[id] as Seat
	match action:
		"fold":
			seat.folded = true
			seat.last_action = "FOLD"
			_pending.erase(id)
		"check":
			if not can_check(id):
				return false
			seat.last_action = "CHECK"
			_pending.erase(id)
		"call":
			if not can_call(id):
				return false
			_pay(seat, call_amount(id))
			seat.last_action = "CALL"
			_pending.erase(id)
		"raise":
			if not can_raise(id):
				return false
			var amount := call_amount(id) + raise_amount()
			if _current_bet == 0:
				amount = raise_amount()
			_pay(seat, amount)
			_current_bet = seat.street_bet
			_raise_count += 1
			seat.last_action = "RAISE"
			_pending.clear()
			for other_id: int in seat_ids():
				if not (seats[other_id] as Seat).folded and other_id != id:
					_pending[other_id] = true
		_:
			return false
	_continue_after(id)
	return true


func timeout() -> void:
	if not is_betting() or to_act == -1:
		return
	act(to_act, "check" if can_check(to_act) else "fold")


func snapshot(local_id: int) -> Dictionary:
	var seat_data: Dictionary = {}
	for id: int in seat_ids():
		var seat := seats[id] as Seat
		var shown_cards: Array[int] = seat.cards.duplicate()
		if id != local_id and (phase != Phase.RESULTS or seat.folded):
			shown_cards = [CardDeck.HIDDEN, CardDeck.HIDDEN]
		var display := seat.last_action
		if seat.folded:
			display = "FOLD"
		elif phase == Phase.RESULTS:
			display = seat.outcome
		elif id == to_act:
			display = "TURN"
		elif id == dealer_button:
			display = "BTN"
		elif display.is_empty():
			display = "WAIT"
		seat_data[id] = {
			"hands": [{
				"cards": shown_cards,
				"total": 0,
				"state": 1,
				"outcome": -1,
			}],
			"chips": seat.chips,
			"delta": seat.chips - seat.chips_at_start,
			"display": display,
			"wins": seat.wins,
			"losses": seat.losses,
			"pushes": seat.pushes,
			"folded": seat.folded,
		}
	return {
		"phase": int(phase),
		"round": round_number,
		"order": seat_ids(),
		"dealer": community.duplicate(),
		"dealer_label": "BOARD",
		"dealer_total": 0,
		"seats": seat_data,
		"pot": pot,
		"to_act": to_act,
		"button": dealer_button,
		"call_amount": call_amount(local_id),
		"raise_amount": raise_amount(),
		"can_check": can_check(local_id),
		"can_call": can_call(local_id),
		"can_raise": can_raise(local_id),
	}


func _post_blind(id: int, amount: int) -> void:
	var seat := seats[id] as Seat
	_pay(seat, amount)
	seat.last_action = "BLIND"


func _pay(seat: Seat, amount: int) -> void:
	seat.chips -= amount
	seat.street_bet += amount
	seat.total_bet += amount
	pot += amount


func _continue_after(previous_id: int) -> void:
	var active := _active_ids()
	if active.size() <= 1:
		_award_uncontested(active[0] if not active.is_empty() else -1)
	elif _pending.is_empty():
		_advance_street()
	else:
		to_act = _next_pending_after(previous_id)


func _advance_street() -> void:
	match phase:
		Phase.PREFLOP:
			phase = Phase.FLOP
			deck.draw()
			for _card in 3:
				community.append(deck.draw())
		Phase.FLOP:
			phase = Phase.TURN
			deck.draw()
			community.append(deck.draw())
		Phase.TURN:
			phase = Phase.RIVER
			deck.draw()
			community.append(deck.draw())
		Phase.RIVER:
			_showdown()
			return
	_current_bet = 0
	_raise_count = 0
	_pending.clear()
	for id: int in _active_ids():
		(seats[id] as Seat).street_bet = 0
		_pending[id] = true
	to_act = _next_pending_after(dealer_button)


func _showdown() -> void:
	var winners: Array[int] = []
	var best: Array[int] = []
	for id: int in _active_ids():
		var cards: Array[int] = (seats[id] as Seat).cards.duplicate()
		cards.append_array(community)
		var score := PokerRules.best_hand(cards)
		if PokerRules.beats(score, best):
			winners = [id]
			best = score
		elif score == best:
			winners.append(id)
	_award_pot(winners)


func _award_uncontested(winner_id: int) -> void:
	var winners: Array[int] = []
	if winner_id != -1:
		winners.append(winner_id)
	_award_pot(winners)


@warning_ignore("integer_division")
func _award_pot(winners: Array[int]) -> void:
	_pending.clear()
	to_act = -1
	if winners.is_empty():
		phase = Phase.RESULTS
		return
	var share := pot / winners.size()
	var remainder := pot % winners.size()
	for id: int in winners:
		(seats[id] as Seat).chips += share
		if winners.size() == 1:
			(seats[id] as Seat).wins += 1
		else:
			(seats[id] as Seat).pushes += 1
		(seats[id] as Seat).outcome = "WIN" if winners.size() == 1 else "SPLIT"
	for id: int in seat_ids():
		var seat := seats[id] as Seat
		if not winners.has(id):
			seat.losses += 1
			seat.outcome = "FOLD" if seat.folded else "LOSE"
	for id: int in _order_after(dealer_button):
		if remainder <= 0:
			break
		if winners.has(id):
			(seats[id] as Seat).chips += 1
			remainder -= 1
	phase = Phase.RESULTS
	for id: int in seat_ids():
		if (seats[id] as Seat).departed:
			seats.erase(id)


func _active_ids() -> Array[int]:
	var active: Array[int] = []
	for id: int in seat_ids():
		if not (seats[id] as Seat).folded:
			active.append(id)
	return active


func _next_pending_after(id: int) -> int:
	for next_id: int in _order_after(id):
		if _pending.has(next_id):
			return next_id
	return -1


func _order_after(id: int) -> Array[int]:
	var ids := seat_ids()
	var result: Array[int] = []
	if ids.is_empty():
		return result
	var index := ids.find(id)
	for offset in range(1, ids.size() + 1):
		result.append(ids[posmod(index + offset, ids.size())])
	return result
