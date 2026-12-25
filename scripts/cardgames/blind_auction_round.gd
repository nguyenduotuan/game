class_name BlindAuctionRound
extends RefCounted
## The rules of Blind Auction for two seats. Scene-free; the host owns the only instance.
##
## Both players hold the same bidding cards (the spades Ace-King, worth 1-13). The prize cards
## (the hearts, worth 1-13) are drawn one at a time into the pool. Both players commit a bid in
## secret; when both have, the bids are revealed together. The higher bid takes the whole pool.
## A tie takes nothing: another prize joins the pool and both bid again. Bids are never reused.
## A bid is first selected (changeable), then confirmed by each player. `snapshot_for` never
## contains the opponent's cards or selection, only whether they have confirmed.

enum Phase { BIDDING, REVEAL, OVER }

const CARDS := 13
const PRIZE_BASE := 13

var ids: Array[int] = []
var phase: Phase = Phase.OVER
var game_number: int = 0
var pool: Array[int] = []
var tie_streak: int = 0
var reveal: Dictionary = {}

var _hands: Dictionary = {}
var _collected: Dictionary = {}
var _scores: Dictionary = {}
var _bids: Dictionary = {}
var _picks: Dictionary = {}
var _deck: Array[int] = []
var _reveal_count: int = 0
var _rng := RandomNumberGenerator.new()


static func value_of(card: int) -> int:
	return CardDeck.rank_of(card) + 1


func _init() -> void:
	_rng.randomize()


func add_seat(id: int) -> void:
	if ids.size() < 2 and not ids.has(id):
		ids.append(id)


## Deals a new game. `prize_order` (first card drawn first) is for tests; otherwise shuffled.
func start(prize_order: Array[int] = []) -> bool:
	if ids.size() != 2:
		return false
	_deck.clear()
	if prize_order.is_empty():
		for rank in CARDS:
			_deck.append(PRIZE_BASE + rank)
		for i in range(_deck.size() - 1, 0, -1):
			var j := _rng.randi_range(0, i)
			var swap := _deck[i]
			_deck[i] = _deck[j]
			_deck[j] = swap
	else:
		_deck.assign(prize_order)
		_deck.reverse()
	for id in ids:
		_hands[id] = []
		for rank in CARDS:
			_hands[id].append(rank)
		_collected[id] = []
		_scores[id] = 0
	_bids.clear()
	_picks.clear()
	pool = [_deck.pop_back()]
	tie_streak = 0
	reveal = {}
	game_number += 1
	phase = Phase.BIDDING
	return true


func has_committed(id: int) -> bool:
	return _bids.has(id)


func hand_of(id: int) -> Array:
	return _hands.get(id, [])


func score_of(id: int) -> int:
	return int(_scores.get(id, 0))


func pool_value() -> int:
	return _sum(pool)


func picked(id: int) -> int:
	return int(_picks.get(id, -1))


## Chooses the card a seat intends to bid. It can be changed until the seat confirms.
func select(id: int, card: int) -> bool:
	if phase != Phase.BIDDING or not ids.has(id) or _bids.has(id) or not hand_of(id).has(card):
		return false
	_picks[id] = card
	return true


## Locks in the selected card. Resolves once both seats have confirmed.
func confirm(id: int) -> bool:
	if phase != Phase.BIDDING or not _picks.has(id) or _bids.has(id):
		return false
	_bids[id] = _picks[id]
	if _bids.size() == 2:
		_resolve()
	return true


## Selects and confirms in one step (computer cats, timeouts).
func submit(id: int, card: int) -> bool:
	return select(id, card) and confirm(id)


## Leaves the reveal: the next bid starts, or the game is over.
func advance() -> void:
	if phase == Phase.REVEAL:
		phase = Phase.OVER if _is_finished() else Phase.BIDDING


func winners() -> Array[int]:
	var best := -1
	var result: Array[int] = []
	for id in ids:
		var score := score_of(id)
		if score > best:
			best = score
			result = [id]
		elif score == best:
			result.append(id)
	return result


## A bid for a computer cat (or a player who ran out of time): scales with the pool's worth
## against what is still to be won, with a little noise.
func bot_bid(id: int) -> int:
	var hand := hand_of(id)
	if hand.is_empty():
		return -1
	var hand_total := 0
	for card in hand:
		hand_total += value_of(card)
	var remaining_prizes := pool_value() + _sum(_deck)
	var target := float(pool_value()) * hand_total / maxf(1.0, remaining_prizes) + _rng.randf_range(-1.5, 1.5)
	var best: int = hand[0]
	for card in hand:
		if absf(value_of(card) - target) < absf(value_of(best) - target):
			best = card
	return best


func snapshot_for(viewer: int) -> Dictionary:
	var hands := {}
	var committed := {}
	var collected := {}
	var scores := {}
	for id in ids:
		var visible := id == viewer or phase == Phase.OVER
		scores[id] = score_of(id) if visible else -1
		collected[id] = _collected[id].duplicate() if visible else _collected[id].map(func(_card: int) -> int: return CardDeck.HIDDEN)
		# Only a seat's own cards are sent to it; the opponent's hand is face down.
		hands[id] = hand_of(id).duplicate() if id == viewer else hand_of(id).map(func(_card: int) -> int: return CardDeck.HIDDEN)
		committed[id] = _bids.has(id)
	return {
		"phase": int(phase), "round": game_number, "ids": ids.duplicate(),
		"hands": hands, "collected": collected, "scores": scores,
		"committed": committed, "my_bid": picked(viewer), "pool": pool.duplicate(),
		"pool_value": pool_value(), "ties": tie_streak, "left": _deck.size(),
		"reveal": reveal.duplicate(true), "winners": winners() if phase == Phase.OVER else [],
	}


func _resolve() -> void:
	var first: int = ids[0]
	var second: int = ids[1]
	var bid_first: int = _bids[first]
	var bid_second: int = _bids[second]
	var winner := 0
	if bid_first != bid_second:
		winner = first if value_of(bid_first) > value_of(bid_second) else second
	_reveal_count += 1
	reveal = {"n": _reveal_count, "bids": _bids.duplicate(), "winner": winner, "prizes": pool.duplicate()}
	if value_of(bid_first) == value_of(bid_second):
		reveal["winner"] = 0
	_hands[first].erase(bid_first)
	_hands[second].erase(bid_second)
	_bids.clear()
	_picks.clear()
	if int(reveal["winner"]) == 0:
		tie_streak += 1
		if not _deck.is_empty():
			pool.append(_deck.pop_back())
	else:
		_collected[winner].append_array(pool)
		_scores[winner] = score_of(winner) + pool_value()
		pool.clear()
		tie_streak = 0
		if not _deck.is_empty():
			pool.append(_deck.pop_back())
	phase = Phase.REVEAL


func _is_finished() -> bool:
	return pool.is_empty() or hand_of(ids[0]).is_empty()


func _sum(cards: Array) -> int:
	var total := 0
	for card in cards:
		total += value_of(card)
	return total
