class_name UnoRound
extends DiscardGameRound
## Uno with the 108-card deck. A card is an int: `colour * 13 + value` for the four colours
## (value 0-9 are the numbers, 10 Skip, 11 Reverse, 12 Draw Two), `WILD` or `WILD_FOUR`. Play a
## card of the active colour or the same value; wilds go on anything and choose the colour.
## Skip passes over the next player, Reverse flips the direction (and acts as Skip for two
## players), Draw Two and Wild Draw Four make the next player draw and lose their turn.
## There is no stacking of penalties and no "Uno!" call.
##
## A wild is played as {"t": "play", "card": c, "color": k}.

const COLORS := 4
const VALUES_PER_COLOR := 13
const SKIP := 10
const REVERSE := 11
const DRAW_TWO := 12
const WILD := 52
const WILD_FOUR := 53
const HAND_SIZE := 7

## The colour the next card must match.
var color: int = 0


## The colour of a coloured card, or -1 for a wild.
@warning_ignore("integer_division")
static func color_of(card: int) -> int:
	return -1 if card >= WILD else card / VALUES_PER_COLOR


static func value_of(card: int) -> int:
	return -1 if card >= WILD else card % VALUES_PER_COLOR


func can_play(card: int) -> bool:
	if card >= WILD or discard.is_empty():
		return true
	var top := discard.back() as int
	return color_of(card) == color or (top < WILD and value_of(card) == value_of(top))


func snapshot_for(id: int) -> Dictionary:
	var snapshot := super.snapshot_for(id)
	snapshot["color"] = color
	return snapshot


func _build_stock() -> Array[int]:
	var cards: Array[int] = []
	for c in COLORS:
		cards.append(c * VALUES_PER_COLOR)
		for value in range(1, VALUES_PER_COLOR):
			cards.append(c * VALUES_PER_COLOR + value)
			cards.append(c * VALUES_PER_COLOR + value)
	for _copy in 4:
		cards.append(WILD)
		cards.append(WILD_FOUR)
	return cards


func _deal() -> void:
	_deal_hands(HAND_SIZE)
	color = color_of(discard[0]) if not discard.is_empty() else 0


func _is_starter(card: int) -> bool:
	return card < WILD and value_of(card) < SKIP


func _play_actions(card: int) -> Array[Dictionary]:
	if card < WILD:
		return super._play_actions(card)
	var plays: Array[Dictionary] = []
	for c in COLORS:
		plays.append({"t": "play", "card": card, "color": c})
	return plays


func _resolve_play(_id: int, card: int, action: Dictionary) -> int:
	var chosen := int(action.get("color", -1))
	if card >= WILD and (chosen < 0 or chosen >= COLORS):
		return -1
	color = chosen if card >= WILD else color_of(card)
	var victim := order[posmod(order.find(current) + direction, order.size())]
	if card == WILD_FOUR:
		_give(victim, 4)
		return 2
	match value_of(card):
		SKIP:
			return 2
		REVERSE:
			direction = -direction
			return 2 if order.size() == 2 else 1
		DRAW_TWO:
			_give(victim, 2)
			return 2
	return 1
