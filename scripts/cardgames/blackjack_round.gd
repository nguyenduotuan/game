class_name BlackjackRound
extends RefCounted
## The state and flow of a blackjack table: who sits where, the shoe, every hand, the chips and
## the running win/loss tally. It is the single source of truth and lives only on the host (or in
## a solo game); other players render the `snapshot()` they are sent. It knows nothing about
## scenes, timers or networking, so the mode decides when to open betting and when the dealer draws.
##
## A round runs: BETTING (everyone sets a bet and confirms) -> deal -> INSURANCE (only when the
## dealer shows an ace) -> PLAYING (players act at the same time: hit, stand, double down or
## split) -> DEALER (reveals the hole card and draws to 17) -> RESULTS (hands are paid).
## Blackjack pays 3:2, insurance 2:1. `timeout()` moves a stalled phase on.

enum Phase { WAITING, BETTING, INSURANCE, PLAYING, DEALER, RESULTS }
enum HandState { ACTIVE, STOOD, BUST, BLACKJACK }

const DECKS := 2
## A new round starts with a freshly shuffled shoe when fewer cards than this are left.
const DEFAULT_RESHUFFLE_BELOW := 52
const NO_OUTCOME := -1
## Chips every player starts with; a player who cannot cover the minimum bet is given a new purse.
const STARTING_CHIPS := 200
const MIN_BET := 10
const MAX_BET := 100
const BET_STEP := 10
const MAX_HANDS := 4


class Hand:
	extends RefCounted

	var cards: Array[int] = []
	var bet: int = 0
	var state: HandState = HandState.ACTIVE
	var outcome: int = NO_OUTCOME
	## False for a hand made by splitting: its 21 is not a blackjack.
	var natural: bool = true


class Seat:
	extends RefCounted

	var hands: Array[Hand] = []
	var chips: int = STARTING_CHIPS
	var bet: int = MIN_BET
	var insurance: int = 0
	## The bet is confirmed (BETTING) or the insurance question is answered (INSURANCE).
	var ready: bool = false
	var chips_at_start: int = STARTING_CHIPS
	var wins: int = 0
	var losses: int = 0
	var pushes: int = 0


var phase: Phase = Phase.WAITING
var round_number: int = 0
var dealer: Array[int] = []
var deck: CardDeck = CardDeck.new(DECKS)
var reshuffle_below: int = DEFAULT_RESHUFFLE_BELOW
## Seat id -> Seat. Ids are player ids (see NetSession); a solo game uses a single seat.
var seats: Dictionary = {}


func add_seat(id: int) -> void:
	if not seats.has(id):
		seats[id] = Seat.new()


## A player leaves. The round carries on without them.
func remove_seat(id: int) -> void:
	seats.erase(id)
	_advance()


func seat_ids() -> Array[int]:
	var ids: Array[int] = []
	for id: int in seats:
		ids.append(id)
	ids.sort()
	return ids


## Clears the table and lets everyone bet. Returns false when nobody sits at the table.
func open_betting() -> bool:
	if seats.is_empty():
		return false
	round_number += 1
	dealer = []
	for id: int in seat_ids():
		var seat := seats[id] as Seat
		seat.hands = []
		seat.insurance = 0
		seat.ready = false
		if seat.chips < MIN_BET:
			seat.chips = STARTING_CHIPS
		seat.chips_at_start = seat.chips
		seat.bet = clampi(seat.bet, MIN_BET, _max_bet(seat))
	phase = Phase.BETTING
	return true


## Raises or lowers the bet by `steps` BET_STEPs. Returns false when nothing changed.
func adjust_bet(id: int, steps: int) -> bool:
	if phase != Phase.BETTING or not seats.has(id) or (seats[id] as Seat).ready:
		return false
	var seat := seats[id] as Seat
	var bet := clampi(seat.bet + steps * BET_STEP, MIN_BET, _max_bet(seat))
	if bet == seat.bet:
		return false
	seat.bet = bet
	return true


## Locks in the bet. The cards are dealt once every seat has confirmed.
func confirm_bet(id: int) -> bool:
	if phase != Phase.BETTING or not seats.has(id) or (seats[id] as Seat).ready:
		return false
	(seats[id] as Seat).ready = true
	_advance()
	return true


## Answers the insurance offer: half the bet, paid 2:1 when the dealer has a blackjack.
func insure(id: int, take: bool) -> bool:
	if phase != Phase.INSURANCE or not seats.has(id) or (seats[id] as Seat).ready:
		return false
	var seat := seats[id] as Seat
	var cost := _insurance_cost(seat)
	if take:
		if seat.chips < cost:
			return false
		seat.chips -= cost
		seat.insurance = cost
	seat.ready = true
	_advance()
	return true


func can_act(id: int) -> bool:
	return phase == Phase.PLAYING and active_hand(id) != null


## The hand a seat is playing: its first hand that is still active.
func active_hand(id: int) -> Hand:
	if not seats.has(id):
		return null
	for hand in (seats[id] as Seat).hands:
		if hand.state == HandState.ACTIVE:
			return hand
	return null


func can_double(id: int) -> bool:
	var hand := active_hand(id) if phase == Phase.PLAYING else null
	return hand != null and hand.cards.size() == 2 and (seats[id] as Seat).chips >= hand.bet


func can_split(id: int) -> bool:
	var hand := active_hand(id) if phase == Phase.PLAYING else null
	return hand != null and BlackjackRules.can_split(hand.cards) \
			and (seats[id] as Seat).hands.size() < MAX_HANDS and (seats[id] as Seat).chips >= hand.bet


## Draws a card for the seat's active hand. Returns false when the seat cannot act.
func hit(id: int) -> bool:
	if not can_act(id):
		return false
	var hand := active_hand(id)
	hand.cards.append(deck.draw())
	_settle_hand_state(hand)
	_advance()
	return true


func stand(id: int) -> bool:
	if not can_act(id):
		return false
	active_hand(id).state = HandState.STOOD
	_advance()
	return true


## Doubles the bet, draws exactly one card and stands.
func double_down(id: int) -> bool:
	if not can_double(id):
		return false
	var seat := seats[id] as Seat
	var hand := active_hand(id)
	seat.chips -= hand.bet
	hand.bet *= 2
	hand.cards.append(deck.draw())
	hand.state = HandState.BUST if BlackjackRules.is_bust(hand.cards) else HandState.STOOD
	_advance()
	return true


## Splits a pair into two hands with the same bet, each getting a second card. Split aces get one
## card each and stand.
func split(id: int) -> bool:
	if not can_split(id):
		return false
	var seat := seats[id] as Seat
	var hand := active_hand(id)
	seat.chips -= hand.bet
	var other := Hand.new()
	other.bet = hand.bet
	other.natural = false
	other.cards.append(hand.cards.pop_back())
	hand.natural = false
	seat.hands.insert(seat.hands.find(hand) + 1, other)
	var aces := CardDeck.rank_of(hand.cards[0]) == BlackjackRules.ACE_RANK
	for each in [hand, other]:
		each.cards.append(deck.draw())
		if aces:
			each.state = HandState.STOOD
		else:
			_settle_hand_state(each)
	_advance()
	return true


## Moves a stalled phase on: unconfirmed bets are confirmed as they are, an unanswered insurance
## offer is declined and everyone still deciding stands.
func timeout() -> void:
	match phase:
		Phase.BETTING, Phase.INSURANCE:
			for seat: Seat in seats.values():
				seat.ready = true
		Phase.PLAYING:
			for seat: Seat in seats.values():
				for hand in seat.hands:
					if hand.state == HandState.ACTIVE:
						hand.state = HandState.STOOD
	_advance()


## One step of the dealer's turn: draws a card and returns true, or, when the dealer is done,
## pays every hand, moves to RESULTS and returns false.
func dealer_step() -> bool:
	if phase != Phase.DEALER:
		return false
	if _dealer_needs_card():
		dealer.append(deck.draw())
		return true
	_settle()
	return false


## What every player may see: the dealer's second card stays face down until the dealer plays.
func snapshot() -> Dictionary:
	var shown_dealer: Array[int] = dealer.duplicate()
	if phase in [Phase.INSURANCE, Phase.PLAYING] and shown_dealer.size() > 1:
		shown_dealer[1] = CardDeck.HIDDEN
	var visible_cards: Array = shown_dealer.filter(func(card: int) -> bool: return card != CardDeck.HIDDEN)
	var seat_data := {}
	for id: int in seats:
		var seat := seats[id] as Seat
		var hands: Array[Dictionary] = []
		for hand in seat.hands:
			hands.append({
				"cards": hand.cards.duplicate(),
				"total": BlackjackRules.total(hand.cards),
				"soft": BlackjackRules.is_soft(hand.cards),
				"state": int(hand.state),
				"outcome": hand.outcome,
				"bet": hand.bet,
			})
		seat_data[id] = {
			"hands": hands,
			"chips": seat.chips,
			"bet": seat.bet,
			"insurance": seat.insurance,
			"ready": seat.ready,
			"delta": seat.chips - seat.chips_at_start,
			"can_double": can_double(id),
			"can_split": can_split(id),
			"wins": seat.wins,
			"losses": seat.losses,
			"pushes": seat.pushes,
		}
	return {
		"phase": int(phase),
		"round": round_number,
		"order": seat_ids(),
		"dealer": shown_dealer,
		"dealer_total": BlackjackRules.total(visible_cards),
		"seats": seat_data,
	}


@warning_ignore("integer_division")
func _max_bet(seat: Seat) -> int:
	return maxi(MIN_BET, mini(MAX_BET, seat.chips / BET_STEP * BET_STEP))


@warning_ignore("integer_division")
func _insurance_cost(seat: Seat) -> int:
	return seat.bet / 2


func _settle_hand_state(hand: Hand) -> void:
	if BlackjackRules.is_bust(hand.cards):
		hand.state = HandState.BUST
	elif BlackjackRules.total(hand.cards) == BlackjackRules.TARGET:
		hand.state = HandState.STOOD


## Moves to the next phase once the current one has nothing left to wait for.
func _advance() -> void:
	if seats.is_empty():
		return
	match phase:
		Phase.BETTING:
			if _everyone_ready():
				_deal()
		Phase.INSURANCE:
			if _everyone_ready():
				_resolve_insurance()
		Phase.PLAYING:
			if not _any_hand_active():
				phase = Phase.DEALER


func _everyone_ready() -> bool:
	for seat: Seat in seats.values():
		if not seat.ready:
			return false
	return true


func _any_hand_active() -> bool:
	for seat: Seat in seats.values():
		for hand in seat.hands:
			if hand.state == HandState.ACTIVE:
				return true
	return false


## Takes the bets and deals two cards to every seat and two to the dealer.
func _deal() -> void:
	if deck.remaining() < reshuffle_below:
		deck.shuffle()
	for id: int in seat_ids():
		var seat := seats[id] as Seat
		seat.chips -= seat.bet
		var hand := Hand.new()
		hand.bet = seat.bet
		seat.hands = [hand]
		seat.ready = false
	for _deal_pass in 2:
		for id: int in seat_ids():
			(seats[id] as Seat).hands[0].cards.append(deck.draw())
		dealer.append(deck.draw())
	for id: int in seat_ids():
		var hand: Hand = (seats[id] as Seat).hands[0]
		if BlackjackRules.is_blackjack(hand.cards):
			hand.state = HandState.BLACKJACK
	if CardDeck.rank_of(dealer[0]) == BlackjackRules.ACE_RANK:
		phase = Phase.INSURANCE
		# A player who cannot pay for insurance is not asked.
		for seat: Seat in seats.values():
			seat.ready = seat.chips < _insurance_cost(seat)
		if _everyone_ready():
			_resolve_insurance()
	else:
		_begin_play()


func _resolve_insurance() -> void:
	if BlackjackRules.is_blackjack(dealer):
		for seat: Seat in seats.values():
			seat.chips += seat.insurance * 3
	_begin_play()


func _begin_play() -> void:
	phase = Phase.PLAYING
	# A dealer blackjack ends the round at once: nobody can still improve their hand.
	if BlackjackRules.is_blackjack(dealer):
		for seat: Seat in seats.values():
			for hand in seat.hands:
				if hand.state == HandState.ACTIVE:
					hand.state = HandState.STOOD
	_advance()


func _dealer_needs_card() -> bool:
	if not BlackjackRules.dealer_must_hit(dealer):
		return false
	# The dealer only draws when somebody is still in the running against them.
	for seat: Seat in seats.values():
		for hand in seat.hands:
			if hand.state == HandState.STOOD:
				return true
	return false


@warning_ignore("integer_division")
func _settle() -> void:
	for seat: Seat in seats.values():
		for hand in seat.hands:
			hand.outcome = int(BlackjackRules.outcome(hand.cards, dealer, hand.natural))
			match hand.outcome:
				BlackjackRules.Outcome.BLACKJACK:
					seat.chips += hand.bet * 5 / 2
					seat.wins += 1
				BlackjackRules.Outcome.WIN:
					seat.chips += hand.bet * 2
					seat.wins += 1
				BlackjackRules.Outcome.PUSH:
					seat.chips += hand.bet
					seat.pushes += 1
				_:
					seat.losses += 1
	phase = Phase.RESULTS
