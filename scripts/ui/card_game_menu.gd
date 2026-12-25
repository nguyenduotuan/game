class_name CardGameMenu
extends Control
## The card game selection: the same look as the game mode menu (scroll cards on the ember
## backdrop), one scroll per card game. Presentation only: it forwards the choice as a signal
## and Main decides what happens next. Games that are not playable yet are locked scrolls.
##
## To add a game, add an entry to GAMES (set "locked" to false once it can be played) and handle
## its id in Main.

signal game_selected(game_id: StringName)
signal back_requested

const GAME_BLACKJACK: StringName = CardGames.BLACKJACK
const GAME_POKER: StringName = CardGames.POKER
const GAME_MAU_MAU: StringName = CardGames.MAU_MAU
const GAME_UNO: StringName = CardGames.UNO
const GAME_GO_FISH: StringName = CardGames.GO_FISH
const GAME_BLIND_AUCTION: StringName = CardGames.BLIND_AUCTION
const GAME_SKIP_BO: StringName = CardGames.SKIP_BO

const SCROLL_SIZE := Vector2(88, 150)
const SCROLL_NORMAL: Texture2D = preload("res://assets/ui/mode_menu/card_active.png")
const SCROLL_HOVER: Texture2D = preload("res://assets/ui/mode_menu/card_active_hover.png")
const SCROLL_PRESSED: Texture2D = preload("res://assets/ui/mode_menu/card_active_pressed.png")
const SCROLL_FOCUS: Texture2D = preload("res://assets/ui/mode_menu/card_focus.png")
const EMBLEM_LOCK: Texture2D = preload("res://assets/ui/mode_menu/emblem_lock.png")
const ACTIVE_NAME_COLOR := Color(0.18, 0.11, 0.063)
const ACTIVE_STATUS_COLOR := Color(0.384, 0.22, 0.102)

## "scroll" is the texture of a locked game; "name_color" and "status_color" tint its text and emblem.
const GAMES: Array[Dictionary] = [
	{"id": GAME_BLACKJACK, "name": "Blackjack", "locked": false,
		"emblem": preload("res://assets/ui/mode_menu/emblem_spade.png")},
	{"id": GAME_POKER, "name": "Poker", "locked": false,
		"emblem": preload("res://assets/ui/mode_menu/emblem_spade.png")},
	{"id": GAME_MAU_MAU, "name": "Mau Mau", "locked": false,
		"emblem": preload("res://assets/ui/mode_menu/emblem_diamond.png")},
	{"id": GAME_UNO, "name": "Uno", "locked": false,
		"emblem": preload("res://assets/ui/mode_menu/emblem_star.png")},
	{"id": GAME_GO_FISH, "name": "Go Fish", "locked": false,
		"emblem": preload("res://assets/ui/icon_fish.png")},
	{"id": GAME_BLIND_AUCTION, "name": "Blind\nAuction", "locked": false,
		"emblem": preload("res://assets/ui/mode_menu/emblem_jester.png")},
	{"id": GAME_SKIP_BO, "name": "Skip-Bo", "locked": false,
		"emblem": preload("res://assets/ui/mode_menu/emblem_star.png")},
]

@onready var _scrolls: HBoxContainer = %Scrolls
@onready var _back_button: Button = %BackButton

var _first_playable: Button


func _ready() -> void:
	for game in GAMES:
		_scrolls.add_child(_make_scroll(game))
	_back_button.pressed.connect(back_requested.emit)
	if _first_playable != null:
		_first_playable.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		back_requested.emit()


func _make_scroll(game: Dictionary) -> Control:
	var locked := bool(game["locked"])
	var scroll: Control
	var name_color := ACTIVE_NAME_COLOR
	var status_color := ACTIVE_STATUS_COLOR
	var emblem_texture: Texture2D = EMBLEM_LOCK
	if locked:
		var backdrop := TextureRect.new()
		backdrop.texture = game["scroll"]
		backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
		scroll = backdrop
		name_color = game["name_color"]
		status_color = game["status_color"]
	else:
		var button := Button.new()
		button.custom_minimum_size = SCROLL_SIZE
		button.add_theme_stylebox_override("normal", _texture_style(SCROLL_NORMAL))
		button.add_theme_stylebox_override("hover", _texture_style(SCROLL_HOVER))
		button.add_theme_stylebox_override("pressed", _texture_style(SCROLL_PRESSED))
		button.add_theme_stylebox_override("focus", _texture_style(SCROLL_FOCUS))
		button.pressed.connect(game_selected.emit.bind(game["id"]))
		scroll = button
		emblem_texture = game["emblem"]
		if _first_playable == null:
			_first_playable = button
	scroll.add_child(_make_content(str(game["name"]), "Soon" if locked else "Select", emblem_texture, name_color, status_color))
	return scroll


func _make_content(title: String, status: String, emblem_texture: Texture2D, name_color: Color, status_color: Color) -> Control:
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 6)
	for side in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 22)
	var content := VBoxContainer.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(content)
	content.add_child(_make_label(title, name_color))
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var emblem := TextureRect.new()
	emblem.texture = emblem_texture
	emblem.self_modulate = name_color
	emblem.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(emblem)
	content.add_child(center)
	content.add_child(_make_label(status, status_color))
	return margin


func _make_label(text: String, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0))
	return label


func _texture_style(texture: Texture2D) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = texture
	return style
