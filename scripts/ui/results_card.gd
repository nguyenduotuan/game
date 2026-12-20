class_name ResultsCard
extends PanelContainer
## One player's column on the results screen: their cat resting on a mossy stone under a soft
## glow, their name, then their numbers. Presentation only. Set the fields before adding the
## card to the tree; ResultsMenu does that and picks the `layout` for the player count.
##
## `layout` keys: card_width, cat_scale, margin, stacked (value above its label instead of
## beside it), name_font, label_font, value_font.

const BACK := Color(0.043, 0.098, 0.098, 0.86)
const MOSS := Color(0.29, 0.6, 0.353)
const RUNE := Color(0.525, 0.753, 0.424)
const AMBER := Color(0.957, 0.635, 0.349)
const DIM := Color(0.72, 0.78, 0.72)
const VALUE_COLOR := Color(0.91, 0.94, 0.847)
const PLATFORM_POINTS := [
	Vector2(-24, 0), Vector2(-21, -3), Vector2(-14, -5), Vector2(14, -5),
	Vector2(21, -3), Vector2(24, 0), Vector2(21, 3), Vector2(14, 5),
	Vector2(-14, 5), Vector2(-21, 3),
]
const BORDER_WIDTH := 2
const FADE_IN_SECONDS := 0.35

var entry: ResultsEntry
## The stat values of this player (a MatchStats.totals entry).
var values: Dictionary = {}
## [label, key] pairs, in the order they are listed.
var columns: Array = []
var layout: Dictionary = {}
## Small line between the cat and the name ("WINNER", "YOU" or empty).
var tag: String = ""
var highlighted: bool = false
## Stat keys in which this player leads everybody (shown in amber).
var best_keys: Array[String] = []
var face_left: bool = false
## Seconds before the card fades in, so a row of cards appears one after the other.
var delay: float = 0.0


## 1234 -> "1234"; 12345 -> "12K", so a number always fits a narrow card.
static func format_value(value: float) -> String:
	var rounded := roundi(value)
	return "%dK" % (rounded / 1000) if rounded >= 10000 else str(rounded)


func _ready() -> void:
	var margin: int = layout["margin"]
	var inner_width: float = float(layout["card_width"]) - 2.0 * (margin + BORDER_WIDTH)
	custom_minimum_size.x = layout["card_width"]
	add_theme_stylebox_override(&"panel", _make_style(margin))
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 2)
	add_child(column)
	column.add_child(_make_stage(inner_width))
	column.add_child(_make_label(tag if not tag.is_empty() else " ", 6, AMBER if highlighted else RUNE, inner_width))
	column.add_child(_make_label(entry.display_name, layout["name_font"], entry.color, inner_width))
	column.add_child(_make_divider(inner_width))
	for column_info: Array in columns:
		column.add_child(_make_stat(column_info[0], values.get(column_info[1], 0), column_info[1] in best_keys, inner_width))
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, FADE_IN_SECONDS).set_delay(delay)


func _make_style(margin: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = BACK
	style.set_border_width_all(BORDER_WIDTH)
	style.border_color = AMBER if highlighted else MOSS
	style.set_content_margin_all(margin)
	style.anti_aliasing = false
	if highlighted:
		style.shadow_color = Color(AMBER, 0.3)
		style.shadow_size = 4
	return style


func _make_stage(inner_width: float) -> Control:
	var scale_factor: float = layout["cat_scale"]
	var cell := CatAnimator.CELL_SIZE
	var stage := Control.new()
	stage.custom_minimum_size = Vector2(inner_width, cell.y * scale_factor + 16.0)
	var center_x := inner_width * 0.5
	var feet_y := stage.custom_minimum_size.y - 11.0
	var accent := entry.race.accent
	# Three stacked ellipses give a stepped, pixel-art aura rather than a smooth gradient.
	for step in 3:
		var aura := Polygon2D.new()
		aura.polygon = _ellipse(Vector2(inner_width * (0.46 - 0.1 * step), cell.y * scale_factor * (0.55 - 0.12 * step)))
		aura.position = Vector2(center_x, feet_y - cell.y * scale_factor * 0.5)
		aura.color = Color(accent, 0.1)
		stage.add_child(aura)
	var platform_scale := minf(scale_factor, inner_width / 52.0)
	var shadow := Polygon2D.new()
	shadow.polygon = PackedVector2Array(PLATFORM_POINTS)
	shadow.scale = Vector2.ONE * platform_scale
	shadow.position = Vector2(center_x, feet_y + 2.0)
	shadow.color = Color(0.03, 0.06, 0.06)
	stage.add_child(shadow)
	var platform := Polygon2D.new()
	platform.polygon = PackedVector2Array(PLATFORM_POINTS)
	platform.scale = Vector2.ONE * platform_scale
	platform.position = Vector2(center_x, feet_y)
	platform.color = accent.darkened(0.2) if highlighted else MOSS
	stage.add_child(platform)
	var cat := AnimatedSprite2D.new()
	cat.sprite_frames = CatAnimator.build_frames(entry.race.sheet)
	cat.scale = Vector2.ONE * scale_factor
	cat.flip_h = face_left
	cat.position = Vector2(center_x, feet_y - cell.y * scale_factor * 0.5)
	stage.add_child(cat)
	cat.play(&"idle" if highlighted else &"sit_idle")
	return stage


func _make_label(text: String, font_size: int, color: Color, width: float) -> Label:
	var label := Label.new()
	label.text = text
	label.custom_minimum_size.x = width
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", color)
	return label


func _make_divider(width: float) -> Control:
	var line := ColorRect.new()
	line.custom_minimum_size = Vector2(width, 1.0)
	line.color = Color(MOSS, 0.7)
	return line


func _make_stat(label_text: String, value: Variant, best: bool, width: float) -> Control:
	var value_color := AMBER if best else VALUE_COLOR
	var value_label := _make_label(format_value(float(value)), layout["value_font"], value_color, 0.0)
	var name_label := _make_label(label_text, layout["label_font"], DIM, 0.0)
	# Numbers and stat names must never be trimmed away (only player names may be).
	value_label.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	name_label.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	if layout["stacked"]:
		var box := VBoxContainer.new()
		box.add_theme_constant_override(&"separation", 0)
		box.custom_minimum_size.x = width
		box.add_child(value_label)
		box.add_child(name_label)
		return box
	var row := HBoxContainer.new()
	row.custom_minimum_size.x = width
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(name_label)
	row.add_child(value_label)
	return row


static func _ellipse(radii: Vector2) -> PackedVector2Array:
	var points := PackedVector2Array()
	for step in 20:
		var angle := TAU * step / 20.0
		points.append(Vector2(cos(angle) * radii.x, sin(angle) * radii.y))
	return points
