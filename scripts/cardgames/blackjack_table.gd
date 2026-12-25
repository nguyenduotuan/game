class_name BlackjackTable
extends Node2D
## Draws a blackjack snapshot (see BlackjackRound.snapshot): the dealer's hand, every seat with
## its cat, hands, chips, total and result. Presentation only: it holds no rules and sends nothing. New
## cards fly in from the dealer one after another, and the hole card flips when it is revealed.
## Aces glint when they land, a bust shakes the hand, a blackjack sparkles and, once the round is
## paid, each seat shows what it won or lost (confetti for the local player's win).
##
## The mode calls `set_players` once and `show_snapshot` whenever the table changes. Seats are
## spread evenly in a shallow arc, so up to eight fit on the screen.

const SCREEN_CENTER_X := 240.0
const SEAT_AREA_WIDTH := 456.0
const MAX_SEAT_WIDTH := 84.0
const SEAT_TOP := 158.0
const SEAT_ARC := 0.4
const BADGE_OFFSET_Y := 46.0
const NAME_OFFSET_Y := 82.0
const CHIPS_OFFSET_Y := 92.0
const HAND_GAP := 6.0
const CARD_STEP_MAX := 14.0
const CARD_STEP_MIN := 6.0
const DEALER_TOP := 108.0
const DEALER_CARD_STEP := 16.0
const SHOE_POSITION := Vector2(SCREEN_CENTER_X, 96.0)
const DEAL_SECONDS := 0.25
const MOVE_SECONDS := 0.12
const FLIP_SECONDS := 0.08
const DEAL_STAGGER := 0.12
const RESULT_DELAY := 0.5
## A reaction to a new card waits for the card to arrive.
const DEAL_SAFETY_DELAY := 0.45
## The seated cat: the first frame of the sitting row of the cat sheet (32 x 24 cells).
const SEAT_CAT_SCALE := 0.75
const SEAT_CAT_LIFT := 14.0 # the cat sits behind the top of the cards
const MAX_NAME_LENGTH := 9

const COLOR_NAME := Color(0.92, 0.86, 0.72)
const COLOR_LOCAL := Color(0.96, 0.7, 0.3)
const COLOR_TOTAL := Color(0.95, 0.93, 0.85)
const COLOR_DONE := Color(0.7, 0.68, 0.6)
const COLOR_WIN := Color(0.62, 0.9, 0.5)
const COLOR_LOSE := Color(0.95, 0.5, 0.42)
const COLOR_PUSH := Color(0.96, 0.84, 0.45)

## Moods of the dealer cat are set here from the local player's result.
@export var dealer: DealerCat


class SeatView:
	extends RefCounted

	var avatar: DealerCat
	var arrow: Polygon2D
	var name_label: Label
	var badge: Label
	var chips_label: Label
	var cards: Array[Sprite2D] = []
	var busts: int = 0
	var blackjacks: int = 0


var _infos: Dictionary = {}
var _local_id: int = 0
var _seat_views: Dictionary = {}
var _dealer_cards: Array[Sprite2D] = []
var _dealer_badge: Label
var _avatar_layer: Node2D
var _card_layer: Node2D
var _label_layer: Node2D
var _deal_count: int = 0
var _last_phase: int = BlackjackRound.Phase.WAITING
var _last_round: int = 0
var _dealer_bust: bool = false


func _ready() -> void:
	_avatar_layer = Node2D.new()
	_card_layer = Node2D.new()
	_label_layer = Node2D.new()
	for layer in [_avatar_layer, _card_layer, _label_layer]:
		add_child(layer)
	_dealer_badge = _make_label(COLOR_TOTAL)
	_label_layer.add_child(_dealer_badge)


## `infos` maps a player id to {"name": String, "race": CatRace}; `local_id` is highlighted.
func set_players(infos: Dictionary, local_id: int) -> void:
	_infos = infos
	_local_id = local_id


func show_snapshot(snapshot: Dictionary) -> void:
	var order: Array = snapshot.get("order", [])
	var seats: Dictionary = snapshot.get("seats", {})
	var phase := int(snapshot.get("phase", BlackjackRound.Phase.WAITING))
	_deal_count = 0
	_remove_left_seats(order)
	for index in order.size():
		var id := int(order[index])
		var data: Dictionary = seats.get(id, {})
		if not data.is_empty():
			_show_seat(id, data, index, order.size(), phase)
			(_seat_views[id] as SeatView).arrow.visible = int(snapshot.get("to_act", -1)) == id
	_show_dealer(snapshot, phase)
	_set_dealer_mood(seats.get(_local_id, {}), phase)
	var round_number := int(snapshot.get("round", 0))
	if phase == BlackjackRound.Phase.RESULTS and (_last_phase != phase or _last_round != round_number):
		var tween := create_tween()
		tween.tween_interval(RESULT_DELAY)
		tween.tween_callback(_celebrate_results.bind(snapshot))
	_last_phase = phase
	_last_round = round_number


func seat_view(id: int) -> SeatView:
	return _seat_views.get(id)


func _show_seat(id: int, data: Dictionary, index: int, count: int, phase: int) -> void:
	var seat := _seat_views.get(id) as SeatView
	if seat == null:
		seat = _create_seat(id)
		_seat_views[id] = seat
	var seat_width := minf(MAX_SEAT_WIDTH, SEAT_AREA_WIDTH / count)
	var offset := index - (count - 1) / 2.0
	var center_x := SCREEN_CENTER_X + offset * seat_width
	var top := SEAT_TOP + SEAT_ARC * offset * offset
	seat.avatar.position = Vector2(center_x - SEAT_CAT_SCALE * DealerCat.FRAME_SIZE.x / 2.0, top - SEAT_CAT_LIFT)
	seat.arrow.position = Vector2(center_x, top - SEAT_CAT_LIFT - 2.0)
	_place_label(seat.name_label, center_x, top + NAME_OFFSET_Y, seat_width)
	_place_label(seat.badge, center_x, top + BADGE_OFFSET_Y, seat_width)
	_place_label(seat.chips_label, center_x, top + CHIPS_OFFSET_Y, seat_width)
	seat.chips_label.text = "$%d" % int(data.get("chips", 0))
	var hands: Array = data.get("hands", [])
	var cards: Array[int] = []
	var offsets: Array[float] = []
	var step := _seat_card_step(hands, seat_width)
	var x := 0.0
	for hand: Dictionary in hands:
		for card: int in hand["cards"]:
			cards.append(card)
			offsets.append(x)
			x += step
		x += HAND_GAP
	var width := 0.0 if cards.is_empty() else x - HAND_GAP - step + CardArt.CARD_SIZE.x
	_sync_cards(seat.cards, cards, offsets, center_x - width / 2.0, top)
	_show_badge(seat.badge, data, phase)
	_react_to_hands(seat, hands)


## A bust shakes the cards, a blackjack sparkles; each only once per hand.
func _react_to_hands(seat: SeatView, hands: Array) -> void:
	var busts := 0
	var blackjacks := 0
	for hand: Dictionary in hands:
		match int(hand["state"]):
			BlackjackRound.HandState.BUST:
				busts += 1
			BlackjackRound.HandState.BLACKJACK:
				blackjacks += 1
	var delay := DEAL_SAFETY_DELAY
	if busts > seat.busts:
		_shake_cards(seat.cards, delay)
		CardFx.float_text(_label_layer, seat.badge.position + Vector2(seat.badge.size.x / 2.0, -4.0), "BUST!", COLOR_LOSE)
	if blackjacks > seat.blackjacks:
		_sparkle_later(seat.avatar.position + Vector2(0, -20), COLOR_PUSH, 18, delay)
	seat.busts = busts
	seat.blackjacks = blackjacks


func _shake_cards(sprites: Array[Sprite2D], delay: float) -> void:
	for sprite in sprites:
		CardFx.shake(sprite, sprite.get_meta(&"target", sprite.position), delay)


func _sparkle_later(center: Vector2, color: Color, count: int, delay: float) -> void:
	var tween := create_tween()
	tween.tween_interval(delay)
	tween.tween_callback(CardFx.burst.bind(_label_layer, center, color, count, 34.0))


## Once the round is paid: what every seat won or lost, and confetti when the local player won.
func _celebrate_results(snapshot: Dictionary) -> void:
	var seats: Dictionary = snapshot.get("seats", {})
	for id: int in seats:
		var seat := _seat_views.get(id) as SeatView
		if seat == null:
			continue
		var data: Dictionary = seats[id]
		var delta := int(data.get("delta", 0))
		if delta == 0:
			continue
		var center := seat.chips_label.position + Vector2(seat.chips_label.size.x / 2.0, 6.0)
		var color := COLOR_WIN if delta > 0 else COLOR_LOSE
		CardFx.float_text(_label_layer, center, "%+d" % delta, color, 24.0)
		CardFx.pop(seat.chips_label)
		if delta > 0:
			CardFx.burst(_label_layer, seat.avatar.position + Vector2(0, -12), color, 12)
		if id == _local_id and delta > 0:
			CardFx.confetti(_label_layer, SCREEN_CENTER_X * 2.0)


func _seat_card_step(hands: Array, seat_width: float) -> float:
	var count := 0
	for hand: Dictionary in hands:
		count += (hand["cards"] as Array).size()
	if count < 2:
		return CARD_STEP_MAX
	var room := seat_width - CardArt.CARD_SIZE.x - HAND_GAP * (hands.size() - 1)
	return clampf(room / (count - 1), CARD_STEP_MIN, CARD_STEP_MAX)


func _create_seat(id: int) -> SeatView:
	var info: Dictionary = _infos.get(id, {})
	var seat := SeatView.new()
	seat.avatar = DealerCat.make_opponent(Vector2.ZERO, SEAT_CAT_SCALE)
	_avatar_layer.add_child(seat.avatar)
	seat.arrow = CardFx.turn_arrow(_avatar_layer)
	seat.arrow.visible = false
	seat.name_label = _make_label(COLOR_LOCAL if id == _local_id else COLOR_NAME)
	seat.name_label.text = str(info.get("name", "?")).left(MAX_NAME_LENGTH)
	seat.badge = _make_label(COLOR_TOTAL)
	seat.chips_label = _make_label(COLOR_PUSH)
	_label_layer.add_child(seat.name_label)
	_label_layer.add_child(seat.badge)
	_label_layer.add_child(seat.chips_label)
	return seat


func _remove_left_seats(order: Array) -> void:
	for id: int in _seat_views.keys():
		if not order.has(id):
			var seat := _seat_views[id] as SeatView
			for node: Node in [seat.avatar, seat.arrow, seat.name_label, seat.badge, seat.chips_label]:
				node.queue_free()
			for card in seat.cards:
				card.queue_free()
			_seat_views.erase(id)


func _show_dealer(snapshot: Dictionary, phase: int) -> void:
	var hand: Array = snapshot.get("dealer", [])
	var offsets: Array[float] = []
	for i in hand.size():
		offsets.append(DEALER_CARD_STEP * i)
	_sync_cards(_dealer_cards, hand, offsets, SCREEN_CENTER_X - _hand_width(hand.size(), DEALER_CARD_STEP) / 2.0, DEALER_TOP)
	_dealer_badge.visible = not hand.is_empty()
	_dealer_badge.text = str(snapshot.get("dealer_label", snapshot.get("dealer_total", 0)))
	var right_edge := SCREEN_CENTER_X + _hand_width(hand.size(), DEALER_CARD_STEP) / 2.0
	_dealer_badge.position = Vector2(right_edge + 6.0, DEALER_TOP + 14.0)
	var bust := int(snapshot.get("dealer_total", 0)) > 21
	if bust and not _dealer_bust:
		_shake_cards(_dealer_cards, DEAL_SAFETY_DELAY)
		CardFx.float_text(_label_layer, Vector2(right_edge + 6.0, DEALER_TOP + 8.0), "BUST!", COLOR_LOSE)
	_dealer_bust = bust
	_dealer_badge.modulate = COLOR_TOTAL if phase in [BlackjackRound.Phase.INSURANCE, BlackjackRound.Phase.PLAYING] else COLOR_PUSH


func _show_badge(badge: Label, data: Dictionary, phase: int) -> void:
	var hands: Array = data.get("hands", [])
	badge.visible = true
	if data.has("display"):
		badge.text = str(data["display"])
		if phase == BlackjackRound.Phase.RESULTS:
			var delta := int(data.get("delta", 0))
			badge.modulate = COLOR_WIN if delta > 0 else (COLOR_LOSE if delta < 0 else COLOR_PUSH)
		else:
			badge.modulate = COLOR_LOCAL if data["display"] == "TURN" else COLOR_TOTAL
		return
	if hands.is_empty():
		badge.text = "BET %d" % int(data.get("bet", 0))
		badge.modulate = COLOR_DONE if bool(data.get("ready", false)) else COLOR_TOTAL
		return
	var parts: Array[String] = []
	for hand: Dictionary in hands:
		parts.append(_hand_text(hand, phase, hands.size() > 1))
	badge.text = " ".join(parts)
	badge.modulate = COLOR_TOTAL
	if phase == BlackjackRound.Phase.RESULTS:
		var delta := int(data.get("delta", 0))
		badge.modulate = COLOR_WIN if delta > 0 else (COLOR_LOSE if delta < 0 else COLOR_PUSH)
	elif hands.size() == 1:
		match int(hands[0]["state"]):
			BlackjackRound.HandState.BUST:
				badge.modulate = COLOR_LOSE
			BlackjackRound.HandState.BLACKJACK:
				badge.modulate = COLOR_WIN
			BlackjackRound.HandState.STOOD:
				badge.modulate = COLOR_DONE


## The text over a hand: its total while playing, its result once the round is paid. Split hands
## use one letter each so they fit side by side.
func _hand_text(hand: Dictionary, phase: int, short: bool) -> String:
	var state := int(hand["state"])
	var outcome := int(hand["outcome"])
	if phase == BlackjackRound.Phase.RESULTS and outcome != BlackjackRound.NO_OUTCOME:
		match outcome:
			BlackjackRules.Outcome.BLACKJACK:
				return "B" if short else "BJ!"
			BlackjackRules.Outcome.WIN:
				return "W" if short else "WIN"
			BlackjackRules.Outcome.PUSH:
				return "P" if short else "PUSH"
		if state == BlackjackRound.HandState.BUST:
			return "X" if short else "BUST"
		return "L" if short else "LOSE"
	match state:
		BlackjackRound.HandState.BUST:
			return "X" if short else "BUST"
		BlackjackRound.HandState.BLACKJACK:
			return "B" if short else "BJ!"
	return str(int(hand["total"]))


func _set_dealer_mood(local_seat: Dictionary, phase: int) -> void:
	if dealer == null:
		return
	var mood := DealerCat.Mood.IDLE
	if phase == BlackjackRound.Phase.RESULTS and not local_seat.is_empty():
		var delta := int(local_seat.get("delta", 0))
		if delta > 0:
			mood = DealerCat.Mood.SHOCKED
		elif delta < 0:
			mood = DealerCat.Mood.SMUG
	if dealer.frame != mood and not (mood == DealerCat.Mood.IDLE and dealer.frame == DealerCat.Mood.BLINK):
		dealer.set_mood(mood)


## Brings the card sprites in line with `hand`, flying new cards in from the dealer.
func _sync_cards(sprites: Array[Sprite2D], hand: Array, offsets: Array[float], left: float, top: float) -> void:
	var half := Vector2(CardArt.CARD_SIZE) / 2.0
	for i in hand.size():
		var texture := CardArt.texture_for(int(hand[i]))
		var target := Vector2(left + offsets[i], top) + half
		if i >= sprites.size():
			var sprite := Sprite2D.new()
			sprite.texture = texture
			sprite.position = SHOE_POSITION
			_card_layer.add_child(sprite)
			sprites.append(sprite)
			var delay := _deal_count * DEAL_STAGGER
			_deal_count += 1
			sprite.visible = delay <= 0.0
			_move_card(sprite, target, DEAL_SECONDS, delay, _glint.bind(int(hand[i]), target))
			continue
		var sprite := sprites[i]
		if sprite.texture != texture:
			_flip_card(sprite, texture, int(hand[i]), target)
		if sprite.get_meta(&"target", Vector2.INF) != target:
			_move_card(sprite, target, MOVE_SECONDS)
	while sprites.size() > hand.size():
		sprites.pop_back().queue_free()


func _move_card(sprite: Sprite2D, target: Vector2, seconds: float, delay: float = 0.0, on_land: Callable = Callable()) -> void:
	var running := sprite.get_meta(&"move") as Tween if sprite.has_meta(&"move") else null
	if running != null:
		running.kill()
	sprite.set_meta(&"target", target)
	var tween := create_tween()
	if delay > 0.0:
		tween.tween_interval(delay)
		tween.tween_callback(sprite.show)
	tween.tween_property(sprite, "position", target, seconds)
	if on_land.is_valid():
		tween.tween_callback(on_land)
	sprite.set_meta(&"move", tween)


func _flip_card(sprite: Sprite2D, texture: Texture2D, card: int, center: Vector2) -> void:
	var tween := create_tween()
	tween.tween_property(sprite, "scale:x", 0.0, FLIP_SECONDS)
	tween.tween_callback(func() -> void: sprite.texture = texture)
	tween.tween_property(sprite, "scale:x", 1.0, FLIP_SECONDS)
	tween.tween_callback(_glint.bind(card, center))


## A small sparkle on a face-up ace.
func _glint(card: int, center: Vector2) -> void:
	if card != CardDeck.HIDDEN and CardDeck.rank_of(card) == 0:
		CardFx.burst(_label_layer, center, COLOR_PUSH, 8, 20.0)


func _hand_width(count: int, step: float) -> float:
	return 0.0 if count == 0 else CardArt.CARD_SIZE.x + step * (count - 1)


func _make_label(color: Color) -> Label:
	var label := Label.new()
	label.modulate = color
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _place_label(label: Label, center_x: float, top: float, width: float) -> void:
	label.custom_minimum_size.x = width
	label.size.x = width
	label.position = Vector2(center_x - width / 2.0, top)
