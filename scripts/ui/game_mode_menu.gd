class_name GameModeMenu
extends Control
## Presentation only: lets the player pick a game mode and forwards the intent
## as signals. The Main scene decides what happens next.

signal mode_selected(mode_id: StringName)
signal back_requested

const MODE_INFINITE: StringName = &"infinite"
const MODE_PVP: StringName = &"pvp"
const MODE_SOULMATE: StringName = &"soulmate"
## Opens the card game menu (CardGameMenu); it is a menu, not a party mode.
const MODE_CARDS: StringName = &"cards"

@onready var _infinite_button: Button = %InfiniteButton
@onready var _pvp_button: Button = %PvpButton
@onready var _soulmate_button: Button = %SoulmateButton
@onready var _cards_button: Button = %CardsButton
@onready var _back_button: Button = %BackButton


func _ready() -> void:
	_infinite_button.pressed.connect(mode_selected.emit.bind(MODE_INFINITE))
	_pvp_button.pressed.connect(mode_selected.emit.bind(MODE_PVP))
	_soulmate_button.pressed.connect(mode_selected.emit.bind(MODE_SOULMATE))
	_cards_button.pressed.connect(mode_selected.emit.bind(MODE_CARDS))
	_back_button.pressed.connect(back_requested.emit)
	_infinite_button.grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		back_requested.emit()
