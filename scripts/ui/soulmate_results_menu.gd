class_name SoulmateResultsMenu
extends Control
## Presents the shared Soulmate run summary and returns the party to the hub.

signal hub_requested

var stats: Dictionary = {}


func _ready() -> void:
	var background := TextureRect.new()
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.texture = load("res://assets/backgrounds/bg_mode_menu.png")
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 10)
	panel.add_child(column)

	var title := Label.new()
	title.text = "SOULMATES"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override(&"font_size", 18)
	title.add_theme_color_override(&"font_color", Color(0.95, 0.62, 0.48))
	column.add_child(title)

	var tenths := maxi(0, roundi(float(stats.get("time_seconds", 0.0)) * 10.0))
	var elapsed := "%02d:%02d.%d" % [tenths / 600, (tenths / 10) % 60, tenths % 10]
	for line: String in [
		"All %d levels completed" % int(stats.get("levels", 0)),
		"Time: %s" % elapsed,
		"Knockouts: %d" % int(stats.get("deaths", 0)),
		"Enemies defeated: %d" % int(stats.get("enemies_defeated", 0)),
	]:
		var label := Label.new()
		label.text = line
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		column.add_child(label)

	var hub_button := Button.new()
	hub_button.text = "Return to hub"
	hub_button.custom_minimum_size = Vector2(150, 30)
	hub_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	hub_button.pressed.connect(hub_requested.emit)
	column.add_child(hub_button)
	hub_button.grab_focus()
