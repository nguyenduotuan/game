class_name BlindAuctionTable
extends Control
## Draws a Blind Auction snapshot (see BlindAuctionRound.snapshot_for): the opponent's remaining
## bids on top, the prize pool in the middle with both bids beside it, the scoreboard with the
## collected prizes, and the local bidding hand along the bottom. Presentation only: a click on
## a bid card emits `bid_chosen`; the flip of the bids is a tween with no rules or network in it.

signal bid_chosen(card: int)
signal bid_confirmed

const CARD := Vector2(CardArt.CARD_SIZE)
const MINI := 0.4
const HAND_TOP := 222.0
const POOL_TOP := 120.0
const BID_TOP := 120.0
const OPPONENT_TOP := 28.0
const COLOR_TEXT := Color(0.92, 0.86, 0.72)
const COLOR_WIN := Color(0.7, 1.0, 0.6)
const DIMMED := Color(0.55, 0.55, 0.55)
const FLIP_SECONDS := 0.18
const FLY_DELAY := 1.0
const FLY_SECONDS := 0.45

var names: Dictionary = {}
var local_id: int = 0

var _snapshot: Dictionary = {}
var _last_reveal: int = 0
var _last_pool_size: int = 0
var _last_round: int = 0
## The reveal whose prizes have already flown to the winner.
var _taken_reveal: int = 0
var _opponent_cat: DealerCat
var _pool_label: Label
var _end_label: Label
var _confirm_button: Button
var _score_labels: Dictionary = {}
var _layers: Dictionary = {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for layer_name in ["opp_hand", "collected", "pool", "bids", "hand"]:
		var layer := Control.new()
		layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(layer)
		_layers[layer_name] = layer
	_pool_label = _label(Vector2(120, 100), 240, HORIZONTAL_ALIGNMENT_CENTER)
	_end_label = _label(Vector2(90, 176), 300, HORIZONTAL_ALIGNMENT_CENTER)
	_end_label.add_theme_color_override(&"font_color", Color(0.96, 0.7, 0.3))
	_confirm_button = Button.new()
	_confirm_button.text = "Confirm bid"
	_confirm_button.position = Vector2(190, 194)
	_confirm_button.size = Vector2(100, 22)
	_confirm_button.pressed.connect(bid_confirmed.emit)
	add_child(_confirm_button)
	_opponent_cat = DealerCat.make_opponent(Vector2(212, 50), 1.0)
	add_child(_opponent_cat)
	move_child(_opponent_cat, 0)
	_score_labels[0] = _label(Vector2(6, 80), 150, HORIZONTAL_ALIGNMENT_LEFT)
	_score_labels[1] = _label(Vector2(6, 192), 150, HORIZONTAL_ALIGNMENT_LEFT)


func show_snapshot(snapshot: Dictionary) -> void:
	_snapshot = snapshot
	if int(snapshot.get("round", 0)) == 0:
		return
	var ids: Array = snapshot["ids"]
	var me := local_id if ids.has(local_id) else int(ids[0])
	var opponent := int(ids[1]) if int(ids[0]) == me else int(ids[0])
	var phase := int(snapshot["phase"])
	var bidding := phase == BlindAuctionRound.Phase.BIDDING
	var reveal: Dictionary = snapshot.get("reveal", {})
	var new_reveal := int(reveal.get("n", 0)) != _last_reveal
	var new_game := int(snapshot["round"]) != _last_round
	_last_round = int(snapshot["round"])
	if new_game:
		_last_reveal = 0
		new_reveal = false
	if new_game:
		_taken_reveal = 0
	_draw_hands(snapshot, me, opponent, bidding)
	var mine_open := bidding and me == local_id and not bool(snapshot["committed"].get(me, false))
	_confirm_button.visible = bidding and me == local_id
	_confirm_button.disabled = not mine_open or int(snapshot["my_bid"]) < 0
	_confirm_button.text = "Confirm bid" if mine_open else "Locked in"
	_draw_scores(snapshot, me, opponent)
	_draw_pool(snapshot, reveal, bidding)
	_draw_bids(snapshot, reveal, me, opponent, bidding, new_reveal)
	if new_reveal:
		_last_reveal = int(reveal["n"])
		if int(reveal["winner"]) != 0:
			_fly_prizes_later(int(reveal["n"]), int(reveal["winner"]))
	_end_label.text = _end_text(snapshot, me) if phase == BlindAuctionRound.Phase.OVER else ""


func _draw_hands(snapshot: Dictionary, me: int, opponent: int, bidding: bool) -> void:
	var hands: Dictionary = snapshot["hands"]
	var theirs := _layers["opp_hand"] as Control
	_clear(theirs)
	var opponent_hand: Array = hands.get(opponent, [])
	var held: Array[Texture2D] = []
	for card_id: int in opponent_hand:
		held.append(CardArt.texture_for(card_id))
	_opponent_cat.hold_cards(held)
	_label(Vector2(274, 84), 60, HORIZONTAL_ALIGNMENT_LEFT, theirs).text = "x%d" % opponent_hand.size()
	var mine := _layers["hand"] as Control
	_clear(mine)
	var my_hand: Array = hands.get(me, [])
	var can_bid := bidding and me == local_id and not bool(snapshot["committed"].get(me, false))
	for i in my_hand.size():
		var button := TextureButton.new()
		button.texture_normal = CardArt.texture_for(int(my_hand[i]))
		button.custom_minimum_size = CARD
		button.size = CARD
		var chosen := int(my_hand[i]) == int(snapshot["my_bid"]) and bidding
		button.position = Vector2(240.0 - my_hand.size() * 17.0 + i * 34.0, HAND_TOP - (8.0 if chosen else 0.0))
		button.modulate = Color.WHITE if can_bid else DIMMED
		button.disabled = not can_bid
		button.tooltip_text = "Bid %d" % BlindAuctionRound.value_of(int(my_hand[i]))
		button.pressed.connect(bid_chosen.emit.bind(int(my_hand[i])))
		mine.add_child(button)
		if int(my_hand[i]) != CardDeck.HIDDEN:
			var value := _label(Vector2(0, 0), 32, HORIZONTAL_ALIGNMENT_CENTER, button)
			value.position = Vector2(0, -12)
			value.text = str(BlindAuctionRound.value_of(int(my_hand[i])))


func _draw_scores(snapshot: Dictionary, me: int, opponent: int) -> void:
	var collected := _layers["collected"] as Control
	_clear(collected)
	var scores: Dictionary = snapshot["scores"]
	var rows := [[opponent, 0, 98.0], [me, 1, 208.0]]
	for row in rows:
		var id: int = row[0]
		var cards: Array = snapshot["collected"].get(id, [])
		cards = cards.slice(0, cards.size() - _held_back(snapshot, id))
		var label := _score_labels[row[1]] as Label
		var points := int(scores.get(id, -1))
		label.text = "%s  %s pts" % [str(names.get(id, "?")).left(8), str(points) if points >= 0 else "?"]
		label.position.y = float(row[2]) - 18.0
		for i in cards.size():
			var mini := _card_rect(int(cards[i]))
			mini.scale = Vector2(MINI, MINI)
			mini.position = Vector2(6.0 + i * 8.0, float(row[2]) - 2.0)
			collected.add_child(mini)


## How many of a winner's cards are still sitting in the pool, waiting to fly over.
func _held_back(snapshot: Dictionary, id: int) -> int:
	var reveal: Dictionary = snapshot.get("reveal", {})
	if int(snapshot["phase"]) != BlindAuctionRound.Phase.REVEAL or int(reveal.get("winner", 0)) != id:
		return 0
	return 0 if int(reveal["n"]) == _taken_reveal else reveal["prizes"].size()


func _fly_prizes_later(reveal_n: int, winner: int) -> void:
	var tween := create_tween()
	tween.tween_interval(FLY_DELAY)
	tween.tween_callback(_fly_prizes.bind(reveal_n, winner))


## The won prizes shrink and slide from the pool into the winner's collection.
func _fly_prizes(reveal_n: int, winner: int) -> void:
	if int(_snapshot.get("reveal", {}).get("n", 0)) != reveal_n:
		return
	var ids: Array = _snapshot["ids"]
	var me := local_id if ids.has(local_id) else int(ids[0])
	var row_y := 208.0 if winner == me else 98.0
	var count: int = _snapshot["collected"][winner].size()
	var cards: Array[Node] = (_layers["pool"] as Control).get_children()
	var first: int = count - cards.size()
	for i in cards.size():
		var card := cards[i] as Control
		var tween := card.create_tween().set_parallel(true)
		var delay: float = i * 0.06
		tween.tween_property(card, "position", Vector2(6.0 + (first + i) * 8.0, row_y - 2.0), FLY_SECONDS).set_delay(delay).set_trans(Tween.TRANS_CUBIC)
		tween.tween_property(card, "scale", Vector2(MINI, MINI), FLY_SECONDS).set_delay(delay)
	var done := create_tween()
	done.tween_interval(FLY_SECONDS + cards.size() * 0.06)
	done.tween_callback(func() -> void:
		if int(_snapshot.get("reveal", {}).get("n", 0)) == reveal_n:
			_taken_reveal = reveal_n
			show_snapshot(_snapshot))


func _draw_pool(snapshot: Dictionary, reveal: Dictionary, bidding: bool) -> void:
	var pool_layer := _layers["pool"] as Control
	_clear(pool_layer)
	var pool: Array = snapshot["pool"] if bidding else reveal.get("prizes", snapshot["pool"])
	if not bidding and int(reveal.get("n", 0)) == _taken_reveal:
		pool = []
	var ties := int(snapshot["ties"])
	var value := int(snapshot["pool_value"])
	if not bidding:
		value = 0
		for card in pool:
			value += BlindAuctionRound.value_of(int(card))
	for i in pool.size():
		var card := _card_rect(int(pool[i]))
		card.position = Vector2(240.0 - CARD.x / 2.0 - (pool.size() - 1) * 7.0 + i * 14.0, POOL_TOP)
		pool_layer.add_child(card)
		if bidding and i == pool.size() - 1 and pool.size() > _last_pool_size and _last_pool_size > 0:
			card.scale = Vector2.ZERO
			card.pivot_offset = CARD / 2.0
			create_tween().tween_property(card, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK)
	_last_pool_size = pool.size() if bidding else _last_pool_size
	var text := "PRIZE POOL  %d pts" % value
	if bidding and ties > 0:
		text = "TIE x%d! POOL  %d pts" % [ties, value]
	_pool_label.text = text
	_pool_label.add_theme_color_override(&"font_color", Color(0.96, 0.7, 0.3) if ties > 0 and bidding else COLOR_TEXT)


func _draw_bids(snapshot: Dictionary, reveal: Dictionary, me: int, opponent: int, bidding: bool, flip: bool) -> void:
	var layer := _layers["bids"] as Control
	_clear(layer)
	var spots := {opponent: Vector2(70, BID_TOP), me: Vector2(378, BID_TOP)}
	for id in spots:
		var card_value := CardDeck.HIDDEN
		var shown := false
		if bidding:
			if id == me:
				card_value = int(snapshot["my_bid"])
			if card_value == CardDeck.HIDDEN and not bool(snapshot["committed"].get(id, false)):
				continue
		else:
			card_value = int(reveal.get("bids", {}).get(id, CardDeck.HIDDEN))
			shown = true
		var card := _card_rect(card_value)
		card.position = spots[id]
		card.pivot_offset = CARD / 2.0
		layer.add_child(card)
		if shown:
			var winner := int(reveal.get("winner", 0))
			if winner != 0:
				card.modulate = COLOR_WIN if winner == id else DIMMED
			if flip:
				_flip(card, card_value)


## The bid turns over: the back shrinks away, the face grows in.
func _flip(card: TextureRect, face: int) -> void:
	card.texture = CardArt.texture_for(CardDeck.HIDDEN)
	var tween := create_tween()
	tween.tween_property(card, "scale:x", 0.0, FLIP_SECONDS)
	tween.tween_callback(func() -> void: card.texture = CardArt.texture_for(face))
	tween.tween_property(card, "scale:x", 1.0, FLIP_SECONDS)


func _end_text(snapshot: Dictionary, me: int) -> String:
	var winners: Array = snapshot["winners"]
	if winners.size() > 1:
		return "A DRAW!"
	if winners.has(me) and me == local_id:
		return "YOU WIN!"
	return "%s WINS!" % str(names.get(int(winners[0]), "?")).left(8)


func _card_rect(card: int) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = CardArt.texture_for(card)
	rect.size = CARD
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect


func _label(at: Vector2, width: float, align: HorizontalAlignment, parent: Control = null) -> Label:
	var label := Label.new()
	label.position = at
	label.size = Vector2(width, 14)
	label.horizontal_alignment = align
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_color_override(&"font_color", COLOR_TEXT)
	(parent if parent != null else self).add_child(label)
	return label


func _clear(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()
