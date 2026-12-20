class_name WaveHud
extends Control
## Wave number, enemies left, run level, the cards held and the element special's cooldown.
## Presentation only: the mode pushes values in, it never changes anything.

const FONT_SIZE := 8

var _wave_label: Label
var _run_label: Label
var _cards_label: Label
var _banner: Label
var _prep_label: Label
var _banner_left: float = 0.0


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_wave_label = _make_label(Vector2(0, 4), HORIZONTAL_ALIGNMENT_CENTER)
	_wave_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_wave_label.custom_minimum_size = Vector2(160, 0)
	_wave_label.position = Vector2(-80, 4)
	_prep_label = _make_label(Vector2(0, 18), HORIZONTAL_ALIGNMENT_CENTER)
	_prep_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_prep_label.custom_minimum_size = Vector2(300, 0)
	_prep_label.position = Vector2(-150, 18)
	_prep_label.visible = false
	_run_label = _make_label(Vector2(6, 36), HORIZONTAL_ALIGNMENT_LEFT)
	_cards_label = _make_label(Vector2(6, 48), HORIZONTAL_ALIGNMENT_LEFT)
	_banner = _make_label(Vector2(0, 90), HORIZONTAL_ALIGNMENT_CENTER)
	_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_banner.custom_minimum_size = Vector2(300, 0)
	_banner.position = Vector2(-150, 90)
	_banner.visible = false


func _process(delta: float) -> void:
	if _banner_left > 0.0:
		_banner_left -= delta
		if _banner_left <= 0.0:
			_banner.visible = false


func update_run(wave: int, enemies_left: int, run_level: int, run_xp: int, xp_needed: int) -> void:
	_wave_label.text = "WAVE %d   ENEMIES %d" % [wave, enemies_left]
	_run_label.text = "CARD LV %d  (%d/%d)" % [run_level, run_xp, xp_needed]


## The preparation countdown between waves; hidden when `seconds_left` is 0.
## Only whoever may skip it is told how.
func update_prep(seconds_left: float, can_skip: bool) -> void:
	_prep_label.visible = seconds_left > 0.0
	_prep_label.text = "NEXT WAVE IN %d%s" % [ceili(seconds_left), "   E: SKIP" if can_skip else ""]


## Lists the cards held (and the special's cooldown) for the build.
func update_cards(build: RunBuild, special_cooldown_left: float) -> void:
	var lines: Array[String] = []
	if build.element != &"":
		var ready_text := "READY" if special_cooldown_left <= 0.0 else "%.1fs" % special_cooldown_left
		lines.append("%s %d/%d  %s" % [RunCatalog.card_name(build.element), build.element_level, RunCatalog.MAX_LEVEL, ready_text])
	for id: StringName in build.levels:
		lines.append("%s %d/%d" % [RunCatalog.card_name(id), build.levels[id], RunCatalog.MAX_LEVEL])
	lines.append("SLOTS %d/%d" % [build.slots_used(), build.slot_limit])
	_cards_label.text = "\n".join(lines)


## Shows a message in the middle; `seconds` of 0 keeps it until replaced.
func show_banner(text: String, seconds: float = 2.0) -> void:
	_banner.text = text
	_banner.visible = true
	_banner_left = seconds


func _make_label(at: Vector2, align: HorizontalAlignment) -> Label:
	var label := Label.new()
	label.position = at
	label.horizontal_alignment = align
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", FONT_SIZE)
	label.add_theme_constant_override("outline_size", 3)
	label.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 0.85))
	add_child(label)
	return label
