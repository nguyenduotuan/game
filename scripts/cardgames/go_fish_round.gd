class_name GoFishRound
extends HandGameRound
## Go Fish on a 52-card deck. On your turn ask one player for a rank you hold: they hand over
## every card of that rank and you ask again. If they have none, "go fish": draw a card, and you
## only keep the turn when it is the rank you asked for. Four of a rank make a book and leave the
## hand. When all thirteen books are made the player with the most wins (a tie shares the win).
## A player who runs out of cards draws five new ones at the start of their turn.
##
## The only action is {"t": "ask", "target": id, "rank": r} (ranks as in CardDeck, Ace = 0).

const BOOK_SIZE := 4
const BOOKS_IN_DECK := 13
const REFILL_SIZE := 5

## Seat id -> the ranks it has booked.
var books: Dictionary = {}
## The latest ask, for the table to show: {"asker", "target", "rank", "got", "fished", "lucky"}.
var last_ask: Dictionary = {}

var _retired_books: int = 0


func legal_actions(id: int) -> Array[Dictionary]:
	var actions: Array[Dictionary] = []
	if phase != Phase.PLAYING or id != current:
		return actions
	var ranks := {}
	for card in _hand(id):
		ranks[CardDeck.rank_of(card)] = true
	for rank: int in ranks:
		for target in order:
			if target != id:
				actions.append({"t": "ask", "target": target, "rank": rank})
	return actions


func apply(id: int, action: Dictionary) -> bool:
	if phase != Phase.PLAYING or id != current or str(action.get("t", "")) != "ask":
		return false
	var target := int(action.get("target", -1))
	var rank := int(action.get("rank", -1))
	if target == id or not order.has(target) or not _ranks_held(id).has(rank):
		return false
	var taken: Array[int] = []
	for card in _hand(target):
		if CardDeck.rank_of(card) == rank:
			taken.append(card)
	last_ask = {"asker": id, "target": target, "rank": rank, "got": taken.size(), "fished": false, "lucky": false}
	if not taken.is_empty():
		for card in taken:
			_hand(target).erase(card)
			_hand(id).append(card)
	else:
		last_ask["fished"] = true
		var card := _draw()
		if card >= 0:
			_hand(id).append(card)
			last_ask["lucky"] = CardDeck.rank_of(card) == rank
	_make_books(id)
	if not _is_over() and not (taken.size() > 0 or last_ask["lucky"]):
		_advance()
	_settle_turn()
	return true


## A bot asks for the rank it holds most of, from a random player who has cards.
func bot_action(id: int) -> Dictionary:
	var actions := legal_actions(id)
	if actions.is_empty():
		return {}
	var best := 0
	var best_rank_actions: Array[Dictionary] = []
	for action in actions:
		var count := _count_rank(id, int(action["rank"]))
		if count > best:
			best = count
			best_rank_actions = []
		if count == best:
			best_rank_actions.append(action)
	var with_cards := best_rank_actions.filter(func(action: Dictionary) -> bool: return not _hand(int(action["target"])).is_empty())
	var pool := with_cards if not with_cards.is_empty() else best_rank_actions
	return pool[_rng.randi_range(0, pool.size() - 1)]


func snapshot_for(id: int) -> Dictionary:
	var snapshot := super.snapshot_for(id)
	snapshot["books"] = books.duplicate(true)
	snapshot["last"] = last_ask.duplicate()
	return snapshot


func _deal() -> void:
	books = {}
	last_ask = {}
	_retired_books = 0
	var hand_size := 7 if order.size() <= 3 else 5
	for _round in hand_size:
		for id in order:
			_give(id, 1)
	for id in order:
		books[id] = [] as Array[int]
		_make_books(id)
	_settle_turn()


func _release_cards(id: int) -> void:
	super._release_cards(id)
	_retired_books += (books[id] as Array).size() if books.has(id) else 0
	books.erase(id)


func _on_turn_changed() -> void:
	_settle_turn()


func _ranks_held(id: int) -> Dictionary:
	var ranks := {}
	for card in _hand(id):
		ranks[CardDeck.rank_of(card)] = true
	return ranks


func _count_rank(id: int, rank: int) -> int:
	var count := 0
	for card in _hand(id):
		if CardDeck.rank_of(card) == rank:
			count += 1
	return count


## Moves every complete set of four in the hand into the player's books.
func _make_books(id: int) -> void:
	for rank in CardDeck.RANKS_PER_SUIT:
		if _count_rank(id, rank) == BOOK_SIZE:
			var hand := _hand(id)
			for suit in 4:
				hand.erase(suit * CardDeck.RANKS_PER_SUIT + rank)
			(books[id] as Array).append(rank)


func _total_books() -> int:
	var total := _retired_books
	for id in books:
		total += (books[id] as Array).size()
	return total


func _is_over() -> bool:
	if phase != Phase.PLAYING:
		return true
	if _total_books() >= BOOKS_IN_DECK:
		return true
	for id in order:
		if not _hand(id).is_empty():
			return false
	return stock.is_empty()


## Makes sure the player to move has cards: an empty hand draws a fresh five, and a player who
## cannot draw is skipped. Ends the game when nothing is left to play for.
func _settle_turn() -> void:
	if phase != Phase.PLAYING:
		return
	if _is_over():
		_finish(_leaders())
		return
	for _seat in order.size():
		if not _hand(current).is_empty():
			return
		_give(current, REFILL_SIZE)
		_make_books(current)
		if not _hand(current).is_empty():
			return
		_advance_without_settling()
	_finish(_leaders())


func _advance_without_settling() -> void:
	var index := order.find(current)
	current = order[posmod(index + direction, order.size())]


## The players with the most books.
func _leaders() -> Array[int]:
	var best := -1
	var leaders: Array[int] = []
	for id in order:
		var count := (books[id] as Array).size()
		if count > best:
			best = count
			leaders = []
		if count == best:
			leaders.append(id)
	return leaders
