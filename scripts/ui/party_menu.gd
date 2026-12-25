class_name PartyMenu
extends Control
## Shown after a game mode is picked: the parties of that mode found on the local network,
## (plus the hubs other cats host, which ask the host to accept you), a way to join by IP
## address, hosting a party (with the host's player limit) and playing alone. Presentation only: it forwards the choice as signals and Main decides what happens.

signal solo_requested
signal host_requested(max_players: int)
signal join_requested(address: String, port: int)
signal back_requested
## The host's game setting changed (see CardGames.option_settings).
signal option_changed(value: int)

const DEFAULT_LOBBY_SIZE := 4
const VISIBLE_PARTIES := 3
const DIM := Color(0.78, 0.62, 0.45)

## Main sets these before the menu enters the tree.
var mode: StringName = &""
var mode_title: String = ""
## The current game setting; Main sets it before the menu enters the tree.
var option: int = 0

var _panel: PanelContainer
var _lobby_size: int = DEFAULT_LOBBY_SIZE
var _listener: LanListener
var _party_list: VBoxContainer
var _size_label: Label
var _option_label: Label
var _address_edit: LineEdit
var _status: Label
var _host_button: Button
var _solo_button: Button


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

	var title := Label.new()
	title.text = "%s parties" % mode_title
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override(&"font_size", 16)
	title.add_theme_color_override(&"font_color", Color(0.839, 0.549, 0.275))
	column.add_child(title)

	var host_row := HBoxContainer.new()
	host_row.add_theme_constant_override(&"separation", 6)
	var soulmate := mode == GameModeMenu.MODE_SOULMATE
	_lobby_size = 2 if soulmate else DEFAULT_LOBBY_SIZE
	_host_button = _button("Host Soulmate" if soulmate else "Host a party", 128 if soulmate else 104)
	_host_button.pressed.connect(func() -> void: host_requested.emit(_lobby_size))
	host_row.add_child(_host_button)
	var players_label := Label.new()
	players_label.text = "PLAYERS"
	players_label.add_theme_color_override(&"font_color", DIM)
	host_row.add_child(players_label)
	var fewer := _button("-", 20)
	fewer.pressed.connect(_change_lobby_size.bind(-1))
	host_row.add_child(fewer)
	_size_label = Label.new()
	_size_label.custom_minimum_size.x = 12.0
	_size_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	host_row.add_child(_size_label)
	var more := _button("+", 20)
	more.pressed.connect(_change_lobby_size.bind(1))
	host_row.add_child(more)
	for control: Control in [players_label, fewer, _size_label, more]:
		control.visible = not soulmate
	if soulmate:
		_size_label.text = "2"
	column.add_child(host_row)
	var settings := CardGames.option_settings(mode)
	if not settings.is_empty():
		column.add_child(_make_option_row(settings))
	column.add_child(HSeparator.new())

	var found := Label.new()
	found.text = "PARTIES AND HUBS ON YOUR NETWORK"
	found.add_theme_color_override(&"font_color", DIM)
	column.add_child(found)
	_party_list = VBoxContainer.new()
	_party_list.custom_minimum_size = Vector2(280.0, VISIBLE_PARTIES * 22.0)
	column.add_child(_party_list)

	var join_row := HBoxContainer.new()
	join_row.add_theme_constant_override(&"separation", 6)
	_address_edit = LineEdit.new()
	_address_edit.placeholder_text = "IP (192.168.0.12)"
	_address_edit.custom_minimum_size.x = 214.0
	_address_edit.max_length = 45
	_address_edit.text_submitted.connect(func(_text: String) -> void: _join_typed_address())
	join_row.add_child(_address_edit)
	var join_button := _button("Join", 60)
	join_button.pressed.connect(_join_typed_address)
	join_row.add_child(join_button)
	column.add_child(join_row)

	_status = Label.new()
	_status.add_theme_color_override(&"font_color", Color(0.93, 0.45, 0.32))
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size = Vector2(280.0, 20.0)
	column.add_child(_status)

	var action_row := HBoxContainer.new()
	action_row.alignment = BoxContainer.ALIGNMENT_CENTER
	action_row.add_theme_constant_override(&"separation", 8)
	_solo_button = _button("Play solo", 108)
	_solo_button.pressed.connect(solo_requested.emit)
	_solo_button.visible = not soulmate and mode != CardGames.POKER
	action_row.add_child(_solo_button)
	var back_button := _button("Back", 108)
	back_button.pressed.connect(back_requested.emit)
	action_row.add_child(back_button)
	column.add_child(action_row)

	_update_size_label()
	_listener = LanListener.new()
	add_child(_listener)
	_listener.parties_changed.connect(_refresh_parties)
	if _listener.start() != OK:
		show_status("Cannot search the network (port in use). Join by IP instead.")
	_refresh_parties()
	_host_button.grab_focus()
	_fit_panel.call_deferred()


func _fit_panel() -> void:
	if _panel != null:
		VineFrame.fit(_panel, size)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		back_requested.emit()


func show_status(text: String) -> void:
	_status.text = text


func _button(text: String, width: float) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(width, 20.0)
	return button


func _make_option_row(settings: Dictionary) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 6)
	var label := Label.new()
	label.text = str(settings["label"])
	label.add_theme_color_override(&"font_color", DIM)
	row.add_child(label)
	var fewer := _button("-", 20)
	fewer.pressed.connect(_change_option.bind(-1, settings))
	row.add_child(fewer)
	_option_label = Label.new()
	_option_label.custom_minimum_size.x = 18.0
	_option_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(_option_label)
	var more := _button("+", 20)
	more.pressed.connect(_change_option.bind(1, settings))
	row.add_child(more)
	option = clampi(option, int(settings["min"]), int(settings["max"]))
	_option_label.text = str(option)
	return row


func _change_option(step: int, settings: Dictionary) -> void:
	option = clampi(option + step, int(settings["min"]), int(settings["max"]))
	_option_label.text = str(option)
	option_changed.emit(option)


func _change_lobby_size(step: int) -> void:
	if mode == GameModeMenu.MODE_SOULMATE:
		return
	_lobby_size = clampi(_lobby_size + step, SessionConfig.MIN_PLAYERS_TO_START, SessionConfig.MAX_PLAYERS)
	_update_size_label()


func _update_size_label() -> void:
	_size_label.text = str(_lobby_size)


func _join_typed_address() -> void:
	var address := _address_edit.text.strip_edges()
	if address.is_empty():
		show_status("Type the host's IP address first.")
		return
	join_requested.emit(address, SessionConfig.GAME_PORT)


func _refresh_parties() -> void:
	for child in _party_list.get_children():
		_party_list.remove_child(child)
		child.queue_free()
	var shown := 0
	for party in _listener.parties():
		if (party["mode"] != mode and party["mode"] != NetSession.HUB_MODE) or shown >= VISIBLE_PARTIES:
			continue
		shown += 1
		var full: bool = party["players"] >= party["max"]
		var button := Button.new()
		button.custom_minimum_size = Vector2(280.0, 20.0)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.text = "%s   %d/%d%s" % [party["name"], party["players"], party["max"], "  FULL" if full else ""]
		button.disabled = full
		button.pressed.connect(join_requested.emit.bind(party["address"], party["port"]))
		_party_list.add_child(button)
	if shown == 0:
		var none := Label.new()
		none.text = "No parties found yet..."
		none.add_theme_color_override(&"font_color", DIM)
		_party_list.add_child(none)
