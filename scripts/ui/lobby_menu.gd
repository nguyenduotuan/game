class_name LobbyMenu
extends Control
## The party screen: who is in it, the host's settings and (once the host started) who has
## picked which cat, like a character-select roster. Presentation only: it reads a NetSession
## and forwards the player's intent as signals.
##
## Before the start it shows the waiting players. Main then sends everyone to pick a cat and
## returns here, so each player sees the others' names and chosen cats fill in.

signal start_requested
signal friendly_fire_toggled(enabled: bool)
signal leave_requested

const DIM := Color(0.78, 0.62, 0.45)
const ROW_HEIGHT := 24.0
const PORTRAIT_SIZE := Vector2(32.0, 24.0)
const ROW_WIDTH := 150.0
## From this many players the roster uses two columns, so eight still fit the screen.
const TWO_COLUMNS_FROM := 5

## Main sets these before the menu enters the tree.
var session: NetSession
var mode_title: String = ""
## Shown instead of the default waiting hint (e.g. "Host is choosing the map").
var hint_override: String = ""

var _panel: PanelContainer
var _title: Label
var _rows: GridContainer
var _friendly_fire: CheckButton
var _hint: Label
var _start_button: Button
var _leave_button: Button


func _ready() -> void:
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override(&"panel", VineFrame.make_style())
	center.add_child(panel)
	_panel = panel
	resized.connect(_fit_panel)
	panel.minimum_size_changed.connect(_fit_panel.call_deferred)
	panel.resized.connect(_fit_panel.call_deferred)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 6)
	panel.add_child(column)

	_title = Label.new()
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override(&"font_size", 16)
	_title.add_theme_color_override(&"font_color", Color(0.839, 0.549, 0.275))
	column.add_child(_title)
	_rows = GridContainer.new()
	_rows.custom_minimum_size = Vector2(ROW_WIDTH, 0.0)
	_rows.add_theme_constant_override(&"h_separation", 12)
	_rows.add_theme_constant_override(&"v_separation", 2)
	column.add_child(_rows)
	column.add_child(HSeparator.new())

	_friendly_fire = CheckButton.new()
	_friendly_fire.text = "Friendly fire"
	_friendly_fire.toggled.connect(func(on: bool) -> void: friendly_fire_toggled.emit(on))
	column.add_child(_friendly_fire)
	_hint = Label.new()
	_hint.add_theme_color_override(&"font_color", DIM)
	_hint.custom_minimum_size.y = 10.0
	column.add_child(_hint)

	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override(&"separation", 8)
	_leave_button = Button.new()
	_leave_button.text = "Leave"
	_leave_button.custom_minimum_size = Vector2(108.0, 22.0)
	_leave_button.pressed.connect(leave_requested.emit)
	actions.add_child(_leave_button)
	_start_button = Button.new()
	_start_button.text = "Start"
	_start_button.custom_minimum_size = Vector2(108.0, 22.0)
	_start_button.pressed.connect(start_requested.emit)
	actions.add_child(_start_button)
	column.add_child(actions)

	session.roster_changed.connect(refresh)
	refresh()
	(_start_button if _start_button.visible else _leave_button).grab_focus()
	_fit_panel.call_deferred()


func _fit_panel() -> void:
	if _panel != null:
		VineFrame.fit(_panel, size)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		leave_requested.emit()


func set_hint(text: String) -> void:
	hint_override = text
	refresh()


## Rebuilds the roster and the controls from the session.
func refresh() -> void:
	if not is_inside_tree() or not session.is_active():
		return
	var picking := session.phase == NetSession.Phase.PICKING
	_title.text = "%s party  %d/%d" % [mode_title, session.players.size(), session.max_players]
	for child in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	_rows.columns = 2 if session.players.size() >= TWO_COLUMNS_FROM else 1
	for id in session.player_ids():
		_rows.add_child(_make_row(id, picking))
	var is_host := session.is_host()
	var in_lobby := session.phase == NetSession.Phase.LOBBY
	_friendly_fire.visible = session.mode == GameModeMenu.MODE_INFINITE
	_friendly_fire.disabled = not is_host or not in_lobby
	_friendly_fire.set_pressed_no_signal(session.friendly_fire)
	_start_button.visible = is_host and in_lobby
	_start_button.disabled = session.players.size() < SessionConfig.MIN_PLAYERS_TO_START
	if session.mode == GameModeMenu.MODE_SOULMATE:
		_start_button.disabled = session.players.size() != 2
	if not hint_override.is_empty():
		_hint.text = hint_override
	elif picking:
		_hint.text = "Waiting for everyone to pick a cat..."
	elif is_host:
		if session.mode == GameModeMenu.MODE_SOULMATE and session.players.size() != 2:
			_hint.text = "Soulmate needs exactly two players."
		else:
			_hint.text = "Need at least %d players." % SessionConfig.MIN_PLAYERS_TO_START if _start_button.disabled else "Press Start when everyone is in."
	else:
		_hint.text = "Waiting for the host to start..."


func _make_row(id: int, picking: bool) -> Control:
	var info: Dictionary = session.players[id]
	var race := session.race_of(id)
	var row := HBoxContainer.new()
	row.custom_minimum_size = Vector2(ROW_WIDTH, ROW_HEIGHT)
	row.add_theme_constant_override(&"separation", 6)
	var portrait := TextureRect.new()
	portrait.custom_minimum_size = PORTRAIT_SIZE
	var portrait_race := race
	if portrait_race == null and CardGames.is_card_game(session.mode):
		portrait_race = RaceCatalog.default_race()
	if portrait_race != null:
		var frame := AtlasTexture.new()
		frame.atlas = portrait_race.sheet
		frame.region = Rect2(Vector2.ZERO, PORTRAIT_SIZE)
		portrait.texture = frame
	row.add_child(portrait)
	var texts := VBoxContainer.new()
	texts.add_theme_constant_override(&"separation", 0)
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(texts)
	var name_label := Label.new()
	name_label.text = "%s%s%s" % [info["name"], " (you)" if id == session.local_id() else "", " *" if id == NetSession.HOST_ID else ""]
	name_label.clip_text = true
	name_label.custom_minimum_size.x = ROW_WIDTH - PORTRAIT_SIZE.x - 6.0
	texts.add_child(name_label)
	var race_label := Label.new()
	race_label.clip_text = true
	if race != null:
		race_label.text = race.display_name
		race_label.add_theme_color_override(&"font_color", race.accent)
	elif picking:
		race_label.text = "choosing..."
		race_label.add_theme_color_override(&"font_color", DIM)
	texts.add_child(race_label)
	return row
