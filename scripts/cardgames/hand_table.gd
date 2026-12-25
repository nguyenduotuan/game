class_name HandTable
extends Control
## Draws a hand game snapshot (see HandGameRound.snapshot_for) and turns clicks, taps and keys
## into actions: the other players as buttons with their card counts, the piles in the middle and
## the local hand along the bottom. Presentation only: it holds no rules, it marks what the
## snapshot says is playable and emits `action_requested` for the mode to forward to the host.
##
## Cards fly between the piles, the hands and the other players by comparing each snapshot with
## the one before; special cards (Uno action cards, Mau Mau sevens, eights and jacks) get a small
## effect when they land, and the winner of a round gets confetti or sparks.
##
## Uno and Mau Mau: pick a playable card (a wild or a jack asks for a colour or suit first), or
## press the stock to draw. Go Fish: pick a card to choose the rank, then the player to ask.

signal action_requested(action: Dictionary)

const CARD := Vector2(CardArt.CARD_SIZE)
const HAND_TOP := 208.0
const HAND_AREA_WIDTH := 456.0
const HAND_MAX_STEP := 24.0
const HAND_MIN_STEP := 8.0
const LIFT := 8.0
const FLY_SECONDS := 0.28
const DEAL_STAGGER := 0.07
const MAX_FLYING_BACKS := 4
const OPPONENT_TOP := 34.0
const OPPONENT_CAT_TOP := 72.0 # feet on the far edge of the table
const PILES_TOP := 116.0
const PILE_GAP := 8.0
const MAX_NAME_LENGTH := 8
const DIMMED := Color(0.55, 0.55, 0.55)
const COLOR_TURN := Color(0.96, 0.7, 0.3)
const COLOR_TEXT := Color(0.92, 0.86, 0.72)

const RANK_NAMES := ["A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K"]
const SUIT_NAMES := ["Spades", "Hearts", "Diamonds", "Clubs"]
const UNO_COLOR_NAMES := ["Red", "Yellow", "Green", "Blue"]
const UNO_COLORS := [Color(0.95, 0.45, 0.4), Color(0.95, 0.8, 0.4), Color(0.55, 0.85, 0.45), Color(0.5, 0.7, 0.95)]

var game_id: StringName = CardGames.MAU_MAU
## Player id -> display name.
var names: Dictionary = {}
var local_id: int = 0

var _snapshot: Dictionary = {}
var _selected_rank: int = -1
var _choice_card: int = -1
var _opponents: HBoxContainer
var _stock_button: TextureButton
var _stock_label: Label
var _discard_card: TextureRect
var _status: Label
var _books: Label
var _pass_button: Button
var _choice_row: HBoxContainer
var _hand_layer: Control
var _hand_buttons: Array[TextureButton] = []
var _fx_layer: Control
var _my_arrow: Polygon2D
## Player id -> centre of their button, kept from the last layout so cards can fly to and from it.
var _opponent_centers: Dictionary = {}


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_opponents = HBoxContainer.new()
	_opponents.add_theme_constant_override("separation", 6)
	_opponents.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_opponents.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_opponents.position.y = OPPONENT_TOP
	_opponents.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_opponents)
	_status = Label.new()
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.position = Vector2(40, PILES_TOP + CARD.y + 20)
	_status.size = Vector2(400, 24)
	_status.modulate = COLOR_TEXT
	_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_status)
	_books = Label.new()
	_books.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_books.position = Vector2(40, HAND_TOP + CARD.y + 6)
	_books.size = Vector2(400, 12)
	_books.modulate = COLOR_TEXT
	_books.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_books)
	_hand_layer = Control.new()
	_hand_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_hand_layer)
	_pass_button = Button.new()
	_pass_button.text = "Keep"
	_pass_button.position = Vector2(344, PILES_TOP + 10)
	_pass_button.visible = false
	_pass_button.pressed.connect(func() -> void: action_requested.emit({"t": "pass"}))
	add_child(_pass_button)
	_choice_row = HBoxContainer.new()
	_choice_row.add_theme_constant_override("separation", 4)
	_choice_row.visible = false
	add_child(_choice_row)
	_fx_layer = Control.new()
	_fx_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fx_layer)
	_my_arrow = CardFx.turn_arrow(self)
	_my_arrow.position = Vector2(240.0, HAND_TOP - 12.0)
	_my_arrow.visible = false


## Tells the table which game it shows and who sits there; call it once, before the first snapshot.
func setup(game: StringName, player_names: Dictionary, local_player_id: int) -> void:
	game_id = game
	names = player_names
	local_id = local_player_id
	_build_piles()


## Shows what `snapshot` says; call it whenever the table changes.
func show_snapshot(snapshot: Dictionary) -> void:
	var previous := _snapshot
	_snapshot = snapshot
	var same_round := not previous.is_empty() and int(previous.get("round", 0)) == int(snapshot.get("round", 0))
	var new_round := int(snapshot.get("round", 0)) > 0 and not same_round
	if not _my_turn():
		_selected_rank = -1
		_close_choice()
	_refresh_opponents()
	_refresh_piles()
	var removed := _refresh_hand(previous, same_round)
	if same_round:
		_animate_changes(previous, removed)
	elif new_round:
		_animate_new_round()
	_my_arrow.visible = _my_turn()
	_pass_button.visible = _my_turn() and bool(snapshot.get("can_pass", false))
	_focus_something()


func _is_go_fish() -> bool:
	return game_id == CardGames.GO_FISH


func _is_playing() -> bool:
	return int(_snapshot.get("phase", HandGameRound.Phase.RESULTS)) == HandGameRound.Phase.PLAYING


func _my_turn() -> bool:
	return _is_playing() and int(_snapshot.get("current", -1)) == local_id


func _texture(card: int) -> Texture2D:
	return CardArt.uno_texture_for(card) if game_id == CardGames.UNO else CardArt.texture_for(card)


## The effect of playing `card` ({} for a plain card): "text", "color" and whether the card "spin"s.
## `snapshot` is the one after the play (it holds the chosen colour and the pending draw).
static func special_for(game: StringName, card: int, snapshot: Dictionary) -> Dictionary:
	if card < 0:
		return {}
	if game == CardGames.UNO:
		var tint: Color = UNO_COLORS[clampi(int(snapshot.get("color", 0)), 0, UNO_COLORS.size() - 1)]
		if card == UnoRound.WILD:
			return {"text": "WILD!", "color": tint}
		if card == UnoRound.WILD_FOUR:
			return {"text": "+4!", "color": tint}
		match UnoRound.value_of(card):
			UnoRound.SKIP:
				return {"text": "SKIP!", "color": tint}
			UnoRound.REVERSE:
				return {"text": "REVERSE!", "color": tint, "spin": true}
			UnoRound.DRAW_TWO:
				return {"text": "+2", "color": tint}
	elif game == CardGames.MAU_MAU:
		match CardDeck.rank_of(card):
			MauMauRound.SEVEN:
				return {"text": "+%d" % maxi(2, int(snapshot.get("pending", 2))), "color": COLOR_TURN}
			MauMauRound.EIGHT:
				return {"text": "SKIP!", "color": COLOR_TURN}
			MauMauRound.JACK:
				var wish := int(snapshot.get("wish", -1))
				var text := "WISH!" if wish < 0 else "WISH %s" % SUIT_NAMES[wish]
				return {"text": text, "color": UNO_COLORS[0] if wish in [1, 2] else COLOR_TEXT}
	return {}


func _name_of(id: int) -> String:
	return "You" if id == local_id else str(names.get(id, "?")).left(MAX_NAME_LENGTH)


# ---------------------------------------------------------------- building

func _build_piles() -> void:
	_stock_button = TextureButton.new()
	_stock_button.texture_normal = _texture(CardDeck.HIDDEN)
	_stock_button.ignore_texture_size = true
	_stock_button.stretch_mode = TextureButton.STRETCH_KEEP
	_stock_button.custom_minimum_size = CARD
	_stock_button.size = CARD
	_stock_button.pressed.connect(_on_stock_pressed)
	add_child(_stock_button)
	_stock_label = Label.new()
	_stock_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stock_label.size = Vector2(CARD.x, 12)
	_stock_label.add_theme_color_override("font_color", Color(1, 0.95, 0.75))
	_stock_label.add_theme_color_override("font_outline_color", Color(0.1, 0.06, 0.04))
	_stock_label.add_theme_constant_override("outline_size", 4)
	_stock_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_stock_label)
	_discard_card = TextureRect.new()
	_discard_card.size = CARD
	_discard_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_discard_card)
	var go_fish := _is_go_fish()
	var left := 240.0 - CARD.x / 2.0 if go_fish else 240.0 - PILE_GAP / 2.0 - CARD.x
	_stock_button.position = Vector2(left, PILES_TOP)
	_stock_label.position = Vector2(left, PILES_TOP + CARD.y / 2.0 - 5.0) # written on the card back
	_discard_card.position = Vector2(240.0 + PILE_GAP / 2.0, PILES_TOP)
	_discard_card.visible = not go_fish
	if go_fish:
		_stock_button.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_stock_button.focus_mode = Control.FOCUS_NONE


func _refresh_opponents() -> void:
	for child in _opponents.get_children():
		_opponents.remove_child(child)
		child.queue_free()
	var counts: Dictionary = _snapshot.get("counts", {})
	var books: Dictionary = _snapshot.get("books", {})
	var asking := _my_turn() and _is_go_fish() and _selected_rank >= 0
	var order: Array = _snapshot.get("order", [])
	for id: int in order:
		if id == local_id:
			continue
		var button := Button.new()
		button.custom_minimum_size = Vector2(54, 0)
		button.text = _name_of(id)
		if _is_go_fish():
			button.text += "\nB%d" % (books.get(id, []) as Array).size()
		_make_plain(button)
		if id == int(_snapshot.get("current", -1)) and _is_playing():
			button.add_theme_color_override("font_color", COLOR_TURN)
			CardFx.turn_arrow(button).position = Vector2(27.0, -2.0)
		button.disabled = not asking
		button.mouse_filter = Control.MOUSE_FILTER_STOP if asking else Control.MOUSE_FILTER_IGNORE
		button.pressed.connect(_on_opponent_pressed.bind(id))
		button.set_meta(&"id", id)
		var cat := DealerCat.make_opponent(Vector2(7.0, OPPONENT_CAT_TOP - OPPONENT_TOP), 0.7)
		var held: Array[Texture2D] = []
		held.resize(int(counts.get(id, 0)))
		held.fill(_texture(CardDeck.HIDDEN))
		cat.hold_cards(held, str(held.size()) if not held.is_empty() else "")
		button.add_child(cat)
		_opponents.add_child(button)
	_cache_opponent_centers.call_deferred()


## Names are plain small text, not a boxed button; a focused one gets a thin outline.
func _make_plain(button: Button) -> void:
	for state in ["normal", "hover", "pressed", "disabled"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	var focus := StyleBoxFlat.new()
	focus.bg_color = Color(0, 0, 0, 0)
	focus.border_color = COLOR_TURN
	focus.set_border_width_all(1)
	button.add_theme_stylebox_override("focus", focus)
	button.add_theme_font_size_override("font_size", 6)
	button.add_theme_color_override("font_disabled_color", COLOR_TEXT)
	button.add_theme_color_override("font_color", COLOR_TEXT)


func _refresh_piles() -> void:
	_stock_label.text = str(int(_snapshot.get("stock", 0)))
	var top := int(_snapshot.get("top", CardDeck.HIDDEN))
	_discard_card.texture = _texture(top) if top != CardDeck.HIDDEN or not _is_go_fish() else null
	_status.text = _status_text()
	var books: Array = (_snapshot.get("books", {}) as Dictionary).get(local_id, [])
	_books.visible = _is_go_fish()
	var ranks: Array[String] = []
	for rank: int in books:
		ranks.append(RANK_NAMES[rank])
	_books.text = "Your books: %s" % (" ".join(ranks) if not ranks.is_empty() else "none")


func _status_text() -> String:
	match game_id:
		CardGames.UNO:
			var color := int(_snapshot.get("color", -1))
			return "Colour: %s" % UNO_COLOR_NAMES[color] if color >= 0 else ""
		CardGames.MAU_MAU:
			var parts: Array[String] = []
			if int(_snapshot.get("wish", -1)) >= 0:
				parts.append("Wish: %s" % SUIT_NAMES[int(_snapshot["wish"])])
			if int(_snapshot.get("pending", 0)) > 0:
				parts.append("Draw %d or play a 7" % int(_snapshot["pending"]))
			return "  ".join(parts)
		CardGames.GO_FISH:
			return _ask_text(_snapshot.get("last", {}))
	return ""


func _ask_text(last: Dictionary) -> String:
	if last.is_empty():
		return ""
	var text := "%s asked %s for %ss: " % [_name_of(int(last["asker"])), _name_of(int(last["target"])), RANK_NAMES[int(last["rank"])]]
	if int(last["got"]) > 0:
		return text + "got %d" % int(last["got"])
	return text + ("Go Fish! Lucky catch!" if bool(last["lucky"]) else "Go Fish!")


## Rebuilds the hand buttons. Cards that were already there slide to their new place, new cards
## fly in; returns the places (card -> top-left positions) of the cards that left the hand.
func _refresh_hand(previous: Dictionary, same_round: bool) -> Dictionary:
	var focused := _focused_card()
	var old_slots := {}
	for button in _hand_buttons:
		if same_round:
			var card := int(button.get_meta(&"card"))
			var slots: Array = old_slots.get(card, [])
			slots.append(button.position)
			old_slots[card] = slots
		_hand_layer.remove_child(button)
		button.queue_free()
	_hand_buttons.clear()
	var hand: Array = (_snapshot.get("hand", []) as Array).duplicate()
	hand.sort()
	var playable: Array = _snapshot.get("playable", [])
	var step := HAND_MAX_STEP
	if hand.size() > 1:
		step = clampf((HAND_AREA_WIDTH - CARD.x) / (hand.size() - 1), HAND_MIN_STEP, HAND_MAX_STEP)
	var width := CARD.x + step * maxi(0, hand.size() - 1)
	var left := 240.0 - width / 2.0
	var arrivals := 0
	for i in hand.size():
		var card := int(hand[i])
		var button := TextureButton.new()
		button.texture_normal = _texture(card)
		button.ignore_texture_size = true
		button.stretch_mode = TextureButton.STRETCH_KEEP
		button.size = CARD
		button.set_meta(&"card", card)
		button.position = Vector2(left + step * i, HAND_TOP)
		var usable := _my_turn() and (_is_go_fish() or playable.has(card))
		button.modulate = Color.WHITE if usable else DIMMED
		button.pressed.connect(_on_card_pressed.bind(card))
		button.focus_entered.connect(_style_hand)
		button.focus_exited.connect(_style_hand)
		button.mouse_entered.connect(button.grab_focus)
		_hand_layer.add_child(button)
		_hand_buttons.append(button)
		var slots: Array = old_slots.get(card, [])
		if not slots.is_empty():
			var from := slots.pop_front() as Vector2
			if not is_equal_approx(from.x, button.position.x):
				var target_x := button.position.x
				button.position.x = from.x
				button.create_tween().tween_property(button, "position:x", target_x, 0.15)
		elif _stock_button != null:
			_deal_in(button, _hand_source(previous, same_round), arrivals * DEAL_STAGGER)
			arrivals += 1
	for i in _hand_buttons.size():
		if i > 0:
			_hand_buttons[i].focus_neighbor_left = _hand_buttons[i].get_path_to(_hand_buttons[i - 1])
		if i < _hand_buttons.size() - 1:
			_hand_buttons[i].focus_neighbor_right = _hand_buttons[i].get_path_to(_hand_buttons[i + 1])
		if focused >= 0 and int(_hand_buttons[i].get_meta(&"card")) == focused:
			_hand_buttons[i].grab_focus.call_deferred()
	_style_hand()
	return old_slots


## Flies a new hand button in from `source` (a centre) after `delay` seconds.
func _deal_in(button: TextureButton, source: Vector2, delay: float) -> void:
	var target := button.position
	button.position = source - CARD / 2.0
	button.set_meta(&"flying", true)
	button.visible = delay <= 0.0
	var tween := button.create_tween()
	if delay > 0.0:
		tween.tween_interval(delay)
		tween.tween_callback(button.show)
	tween.tween_property(button, "position", target, FLY_SECONDS).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_callback(func() -> void:
		button.remove_meta(&"flying")
		_style_hand())


## Lifts the focused card and every card of the rank chosen in Go Fish.
func _style_hand() -> void:
	for button in _hand_buttons:
		if button.has_meta(&"flying"):
			continue
		var card := int(button.get_meta(&"card"))
		var lifted := button.has_focus() or (_selected_rank >= 0 and CardDeck.rank_of(card) == _selected_rank)
		button.position.y = HAND_TOP - (LIFT if lifted else 0.0)
		button.z_index = 1 if button.has_focus() else 0


func _focused_card() -> int:
	for button in _hand_buttons:
		if is_instance_valid(button) and button.has_focus():
			return int(button.get_meta(&"card"))
	return -1


## Keeps the keyboard and gamepad on something useful when it is the local player's turn.
func _focus_something() -> void:
	if not _my_turn() or _choice_row.visible:
		return
	var focused := get_viewport().gui_get_focus_owner()
	if focused != null and focused.is_visible_in_tree():
		return
	var playable: Array = _snapshot.get("playable", [])
	for button in _hand_buttons:
		if _is_go_fish() or playable.has(int(button.get_meta(&"card"))):
			button.grab_focus.call_deferred()
			return
	if not _is_go_fish():
		_stock_button.grab_focus.call_deferred()


# ---------------------------------------------------------------- animation

func _cache_opponent_centers() -> void:
	for button in _opponents.get_children():
		if button is Control and button.has_meta(&"id"):
			_opponent_centers[int(button.get_meta(&"id"))] = (button as Control).get_global_rect().get_center() - global_position


func _center_of(id: int) -> Vector2:
	if id == local_id:
		return Vector2(240.0, HAND_TOP + CARD.y / 2.0)
	return _opponent_centers.get(id, Vector2(240.0, OPPONENT_TOP + 20.0))


func _stock_center() -> Vector2:
	return _stock_button.position + CARD / 2.0


func _discard_center() -> Vector2:
	return _discard_card.position + CARD / 2.0


## Where the local player's new cards come from: the stock, or in Go Fish the player who gave them.
func _hand_source(previous: Dictionary, same_round: bool) -> Vector2:
	if same_round and _is_go_fish():
		var last: Dictionary = _snapshot.get("last", {})
		if not last.is_empty() and last != previous.get("last", {}) and int(last["asker"]) == local_id and int(last["got"]) > 0:
			return _center_of(int(last["target"]))
	return _stock_center()


func _fly_card(card: int, from: Vector2, to: Vector2, delay: float = 0.0, on_land: Callable = Callable()) -> void:
	var sprite := TextureRect.new()
	sprite.texture = _texture(card)
	sprite.size = CARD
	sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sprite.position = from - CARD / 2.0
	sprite.visible = delay <= 0.0
	_fx_layer.add_child(sprite)
	var tween := sprite.create_tween()
	if delay > 0.0:
		tween.tween_interval(delay)
		tween.tween_callback(sprite.show)
	tween.tween_property(sprite, "position", to - CARD / 2.0, FLY_SECONDS).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_callback(func() -> void:
		if on_land.is_valid():
			on_land.call()
		sprite.queue_free())


## The opening deal: a card back to every other player and the first card onto the pile.
func _animate_new_round() -> void:
	var delay := 0.0
	for id: int in _snapshot.get("order", []):
		if id != local_id:
			_fly_card(CardDeck.HIDDEN, _stock_center(), _center_of(id), delay)
			delay += DEAL_STAGGER
	var top := int(_snapshot.get("top", CardDeck.HIDDEN))
	if not _is_go_fish() and top != CardDeck.HIDDEN:
		_discard_card.modulate.a = 0.0
		_fly_card(top, _stock_center(), _discard_center(), delay, func() -> void: _discard_card.modulate.a = 1.0)


## Shows what changed between two snapshots of the same round. `removed` holds the places of the
## cards that left the local hand.
func _animate_changes(previous: Dictionary, removed: Dictionary) -> void:
	var counts: Dictionary = _snapshot.get("counts", {})
	var old_counts: Dictionary = previous.get("counts", {})
	var top := int(_snapshot.get("top", CardDeck.HIDDEN))
	var played_from := Vector2.INF
	if top != int(previous.get("top", CardDeck.HIDDEN)) and not _is_go_fish():
		var slots: Array = removed.get(top, [])
		if not slots.is_empty():
			played_from = (slots[0] as Vector2) + CARD / 2.0
	var last: Dictionary = _snapshot.get("last", {})
	var fresh_ask: bool = _is_go_fish() and not last.is_empty() and last != previous.get("last", {})
	for id: int in _snapshot.get("order", []):
		if id == local_id:
			continue
		var change := int(counts.get(id, 0)) - int(old_counts.get(id, 0))
		if change < 0 and played_from == Vector2.INF and top != int(previous.get("top", CardDeck.HIDDEN)) and not _is_go_fish():
			played_from = _center_of(id)
		for n in mini(change, MAX_FLYING_BACKS):
			var source := _stock_center()
			if fresh_ask and int(last["asker"]) == id and int(last["got"]) > 0:
				source = _center_of(int(last["target"]))
			_fly_card(CardDeck.HIDDEN, source, _center_of(id), n * DEAL_STAGGER)
	var landing_delay := 0.0
	if played_from != Vector2.INF:
		_discard_card.modulate.a = 0.0
		_fly_card(top, played_from, _discard_center(), 0.0, _land_played.bind(top))
		landing_delay = FLY_SECONDS
	if fresh_ask and int(last["got"]) == 0:
		CardFx.float_text(_fx_layer, _stock_center() + Vector2(0, -34), "GO FISH!", COLOR_TURN)
	_celebrate_books(previous)
	if _is_playing_snapshot(previous) and not _is_playing():
		var tween := create_tween()
		tween.tween_interval(landing_delay + 0.1)
		tween.tween_callback(_celebrate_winners)


func _is_playing_snapshot(snapshot: Dictionary) -> bool:
	return int(snapshot.get("phase", HandGameRound.Phase.RESULTS)) == HandGameRound.Phase.PLAYING


func _land_played(card: int) -> void:
	_discard_card.modulate.a = 1.0
	CardFx.pop(_discard_card, 1.12)
	var effect := special_for(game_id, card, _snapshot)
	if effect.is_empty():
		return
	var color: Color = effect["color"]
	CardFx.burst(_fx_layer, _discard_center(), color, 14, 30.0)
	CardFx.float_text(_fx_layer, _discard_center() + Vector2(0, -CARD.y / 2.0 - 8.0), str(effect["text"]), color)
	if bool(effect.get("spin", false)):
		CardFx.spin(_discard_card)
	else:
		CardFx.pop(_discard_card, 1.3)


## Sparks and a label for whoever just completed a Go Fish book.
func _celebrate_books(previous: Dictionary) -> void:
	var books: Dictionary = _snapshot.get("books", {})
	var old_books: Dictionary = previous.get("books", {})
	for id: int in books:
		if (books[id] as Array).size() > (old_books.get(id, []) as Array).size():
			var center := _center_of(id)
			CardFx.burst(_fx_layer, center, COLOR_TURN, 16, 34.0)
			CardFx.float_text(_fx_layer, center + Vector2(0, -20), "BOOK!", COLOR_TURN)


func _celebrate_winners() -> void:
	var winners: Array = _snapshot.get("winners", [])
	if winners.has(local_id):
		CardFx.confetti(_fx_layer, 480.0)
		CardFx.float_text(_fx_layer, Vector2(240.0, 100.0), "YOU WIN!", COLOR_TURN, 24.0)
	for id: int in winners:
		if id != local_id:
			CardFx.burst(_fx_layer, _center_of(id), COLOR_TURN, 20, 36.0)
			CardFx.float_text(_fx_layer, _center_of(id) + Vector2(0, 24), "WINS!", COLOR_TURN)


# ---------------------------------------------------------------- input

func _on_card_pressed(card: int) -> void:
	if not _my_turn():
		return
	if _is_go_fish():
		_select_rank(CardDeck.rank_of(card))
		return
	if not (_snapshot.get("playable", []) as Array).has(card):
		return
	if _needs_choice(card):
		_open_choice(card)
	else:
		action_requested.emit({"t": "play", "card": card})


func _on_stock_pressed() -> void:
	if _my_turn() and not _is_go_fish() and not bool(_snapshot.get("can_pass", false)):
		action_requested.emit({"t": "draw"})


func _on_opponent_pressed(id: int) -> void:
	if _my_turn() and _is_go_fish() and _selected_rank >= 0:
		var rank := _selected_rank
		_selected_rank = -1
		action_requested.emit({"t": "ask", "target": id, "rank": rank})


func _select_rank(rank: int) -> void:
	var others: Array = (_snapshot.get("order", []) as Array).filter(func(id: int) -> bool: return id != local_id)
	if others.size() == 1:
		action_requested.emit({"t": "ask", "target": int(others[0]), "rank": rank})
		return
	_selected_rank = rank
	_refresh_opponents()
	_style_hand()
	_status.text = "Ask who for %ss?" % RANK_NAMES[rank]


func _needs_choice(card: int) -> bool:
	if game_id == CardGames.UNO:
		return card >= UnoRound.WILD
	return game_id == CardGames.MAU_MAU and CardDeck.rank_of(card) == MauMauRound.JACK


func _open_choice(card: int) -> void:
	_choice_card = card
	for child in _choice_row.get_children():
		_choice_row.remove_child(child)
		child.queue_free()
	var uno := game_id == CardGames.UNO
	var labels: Array = UNO_COLOR_NAMES if uno else SUIT_NAMES
	for i in labels.size():
		var button := Button.new()
		button.text = str(labels[i])
		if uno:
			button.add_theme_color_override("font_color", UNO_COLORS[i])
		button.pressed.connect(_on_choice_pressed.bind(i))
		_choice_row.add_child(button)
	var back := Button.new()
	back.text = "Back"
	back.pressed.connect(_close_choice)
	_choice_row.add_child(back)
	_choice_row.visible = true
	_choice_row.reset_size()
	_choice_row.position = Vector2(240.0 - _choice_row.size.x / 2.0, HAND_TOP - 30.0)
	_choice_row.get_child(0).grab_focus()


func _on_choice_pressed(choice: int) -> void:
	var card := _choice_card
	_close_choice()
	var key := "color" if game_id == CardGames.UNO else "suit"
	action_requested.emit({"t": "play", "card": card, key: choice})


func _close_choice() -> void:
	_choice_card = -1
	_choice_row.visible = false
