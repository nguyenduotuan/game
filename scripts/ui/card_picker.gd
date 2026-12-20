class_name CardPicker
extends Control
## The level-up screen: three run cards to choose from. Presentation only: it shows the
## choices the mode drafted and reports the one picked (click, tap or keys 1-3).
## It keeps running while the tree is paused.

signal chosen(id: StringName)

const FONT_SIZE := 8

var _choices: Array[StringName] = []
var _title: Label
var _row: HBoxContainer


func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	visible = false
	var dim := ColorRect.new()
	dim.color = Color(0.0, 0.0, 0.0, 0.65)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var column := VBoxContainer.new()
	column.set_anchors_preset(Control.PRESET_CENTER)
	column.grow_horizontal = Control.GROW_DIRECTION_BOTH
	column.grow_vertical = Control.GROW_DIRECTION_BOTH
	column.add_theme_constant_override("separation", 8)
	add_child(column)
	_title = Label.new()
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", FONT_SIZE)
	column.add_child(_title)
	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", 6)
	column.add_child(_row)


## Shows `ids` as cards; `build` supplies each card's current level.
func open(ids: Array[StringName], build: RunBuild, run_level: int) -> void:
	_choices = ids
	_title.text = "LEVEL %d - CHOOSE A CARD" % run_level
	for child in _row.get_children():
		child.queue_free()
	for index in ids.size():
		var id := ids[index]
		var button := Button.new()
		button.custom_minimum_size = Vector2(140, 86)
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.add_theme_font_size_override("font_size", FONT_SIZE)
		button.add_theme_color_override("font_color", RunCatalog.card_color(id).lightened(0.3))
		button.text = card_label(id, build.level_of(id), index + 1)
		button.pressed.connect(_choose.bind(id))
		_row.add_child(button)
	visible = true
	await get_tree().process_frame
	if _row.get_child_count() > 0:
		(_row.get_child(0) as Control).grab_focus()


## The text of a card: name, level change and effect.
static func card_label(id: StringName, level: int, number: int) -> String:
	var kind := "ELEMENT" if RunCatalog.is_element(id) else "BUFF"
	var level_text := "NEW" if level == 0 else "LV %d > %d" % [level, level + 1]
	return "[%d] %s\n%s\n%s\n%s" % [number, RunCatalog.card_name(id), kind, level_text, RunCatalog.card_text(id)]


func _unhandled_key_input(event: InputEvent) -> void:
	if not visible or not event.is_pressed() or not event is InputEventKey:
		return
	var index := (event as InputEventKey).keycode - KEY_1
	if index >= 0 and index < _choices.size():
		get_viewport().set_input_as_handled()
		_choose(_choices[index])


func _choose(id: StringName) -> void:
	visible = false
	chosen.emit(id)
