class_name MapSelectMenu
extends Control
## Map selection for PvP: one card per arena with its backdrop, name, theme and a short
## description. Presentation only: it forwards the choice as `map_selected` and Main
## decides what happens next.

signal map_selected(arena: ArenaInfo)
signal back_requested

const CARD_SIZE := Vector2(136.0, 120.0)
const PREVIEW_SIZE := Vector2(120.0, 68.0)
const DIM := Color(0.72, 0.78, 0.72)

@onready var _cards: HBoxContainer = %Cards
@onready var _back_button: Button = %BackButton

var _card_buttons: Array[Button] = []


func _ready() -> void:
	for arena in ArenaCatalog.ARENAS:
		_add_card(arena)
	_back_button.pressed.connect(back_requested.emit)
	_card_buttons[0].grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		back_requested.emit()


func _add_card(arena: ArenaInfo) -> void:
	var button := Button.new()
	button.custom_minimum_size = CARD_SIZE
	button.pressed.connect(map_selected.emit.bind(arena))
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in [&"margin_left", &"margin_top", &"margin_right", &"margin_bottom"]:
		margin.add_theme_constant_override(side, 8)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override(&"separation", 3)
	var preview := TextureRect.new()
	preview.texture = arena.preview
	preview.custom_minimum_size = PREVIEW_SIZE
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(preview)
	column.add_child(_label(arena.display_name, arena.accent))
	column.add_child(_label(arena.description, DIM, true))
	margin.add_child(column)
	button.add_child(margin)
	_cards.add_child(button)
	_card_buttons.append(button)


func _label(text: String, color: Color, wrap: bool = false) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_color_override(&"font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if wrap:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.custom_minimum_size.x = CARD_SIZE.x - 16.0
	return label
