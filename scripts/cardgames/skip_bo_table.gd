class_name SkipBoTable
extends Control
## Draws a Skip-Bo snapshot (see SkipBoRound.snapshot_for) and turns clicks, taps and keys into
## actions, standing in for HandTable at a Skip-Bo table: the other players' stocks and discard
## piles along the top (each a cat holding cards), the draw pile and the four build piles in the
## middle (press or hover one to spread out its cards), the local stock, discard piles and hand below. Presentation only: it holds no rules, it asks the snapshot's
## `plays` which build piles a chosen card may go on and emits `action_requested`.
##
## Pick a card (hand, stock top or discard top), then a build pile to play it on. Pick a hand card
## and then one of your discard piles to end the turn.

signal action_requested(action: Dictionary)

const CARD := Vector2(32, 44)
const MINI_HEIGHT := 20.0
const COUNT_WIDTH := 16.0
const POPUP_CARD := Vector2(24, 32)
const BUILD_TOP := 100.0
const BUILD_STEP := 44.0
const OWN_TOP := 156.0
const HAND_TOP := 208.0
const HAND_STEP := 30.0
const OPPONENT_TOP := 34.0
const OPPONENT_WIDTH := 120.0
const OPPONENT_CAT_SCALE := 0.45
const MAX_NAME_LENGTH := 8
const COLOR_TURN := Color(0.96, 0.7, 0.3)
const COLOR_TEXT := Color(0.92, 0.86, 0.72)
const COLOR_EDGE := Color(0.18, 0.11, 0.063)
const COLOR_EMPTY := Color(0.1, 0.07, 0.05, 0.55)
const COLOR_BACK := Color(0.45, 0.25, 0.14)
const COLOR_WILD := Color(0.78, 0.55, 0.88)
const COLOR_LOW := Color(0.5, 0.67, 0.93)
const COLOR_MID := Color(0.55, 0.82, 0.48)
const COLOR_HIGH := Color(0.93, 0.5, 0.45)
const DIMMED := Color(0.6, 0.6, 0.6)

var names: Dictionary = {}
var local_id: int = 0

var _snapshot: Dictionary = {}
var _selected: Dictionary = {}
## The build pile whose cards are spread out below the piles (-1 for none); pressing a pile that
## cannot take the selected card toggles it, hovering shows it for a moment.
var _expanded: int = -1
var _content: Control
var _fx_layer: Control
var _status: Label
var _my_arrow: Polygon2D


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content = Control.new()
	_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_content)
	_status = Label.new()
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.position = Vector2(40, BUILD_TOP + CARD.y + 3.0)
	_status.size = Vector2(400, 12)
	_status.modulate = COLOR_TEXT
	_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_status)
	_my_arrow = CardFx.turn_arrow(self)
	_my_arrow.position = Vector2(240.0, HAND_TOP - 12.0)
	_my_arrow.visible = false
	_fx_layer = Control.new()
	_fx_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fx_layer)


## Tells the table who sits there; call it once, before the first snapshot.
func setup(_game: StringName, player_names: Dictionary, local_player_id: int) -> void:
	names = player_names
	local_id = local_player_id


## Shows what `snapshot` says; call it whenever the table changes.
func show_snapshot(snapshot: Dictionary) -> void:
	var was_playing := _is_playing()
	_snapshot = snapshot
	_selected = {}
	if was_playing and not _is_playing():
		_celebrate()
	_rebuild()


## The colour a card is drawn in; `card` is a number 1-12 or SkipBoRound.WILD.
static func color_of(card: int) -> Color:
	if card == SkipBoRound.WILD:
		return COLOR_WILD
	if card <= 4:
		return COLOR_LOW
	return COLOR_MID if card <= 8 else COLOR_HIGH


func _is_playing() -> bool:
	return int(_snapshot.get("phase", HandGameRound.Phase.RESULTS)) == HandGameRound.Phase.PLAYING


func _my_turn() -> bool:
	return _is_playing() and int(_snapshot.get("current", -1)) == local_id


func _name_of(id: int) -> String:
	return "You" if id == local_id else str(names.get(id, "?")).left(MAX_NAME_LENGTH)


func _label_of(card: int) -> String:
	return "SB" if card == SkipBoRound.WILD else str(card)


# ---------------------------------------------------------------- drawing

func _rebuild() -> void:
	for child in _content.get_children():
		_content.remove_child(child)
		child.queue_free()
	_my_arrow.visible = _my_turn()
	if _snapshot.is_empty() or int(_snapshot.get("round", 0)) == 0:
		_status.text = ""
		return
	_build_opponents()
	_build_middle()
	_build_own_row()
	_build_hand()
	if _expanded >= 0:
		_show_pile(_expanded)
	_status.text = _status_text()
	_focus_something()


func _build_opponents() -> void:
	var others: Array = (_snapshot.get("order", []) as Array).filter(func(id: int) -> bool: return id != local_id)
	var width := minf(OPPONENT_WIDTH, 470.0 / maxi(1, others.size()))
	var mini_width := clampf(floorf((width - COUNT_WIDTH) / 5.0) - 1.0, 10.0, 20.0)
	var left := 240.0 - others.size() * width / 2.0
	var tops: Dictionary = _snapshot.get("stock_tops", {})
	var stock_left: Dictionary = _snapshot.get("stock_left", {})
	var piles: Dictionary = _snapshot.get("discards", {})
	var counts: Dictionary = _snapshot.get("counts", {})
	var back := CardArt.texture_for(CardDeck.HIDDEN)
	for i in others.size():
		var id := int(others[i])
		var x := left + i * width
		var name_label := _label(_name_of(id), Vector2(x, OPPONENT_TOP - 4.0))
		name_label.size = Vector2(width, 8)
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_label.add_theme_font_size_override("font_size", 6)
		if id == int(_snapshot.get("current", -1)) and _is_playing():
			name_label.modulate = COLOR_TURN
			CardFx.turn_arrow(_content).position = Vector2(x + width / 2.0 - 18.0, OPPONENT_TOP + 2.0)
		var cat := DealerCat.make_opponent(Vector2(x + (width - DealerCat.FRAME_SIZE.x * OPPONENT_CAT_SCALE) / 2.0, OPPONENT_TOP + 5.0), OPPONENT_CAT_SCALE)
		var held: Array[Texture2D] = []
		held.resize(int(counts.get(id, 0)))
		held.fill(back)
		cat.hold_cards(held, str(held.size()) if not held.is_empty() else "")
		_content.add_child(cat)
		# The stock count, the stock top and the four discard tops in one row.
		var row_top := OPPONENT_TOP + 36.0
		var row_left := x + (width - COUNT_WIDTH - 5.0 * (mini_width + 1.0)) / 2.0
		var count := _label(str(int(stock_left.get(id, 0))), Vector2(row_left, row_top + 6.0))
		count.size = Vector2(COUNT_WIDTH, 8)
		count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		count.add_theme_color_override("font_color", COLOR_TURN)
		_mini(int(tops.get(id, -1)), Vector2(row_left + COUNT_WIDTH + 1.0, row_top), mini_width).tooltip_text = "Stock"
		var their_piles: Array = piles.get(id, [])
		for slot in their_piles.size():
			var pile: Array = their_piles[slot]
			var mini := _mini(int(pile.back()) if not pile.is_empty() else -1, Vector2(row_left + COUNT_WIDTH + 1.0 + (slot + 1) * (mini_width + 1.0), row_top), mini_width)
			mini.tooltip_text = "%d cards" % pile.size()


func _build_middle() -> void:
	var left := 240.0 - 2.0 * BUILD_STEP + (BUILD_STEP - CARD.x) / 2.0
	var draw_pile := _card_button(-2, Vector2(left - 2.0 * BUILD_STEP + 8.0, BUILD_TOP), false, str(int(_snapshot.get("stock", 0))))
	draw_pile.tooltip_text = "Draw pile"
	var builds: Array = _snapshot.get("builds", [])
	for pile in builds.size():
		var size := int(builds[pile])
		var button := _card_button(_top_of_build(pile), Vector2(left + pile * BUILD_STEP, BUILD_TOP), true)
		button.focus_mode = Control.FOCUS_NONE
		var play := _selected_play(pile)
		button.modulate = Color.WHITE if not play.is_empty() or _selected.is_empty() else DIMMED
		button.tooltip_text = "%d of 12" % size
		button.pressed.connect(_on_build_pressed.bind(pile))
		button.mouse_entered.connect(_show_pile.bind(pile))
		button.mouse_exited.connect(_hide_pile.bind(pile))


## The number a build pile shows: its top card (a wild shows the number it stands for), -1 when empty.
func _top_of_build(pile: int) -> int:
	var cards: Array = (_snapshot.get("build_cards", []) as Array)[pile]
	return -1 if cards.is_empty() else cards.size()


func _build_own_row() -> void:
	var tops: Dictionary = _snapshot.get("stock_tops", {})
	var stock_left: Dictionary = _snapshot.get("stock_left", {})
	var top := int(tops.get(local_id, -1))
	var x := 240.0 - 2.5 * (CARD.x + 6.0) - 20.0
	var can_stock := top >= 0 and _my_turn() and _has_play(SkipBoRound.Source.STOCK, 0)
	var stock := _card_button(top, Vector2(x, OWN_TOP), can_stock, "" if top >= 0 else "0")
	stock.pressed.connect(_select.bind(top, SkipBoRound.Source.STOCK, 0))
	if top >= 0:
		_badge(stock, str(int(stock_left.get(local_id, 0))))
	var piles: Array = (_snapshot.get("discards", {}) as Dictionary).get(local_id, [])
	for slot in piles.size():
		var pile: Array = piles[slot]
		var pile_top := int(pile.back()) if not pile.is_empty() else -1
		var position := Vector2(x + 40.0 + (CARD.x + 6.0) * (1 + slot), OWN_TOP)
		var can_pick := pile_top >= 0 and _my_turn() and _has_play(SkipBoRound.Source.DISCARD, slot)
		var button := _card_button(pile_top, position, can_pick or _selected_is_hand())
		button.pressed.connect(_on_discard_pressed.bind(slot, pile_top))
		if pile.size() > 1:
			_badge(button, str(pile.size()))


func _build_hand() -> void:
	var hand: Array = (_snapshot.get("hand", []) as Array).duplicate()
	hand.sort()
	var left := 240.0 - (CARD.x + HAND_STEP * maxi(0, hand.size() - 1)) / 2.0
	var buttons: Array[Button] = []
	for i in hand.size():
		var card := int(hand[i])
		var button := _card_button(card, Vector2(left + HAND_STEP * i, HAND_TOP), _my_turn())
		if _selected.get("src", -1) == SkipBoRound.Source.HAND and _selected.get("card", -1) == card:
			button.position.y -= 8.0
		button.pressed.connect(_select.bind(card, SkipBoRound.Source.HAND, 0))
		buttons.append(button)
	for i in buttons.size():
		if i > 0:
			buttons[i].focus_neighbor_left = buttons[i].get_path_to(buttons[i - 1])
		if i < buttons.size() - 1:
			buttons[i].focus_neighbor_right = buttons[i].get_path_to(buttons[i + 1])
	if _my_turn() and _can_pass():
		var pass_button := Button.new()
		pass_button.text = "Skip"
		pass_button.position = Vector2(344, OWN_TOP + 10)
		pass_button.pressed.connect(func() -> void: action_requested.emit({"t": "pass"}))
		_content.add_child(pass_button)


## A card as a button at `at`: -1 is an empty pile, -2 the back of the draw pile (with `caption`).
func _card_button(card: int, at: Vector2, enabled: bool, caption: String = "") -> Button:
	var button := Button.new()
	button.position = at
	button.custom_minimum_size = CARD
	button.size = CARD
	button.disabled = not enabled
	button.focus_mode = Control.FOCUS_ALL if enabled else Control.FOCUS_NONE
	_style_card(button, card, CARD, caption)
	_content.add_child(button)
	return button


## Gives `button` the look of a card: a rounded face, an inner frame, an oval with the number.
func _style_card(button: Button, card: int, card_size: Vector2, caption: String) -> void:
	var fill := COLOR_EMPTY if card == -1 else (COLOR_BACK if card == -2 else color_of(card))
	var radius := int(card_size.x / 8.0)
	for state in ["normal", "hover", "pressed", "disabled"]:
		button.add_theme_stylebox_override(state, _card_style(fill, COLOR_TEXT if state == "hover" else COLOR_EDGE, radius))
	button.add_theme_stylebox_override("focus", _card_style(fill, COLOR_TURN, radius))
	if card == -1:
		return
	var inset := maxf(3.0, card_size.x / 10.0)
	var frame := Panel.new()
	frame.position = Vector2(inset, inset)
	frame.size = card_size - Vector2(inset, inset) * 2.0
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var frame_style := _card_style(Color(0, 0, 0, 0), Color(1, 1, 1, 0.55), radius)
	frame_style.set_border_width_all(1)
	frame.add_theme_stylebox_override("panel", frame_style)
	button.add_child(frame)
	var oval := Panel.new()
	var oval_size := Vector2(card_size.x * 0.86, card_size.y * 0.62)
	oval.position = (card_size - oval_size) / 2.0
	oval.size = oval_size
	oval.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var oval_style := _card_style(Color(1, 1, 1, 0.9), COLOR_EDGE, int(oval_size.y / 2.0))
	oval_style.set_border_width_all(1)
	oval.add_theme_stylebox_override("panel", oval_style)
	button.add_child(oval)
	var text := caption if not caption.is_empty() else _label_of(card)
	var number := Label.new()
	number.text = text
	number.size = oval_size
	number.position = oval.position
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	number.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var font_size := int(minf(oval_size.x / text.length(), oval_size.y * 0.8))
	number.add_theme_font_size_override("font_size", font_size)
	number.add_theme_color_override("font_color", COLOR_EDGE if card != -2 else COLOR_BACK)
	number.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	button.add_child(number)


func _card_style(fill: Color, edge: Color, radius: int = 2) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(2)
	style.set_corner_radius_all(radius)
	style.anti_aliasing = false
	return style


func _mini(card: int, at: Vector2, mini_width: float) -> Control:
	var panel := Panel.new()
	panel.position = at
	panel.size = Vector2(mini_width, MINI_HEIGHT)
	panel.add_theme_stylebox_override("panel", _card_style(COLOR_EMPTY if card < 0 else color_of(card), COLOR_EDGE, 2))
	if card >= 0:
		var text := Label.new()
		text.text = _label_of(card)
		text.size = panel.size
		text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		text.mouse_filter = Control.MOUSE_FILTER_IGNORE
		text.add_theme_color_override("font_color", COLOR_EDGE)
		panel.add_child(text)
	_content.add_child(panel)
	return panel


## A count written over the bottom-right corner of `card_node`.
func _badge(card_node: Control, text: String) -> void:
	var badge := Label.new()
	badge.text = text
	badge.size = Vector2(text.length() * 8.0, 10)
	badge.position = card_node.size - badge.size - Vector2(2, 1)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.add_theme_color_override("font_color", Color(1, 0.95, 0.75))
	badge.add_theme_color_override("font_outline_color", COLOR_EDGE)
	badge.add_theme_constant_override("outline_size", 4)
	card_node.add_child(badge)


func _label(text: String, at: Vector2) -> Label:
	var label := Label.new()
	label.text = text
	label.position = at
	label.modulate = COLOR_TEXT
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content.add_child(label)
	return label


## Spreads out the cards laid on build pile `pile`, in the order they went down; a wild shows
## the number it stands for with an SB mark.
func _show_pile(pile: int) -> void:
	_clear_popup()
	var piles: Array = _snapshot.get("build_cards", [])
	var cards: Array = piles[pile] if pile < piles.size() else []
	if cards.is_empty():
		return
	var step := POPUP_CARD.x + 2.0
	var width := step * cards.size() + 6.0
	var popup := Panel.new()
	popup.name = "PilePopup"
	popup.position = Vector2(240.0 - width / 2.0, BUILD_TOP + CARD.y + 2.0)
	popup.size = Vector2(width, POPUP_CARD.y + 8.0)
	popup.z_index = 10
	popup.mouse_filter = Control.MOUSE_FILTER_IGNORE
	popup.add_theme_stylebox_override("panel", _card_style(Color(0.1, 0.063, 0.043, 0.92), COLOR_TURN, 3))
	for i in cards.size():
		var card := int(cards[i])
		var face := Button.new()
		face.position = Vector2(4.0 + step * i, 4.0)
		face.size = POPUP_CARD
		face.focus_mode = Control.FOCUS_NONE
		face.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_style_card(face, i + 1, POPUP_CARD, "")
		if card == SkipBoRound.WILD:
			var mark := Label.new()
			mark.text = "SB"
			mark.position = Vector2(0, POPUP_CARD.y - 9.0)
			mark.size = Vector2(POPUP_CARD.x, 8)
			mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			mark.add_theme_font_size_override("font_size", 8)
			mark.add_theme_color_override("font_color", COLOR_WILD)
			face.add_child(mark)
		popup.add_child(face)
	_content.add_child(popup)


func _hide_pile(pile: int) -> void:
	if _expanded != pile:
		_clear_popup()


func _clear_popup() -> void:
	var old := _content.get_node_or_null("PilePopup")
	if old != null:
		_content.remove_child(old)
		old.queue_free()


func _status_text() -> String:
	if not _my_turn():
		return ""
	if _selected.is_empty():
		return "Pick a card to play, or a hand card to discard"
	return "Pick a build pile" if _selected["src"] != SkipBoRound.Source.HAND else "Pick a build pile, or a discard pile to end your turn"


## Keeps the keyboard and gamepad on the hand when it is the local player's turn.
func _focus_something() -> void:
	if not _my_turn():
		return
	var focused := get_viewport().gui_get_focus_owner()
	if focused != null and _content.is_ancestor_of(focused):
		return
	for child in _content.get_children():
		if child is Button and (child as Button).position.y >= HAND_TOP - 9.0 and not (child as Button).disabled:
			(child as Button).grab_focus.call_deferred()
			return


# ---------------------------------------------------------------- input

func _plays() -> Array:
	return _snapshot.get("plays", [])


func _can_pass() -> bool:
	for action: Dictionary in _plays():
		if action["t"] == "pass":
			return true
	return false


func _has_play(source: int, slot: int) -> bool:
	for action: Dictionary in _plays():
		if action["t"] == "play" and int(action["src"]) == source and int(action["slot"]) == slot:
			return true
	return false


func _selected_is_hand() -> bool:
	return _my_turn() and _selected.get("src", -1) == SkipBoRound.Source.HAND


## The play that puts the selected card on build pile `pile`, or {}.
func _selected_play(pile: int) -> Dictionary:
	if not _my_turn() or _selected.is_empty():
		return {}
	for action: Dictionary in _plays():
		if action["t"] == "play" and int(action["pile"]) == pile and int(action["card"]) == int(_selected["card"]) \
				and int(action["src"]) == int(_selected["src"]) and int(action["slot"]) == int(_selected["slot"]):
			return action
	return {}


func _select(card: int, source: int, slot: int) -> void:
	if not _my_turn() or card < 0:
		return
	var same := not _selected.is_empty() and int(_selected["card"]) == card and int(_selected["src"]) == source and int(_selected["slot"]) == slot
	_selected = {} if same else {"card": card, "src": source, "slot": slot}
	_rebuild()


func _on_build_pressed(pile: int) -> void:
	var play := _selected_play(pile)
	if not play.is_empty():
		action_requested.emit(play)
		return
	_expanded = -1 if _expanded == pile else pile
	_clear_popup()
	if _expanded >= 0:
		_show_pile(_expanded)


func _on_discard_pressed(slot: int, top: int) -> void:
	if _selected_is_hand():
		action_requested.emit({"t": "discard", "card": int(_selected["card"]), "slot": slot})
	else:
		_select(top, SkipBoRound.Source.DISCARD, slot)


func _celebrate() -> void:
	var winners: Array = _snapshot.get("winners", [])
	if winners.has(local_id):
		CardFx.confetti(_fx_layer, 480.0)
		CardFx.float_text(_fx_layer, Vector2(240.0, 100.0), "YOU WIN!", COLOR_TURN, 24.0)
