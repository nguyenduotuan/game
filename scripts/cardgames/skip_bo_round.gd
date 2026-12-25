class_name SkipBoRound
extends HandGameRound
## Skip-Bo with the 162-card deck: twelve cards of each number 1-12 and 18 Skip-Bo wilds. Every
## player has a stock pile (the first to play it all away wins; its size is the host's `option`),
## four discard piles and a hand of five. The four build piles in the middle grow from 1 to 12 and
## are then cleared; a wild stands for whatever number the pile needs next.
##
## A turn: the hand is filled up to five cards, then any number of cards may be played from the
## hand, the top of the stock or the top of a discard pile onto a build pile. Emptying the hand
## deals five new cards at once. The turn ends by discarding one hand card onto a discard pile.
##
## A card is its number 1-12, or WILD (0). A build pile holding n cards needs the number n + 1 next.
## Actions: {"t": "play", "card": c, "src": HAND|STOCK|DISCARD, "slot": discard pile, "pile": build
## pile}, {"t": "discard", "card": c, "slot": discard pile} and {"t": "pass"} (only when nothing
## else can be done).

const WILD := 0
const HIGHEST := 12
const COPIES_PER_NUMBER := 12
const WILD_COPIES := 18
const HAND_SIZE := 5
const BUILD_PILES := 4
const DISCARD_PILES := 4
const MIN_STOCK := 5
const MAX_STOCK := 30
const DEFAULT_STOCK := 20
## Cards that stay in the draw pile after dealing the stocks.
const RESERVED_CARDS := 40

enum Source { HAND, STOCK, DISCARD }

## Per player: the stock pile (the last card is the top) and the discard piles.
var stocks: Dictionary = {}
var discards: Dictionary = {}
var builds: Array[Array] = []
## Cleared build piles, shuffled back into the draw pile when it runs out.
var completed: Array[int] = []
## The stock size this round, after fitting the host's setting to the number of players.
var stock_size: int = DEFAULT_STOCK


func legal_actions(id: int) -> Array[Dictionary]:
	var actions: Array[Dictionary] = []
	if phase != Phase.PLAYING or id != current:
		return actions
	var seen := {}
	for card in _hand(id):
		if seen.has(card):
			continue
		seen[card] = true
		_add_plays(actions, card, Source.HAND, 0)
		for slot in DISCARD_PILES:
			actions.append({"t": "discard", "card": card, "slot": slot})
	var stock_pile: Array = stocks[id]
	if not stock_pile.is_empty():
		_add_plays(actions, stock_pile.back(), Source.STOCK, 0)
	for slot in DISCARD_PILES:
		var pile: Array = _discard_piles(id)[slot]
		if not pile.is_empty():
			_add_plays(actions, pile.back(), Source.DISCARD, slot)
	if actions.is_empty():
		actions.append({"t": "pass"})
	return actions


func apply(id: int, action: Dictionary) -> bool:
	if phase != Phase.PLAYING or id != current:
		return false
	match str(action.get("t", "")):
		"play":
			return _try_play(id, action)
		"discard":
			return _try_discard(id, action)
		"pass":
			var actions := legal_actions(id)
			if actions.size() != 1 or actions[0]["t"] != "pass":
				return false
			_advance()
			return true
	return false


## Stock plays first, then plain cards; wilds and discarding come last.
func bot_action(id: int) -> Dictionary:
	var actions := legal_actions(id)
	var best := {}
	var best_score := -1
	for action in actions:
		var score := _bot_score(action)
		if score > best_score or (score == best_score and _rng.randi() % 2 == 0):
			best = action
			best_score = score
	return best


func snapshot_for(id: int) -> Dictionary:
	var snapshot := super.snapshot_for(id)
	var build_sizes: Array[int] = []
	for pile in builds:
		build_sizes.append(pile.size())
	var tops := {}
	var left := {}
	var piles := {}
	for seat_id in order:
		var stock_pile: Array = stocks.get(seat_id, [])
		tops[seat_id] = stock_pile.back() if not stock_pile.is_empty() else -1
		left[seat_id] = stock_pile.size()
		piles[seat_id] = _discard_piles(seat_id).duplicate(true)
	snapshot["builds"] = build_sizes
	snapshot["build_cards"] = builds.duplicate(true)
	snapshot["stock_tops"] = tops
	snapshot["stock_left"] = left
	snapshot["discards"] = piles
	snapshot["plays"] = legal_actions(id)
	return snapshot


# ---------------------------------------------------------------- rules

func _build_stock() -> Array[int]:
	var cards: Array[int] = []
	for number in range(1, HIGHEST + 1):
		for _copy in COPIES_PER_NUMBER:
			cards.append(number)
	for _copy in WILD_COPIES:
		cards.append(WILD)
	return cards


@warning_ignore("integer_division")
func _deal() -> void:
	var wanted := option if option > 0 else DEFAULT_STOCK
	stock_size = clampi(mini(wanted, (stock.size() - RESERVED_CARDS) / order.size()), 1, MAX_STOCK)
	stocks = {}
	discards = {}
	for id in order:
		var pile: Array[int] = []
		for _i in stock_size:
			pile.append(_draw())
		stocks[id] = pile
		var empty_piles: Array = []
		for _slot in DISCARD_PILES:
			empty_piles.append([] as Array[int])
		discards[id] = empty_piles
	builds = []
	for _pile in BUILD_PILES:
		builds.append([] as Array[int])
	completed = []
	_give(current, HAND_SIZE)


func _release_cards(id: int) -> void:
	if not hands.has(id):
		return
	stock.append_array(hands[id] as Array)
	stock.append_array(stocks.get(id, []) as Array)
	for pile: Array in _discard_piles(id):
		stock.append_array(pile)
	stocks.erase(id)
	discards.erase(id)
	_shuffle(stock)


func _on_turn_changed() -> void:
	_give(current, HAND_SIZE - _hand(current).size())


## When the draw pile is empty the cleared build piles are shuffled back in.
func _draw() -> int:
	if stock.is_empty() and not completed.is_empty():
		stock.assign(completed)
		completed = []
		_shuffle(stock)
	if stock.is_empty():
		return -1
	return stock.pop_back()


func _discard_piles(id: int) -> Array:
	return discards.get(id, [])


func _can_build(card: int, pile: int) -> bool:
	return card == WILD or card == builds[pile].size() + 1


func _add_plays(actions: Array[Dictionary], card: int, source: Source, slot: int) -> void:
	for pile in BUILD_PILES:
		if _can_build(card, pile):
			actions.append({"t": "play", "card": card, "src": int(source), "slot": slot, "pile": pile})


func _try_play(id: int, action: Dictionary) -> bool:
	var card := int(action.get("card", -1))
	var source := int(action.get("src", -1))
	var slot := int(action.get("slot", 0))
	var pile := int(action.get("pile", -1))
	if pile < 0 or pile >= BUILD_PILES or slot < 0 or slot >= DISCARD_PILES or not _can_build(card, pile):
		return false
	var from: Array
	match source:
		Source.HAND:
			from = _hand(id)
		Source.STOCK:
			from = stocks[id]
		Source.DISCARD:
			from = _discard_piles(id)[slot]
		_:
			return false
	var index := from.rfind(card) if source != Source.HAND else from.find(card)
	if index < 0 or (source != Source.HAND and index != from.size() - 1):
		return false
	from.remove_at(index)
	builds[pile].append(card)
	if builds[pile].size() == HIGHEST:
		completed.append_array(builds[pile])
		builds[pile] = [] as Array[int]
	if source == Source.STOCK and from.is_empty():
		_finish([id])
	elif _hand(id).is_empty():
		_give(id, HAND_SIZE)
	return true


func _try_discard(id: int, action: Dictionary) -> bool:
	var card := int(action.get("card", -1))
	var slot := int(action.get("slot", -1))
	if slot < 0 or slot >= DISCARD_PILES or not _hand(id).has(card):
		return false
	_hand(id).erase(card)
	_discard_piles(id)[slot].append(card)
	_advance()
	return true


func _bot_score(action: Dictionary) -> int:
	if action["t"] == "pass":
		return 0
	if action["t"] == "discard":
		return 0 if int(action["card"]) == WILD else 1
	if int(action["src"]) == Source.STOCK:
		return 5
	return 3 if int(action["card"]) == WILD else 4
