class_name CardDeck
extends RefCounted
## A shoe of standard 52-card decks. A card is an int `suit * 13 + rank`: rank 0 is the Ace and
## 12 the King; the suits are spades, hearts, diamonds and clubs (the row order of
## assets/cardgames/cards.png). Shuffling is the only use of randomness, so rules and rounds
## stay deterministic when a test stacks the deck.

const RANKS_PER_SUIT := 13
const CARDS_PER_DECK := 52
## Stands for a face-down card in hands that are sent to other players.
const HIDDEN := -1

var _cards: Array[int] = []
var _decks: int
var _rng := RandomNumberGenerator.new()


func _init(deck_count: int = 1) -> void:
	_decks = maxi(1, deck_count)
	_rng.randomize()
	shuffle()


## A shoe that deals exactly `order`, first card first. For tests.
static func stacked(order: Array[int]) -> CardDeck:
	var deck := CardDeck.new()
	deck._cards.assign(order)
	deck._cards.reverse()
	return deck


static func rank_of(card: int) -> int:
	return card % RANKS_PER_SUIT


@warning_ignore("integer_division")
static func suit_of(card: int) -> int:
	return card / RANKS_PER_SUIT


func remaining() -> int:
	return _cards.size()


## Refills the shoe with every card of every deck and shuffles it.
func shuffle() -> void:
	_cards.clear()
	for _deck in _decks:
		for card in CARDS_PER_DECK:
			_cards.append(card)
	for i in range(_cards.size() - 1, 0, -1):
		var j := _rng.randi_range(0, i)
		var swap := _cards[i]
		_cards[i] = _cards[j]
		_cards[j] = swap


## The next card. An empty shoe is refilled first, so a draw always succeeds.
func draw() -> int:
	if _cards.is_empty():
		shuffle()
	return _cards.pop_back()
