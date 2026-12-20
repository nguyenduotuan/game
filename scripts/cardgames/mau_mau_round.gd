class_name MauMauRound
extends DiscardGameRound
## Mau Mau on a 52-card deck: play a card of the same suit or rank as the top of the pile.
## A 7 makes the next player draw two (sevens stack, so the penalty grows), an 8 skips the next
## player and a jack may be played on anything and wishes for a suit. Cards use the CardDeck
## encoding (`suit * 13 + rank`, Ace = rank 0).
##
## A play is {"t": "play", "card": c} plus {"suit": s} for a jack.

const HAND_SIZE := 5
const SEVEN := 6
const EIGHT := 7
const JACK := 10
const SUITS := 4

## Cards the next player has to draw because of sevens.
var pending_draw: int = 0
## The suit wished for with a jack, or -1.
var wish_suit: int = -1


func can_play(card: int) -> bool:
	var rank := CardDeck.rank_of(card)
	if pending_draw > 0:
		return rank == SEVEN
	if rank == JACK or discard.is_empty():
		return true
	var top := discard.back() as int
	if wish_suit >= 0:
		return CardDeck.suit_of(card) == wish_suit
	return CardDeck.suit_of(card) == CardDeck.suit_of(top) or rank == CardDeck.rank_of(top)


func snapshot_for(id: int) -> Dictionary:
	var snapshot := super.snapshot_for(id)
	snapshot["wish"] = wish_suit
	snapshot["pending"] = pending_draw
	return snapshot


func _deal() -> void:
	pending_draw = 0
	wish_suit = -1
	_deal_hands(HAND_SIZE)


func _is_starter(card: int) -> bool:
	return CardDeck.rank_of(card) not in [SEVEN, EIGHT, JACK]


func _play_actions(card: int) -> Array[Dictionary]:
	if CardDeck.rank_of(card) != JACK:
		return super._play_actions(card)
	var plays: Array[Dictionary] = []
	for suit in SUITS:
		plays.append({"t": "play", "card": card, "suit": suit})
	return plays


func _resolve_play(_id: int, card: int, action: Dictionary) -> int:
	var rank := CardDeck.rank_of(card)
	var suit := int(action.get("suit", -1))
	if rank == JACK and (suit < 0 or suit >= SUITS):
		return -1
	wish_suit = suit if rank == JACK else -1
	if rank == SEVEN:
		pending_draw += 2
	return 2 if rank == EIGHT else 1


func _take_penalty() -> int:
	var penalty := pending_draw
	pending_draw = 0
	return penalty
