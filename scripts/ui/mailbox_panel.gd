class_name MailboxPanel
extends Control
## The hub's mail window, laid out like a mail application: one paper row per message.
## Level rewards open the rune totem's progression menu; a join request is answered with a
## green checkmark (accept) or a red cross (reject). Presentation only: it forwards the
## player's intent as signals and the hub rebuilds it with `show_mail` whenever mail changes.

signal rewards_opened
signal join_answered(id: int, accepted: bool)
signal closed

const WOOD := Color(0.243, 0.141, 0.078, 0.98)
const EDGE := Color(0.957, 0.635, 0.349)
const PAPER := Color(0.96, 0.9, 0.74)
const PAPER_EDGE := Color(0.78, 0.65, 0.45)
const INK := Color(0.25, 0.15, 0.08)
const GREEN := Color(0.2, 0.62, 0.28)
const RED := Color(0.82, 0.2, 0.18)
const PANEL_SIZE := Vector2(300.0, 190.0)

var _list: VBoxContainer
var _close_button: Button


## A square button that draws a checkmark or a cross (the pixel font has no such glyphs).
class MarkButton extends Button:
	var accept: bool = true

	func _init(is_accept: bool) -> void:
		accept = is_accept
		custom_minimum_size = Vector2(24.0, 22.0)
		focus_mode = Control.FOCUS_NONE
		var color := MailboxPanel.GREEN if accept else MailboxPanel.RED
		for state: StringName in [&"normal", &"hover", &"pressed"]:
			var style := StyleBoxFlat.new()
			style.bg_color = color.lightened(0.2) if state == &"hover" else color
			style.set_border_width_all(1)
			style.border_color = MailboxPanel.INK
			style.anti_aliasing = false
			add_theme_stylebox_override(state, style)

	func _draw() -> void:
		var c := size / 2.0
		if accept:
			draw_polyline(PackedVector2Array([c + Vector2(-5, 0), c + Vector2(-1, 4), c + Vector2(6, -5)]), Color.WHITE, 2.0)
		else:
			draw_line(c + Vector2(-5, -5), c + Vector2(5, 5), Color.WHITE, 2.0)
			draw_line(c + Vector2(5, -5), c + Vector2(-5, 5), Color.WHITE, 2.0)


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = PANEL_SIZE
	panel.add_theme_stylebox_override(&"panel", _box(WOOD, EDGE, 2, 8))
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 6)
	panel.add_child(column)

	var title := Label.new()
	title.text = "LETTERBOX"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override(&"font_size", 16)
	title.add_theme_color_override(&"font_color", Color(0.839, 0.549, 0.275))
	column.add_child(title)
	column.add_child(HSeparator.new())

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override(&"separation", 4)
	scroll.add_child(_list)

	_close_button = Button.new()
	_close_button.text = "Close"
	_close_button.custom_minimum_size = Vector2(108.0, 22.0)
	_close_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_close_button.pressed.connect(close)
	column.add_child(_close_button)


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		close()


func open() -> void:
	visible = true
	_close_button.grab_focus()


func close() -> void:
	if visible:
		visible = false
		closed.emit()


## Rebuilds the message list: `requests` maps a visitor's id to their name.
func show_mail(reward_count: int, requests: Dictionary) -> void:
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	if reward_count > 0:
		var row := _row("Level reward%s ready" % ("" if reward_count == 1 else "s"), "%d waiting to be claimed" % reward_count)
		var open_button := Button.new()
		open_button.text = "Open"
		open_button.custom_minimum_size = Vector2(52.0, 22.0)
		open_button.pressed.connect(func() -> void:
			close()
			rewards_opened.emit())
		row.add_child(open_button)
	for id: int in requests:
		var request_row := _row(str(requests[id]), "wants to join your hub")
		var accept := MarkButton.new(true)
		accept.tooltip_text = "Accept"
		accept.pressed.connect(join_answered.emit.bind(id, true))
		request_row.add_child(accept)
		var reject := MarkButton.new(false)
		reject.tooltip_text = "Reject"
		reject.pressed.connect(join_answered.emit.bind(id, false))
		request_row.add_child(reject)
	if _list.get_child_count() == 0:
		var empty := Label.new()
		empty.text = "No new mail."
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty.add_theme_color_override(&"font_color", Color(0.78, 0.62, 0.45))
		_list.add_child(empty)


## A paper strip with a title and a subtitle; the caller appends its buttons to the returned row.
func _row(title: String, subtitle: String) -> HBoxContainer:
	var paper := PanelContainer.new()
	paper.add_theme_stylebox_override(&"panel", _box(PAPER, PAPER_EDGE, 1, 5))
	_list.add_child(paper)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 6)
	paper.add_child(row)
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	texts.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	texts.add_theme_constant_override(&"separation", 1)
	row.add_child(texts)
	var heading := Label.new()
	heading.text = title
	heading.clip_text = true
	heading.add_theme_color_override(&"font_color", INK)
	texts.add_child(heading)
	var sub := Label.new()
	sub.text = subtitle
	sub.clip_text = true
	sub.add_theme_color_override(&"font_color", INK.lightened(0.35))
	texts.add_child(sub)
	return row


static func _box(fill: Color, border: Color, border_width: int, margin: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_border_width_all(border_width)
	style.border_color = border
	style.set_content_margin_all(margin)
	style.anti_aliasing = false
	return style
