class_name DiscardGameRound
extends HandGameRound
## The shared part of the games played by matching a card onto a discard pile (Mau Mau, Uno): the
## first player to empty their hand wins the round.
##
## Actions: {"t": "play", "card": c} (a game may add keys, e.g. a chosen colour), {"t": "draw"}
## and {"t": "pass"}. Drawing takes one card (or a pending penalty); when that card can be played
## the player may play it right away, otherwise the turn passes by itself. `pass` keeps the card.

## The card drawn this turn, which is then the only card the player may play; -1 otherwise.
var drawn_card: int = -1

## Cards that always stay in the stock after dealing.
const RESERVED_CARDS := 12


## True when `card` may go on the discard pile now.
func can_play(_card: int) -> bool:
	return false


func legal_actions(id: int) -> Array[Dictionary]:
	var actions: Array[Dictionary] = []
	if phase != Phase.PLAYING or id != current:
		return actions
	var seen := {}
	for card in _hand(id):
		if seen.has(card) or (drawn_card >= 0 and card != drawn_card):
			continue
		seen[card] = true
		if can_play(card):
			actions.append_array(_play_actions(card))
	actions.append({"t": "pass"} if drawn_card >= 0 else {"t": "draw"})
	return actions


func apply(id: int, action: Dictionary) -> bool:
	if phase != Phase.PLAYING or id != current:
		return false
	match str(action.get("t", "")):
		"play":
			return _try_play(id, action)
		"draw":
			return _try_draw(id)
		"pass":
			if drawn_card < 0:
				return false
			_advance()
			return true
	return false


func snapshot_for(id: int) -> Dictionary:
	var snapshot := super.snapshot_for(id)
	var playable: Array[int] = []
	for action in legal_actions(id):
		if action["t"] == "play" and not playable.has(int(action["card"])):
			playable.append(int(action["card"]))
	snapshot["top"] = discard.back() if not discard.is_empty() else -1
	snapshot["playable"] = playable
	snapshot["can_pass"] = id == current and drawn_card >= 0
	return snapshot


# ---------------------------------------------------------------- for the games

## The plays a card offers; a game with wild cards returns one per choice.
func _play_actions(card: int) -> Array[Dictionary]:
	return [{"t": "play", "card": card}]


## Applies the card's effect and returns how many seats the turn moves on, or -1 when `action`
## is not valid for this card (nothing may have changed then).
func _resolve_play(_id: int, _card: int, _action: Dictionary) -> int:
	return 1


## A draw that is a penalty: returns the number of cards to take (and clears it), or 0.
func _take_penalty() -> int:
	return 0


## True when `card` is fine to start the discard pile with.
func _is_starter(_card: int) -> bool:
	return true


## Deals `default_size` cards each, or the host's `option`, never more than the deck can carry.
@warning_ignore("integer_division")
func _deal_hands(default_size: int) -> void:
	var hand_size := default_size
	if option > 0:
		hand_size = mini(option, (stock.size() - RESERVED_CARDS) / order.size())
	for _round in hand_size:
		for id in order:
			_give(id, 1)
	drawn_card = -1
	# A card that would act at once cannot start the pile: it goes to the bottom of the stock.
	for _attempt in stock.size():
		var starter := _draw()
		if _is_starter(starter):
			discard = [starter]
			break
		stock.insert(0, starter)


func _on_turn_changed() -> void:
	drawn_card = -1


func _try_play(id: int, action: Dictionary) -> bool:
	var card := int(action.get("card", -1))
	if not _hand(id).has(card) or (drawn_card >= 0 and card != drawn_card) or not can_play(card):
		return false
	var steps := _resolve_play(id, card, action)
	if steps < 0:
		return false
	_hand(id).erase(card)
	discard.append(card)
	if _hand(id).is_empty():
		_finish([id])
	else:
		_advance(steps)
	return true


func _try_draw(id: int) -> bool:
	if drawn_card >= 0:
		return false
	var penalty := _take_penalty()
	if penalty > 0:
		_give(id, penalty)
		_advance()
		return true
	var card := _draw()
	if card < 0:
		_advance()
		return true
	_hand(id).append(card)
	if can_play(card):
		drawn_card = card
	else:
		_advance()
	return true
