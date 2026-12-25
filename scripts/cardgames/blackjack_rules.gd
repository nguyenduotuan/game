class_name BlackjackRules
extends RefCounted
## Blackjack arithmetic and comparisons, with no state. Hands are arrays of card ints (see
## CardDeck); face-down cards (CardDeck.HIDDEN) are never passed in.

enum Outcome { LOSE, PUSH, WIN, BLACKJACK }

const TARGET := 21
const DEALER_STANDS_ON := 17
const ACE_RANK := 0


## The best total: aces count 11 while that does not bust the hand, otherwise 1.
static func total(hand: Array) -> int:
	var sum := _hard_total(hand)
	return sum + 10 if _has_ace(hand) and sum + 10 <= TARGET else sum


## True when an ace is currently counted as 11.
static func is_soft(hand: Array) -> bool:
	return _has_ace(hand) and _hard_total(hand) + 10 <= TARGET


static func is_bust(hand: Array) -> bool:
	return total(hand) > TARGET


static func is_blackjack(hand: Array) -> bool:
	return hand.size() == 2 and total(hand) == TARGET


## The dealer draws below 17 and stands on every 17, soft ones included.
static func dealer_must_hit(hand: Array) -> bool:
	return total(hand) < DEALER_STANDS_ON


## Two cards of the same value (a ten and a king pair up) may be split into two hands.
static func can_split(hand: Array) -> bool:
	return hand.size() == 2 and card_value(hand[0]) == card_value(hand[1])


## Aces are 1 here (see `total` for the soft ace); every face card is 10.
static func card_value(card: int) -> int:
	return mini(CardDeck.rank_of(card) + 1, 10)


## How a player's finished hand fares against the dealer's finished hand. A 21 made on a split
## hand (`natural` is false) is an ordinary 21, not a blackjack.
static func outcome(player: Array, dealer: Array, natural: bool = true) -> Outcome:
	if is_bust(player):
		return Outcome.LOSE
	if natural and is_blackjack(player):
		return Outcome.PUSH if is_blackjack(dealer) else Outcome.BLACKJACK
	if is_blackjack(dealer):
		return Outcome.LOSE
	if is_bust(dealer) or total(player) > total(dealer):
		return Outcome.WIN
	return Outcome.PUSH if total(player) == total(dealer) else Outcome.LOSE


## The total with every ace counted as 1.
static func _hard_total(hand: Array) -> int:
	var sum := 0
	for card: int in hand:
		sum += card_value(card)
	return sum


static func _has_ace(hand: Array) -> bool:
	for card: int in hand:
		if CardDeck.rank_of(card) == ACE_RANK:
			return true
	return false
