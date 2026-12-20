class_name RaceSelectMenu
extends Control
## Race selection shown when entering a game mode. Presentation only: it lists the
## playable races, shows the highlighted race's stats, abilities and passive, and
## forwards the intent as signals (`race_selected`, `back_requested`). Main decides what
## happens next.
##
## Races the profile has not unlocked (LevelRewards) are shown dark with their unlock
## level and cannot be chosen.
##
## Selecting is two steps so touch players can read before committing: tapping a race
## shows it, then CHOOSE confirms. Moving the keyboard focus also shows a race.

signal race_selected(race: CatRace)
signal back_requested

const STAT_NAMES: Array[String] = ["STR", "DEX", "DEF", "SPD"]
const DIM := Color(0.72, 0.78, 0.72)
const SLOT_COLUMN_WIDTH := 56.0
const PLATFORM_COLOR := Color(0.29, 0.6, 0.35)
const PLATFORM_POINTS := [
	Vector2(-24, 0), Vector2(-21, -3), Vector2(-14, -5), Vector2(14, -5),
	Vector2(21, -3), Vector2(24, 0), Vector2(21, 3), Vector2(14, 5),
	Vector2(-14, 5), Vector2(-21, 3),
]

var selected: CatRace
## Set by Main before the menu enters the tree; null shows every race unlocked.
var profile: PlayerProfile

var _buttons: Array[Button] = []
var _platforms: Array[Polygon2D] = []
var _stat_bars: Array[PixelBar] = []

@onready var _race_list: HBoxContainer = %RaceList
@onready var _choose_button: Button = %ChooseButton
@onready var _back_button: Button = %BackButton
@onready var _portrait: AnimatedSprite2D = %Portrait
@onready var _name_label: Label = %NameLabel
@onready var _archetype_label: Label = %ArchetypeLabel
@onready var _description_label: Label = %DescriptionLabel
@onready var _stats_grid: GridContainer = %Stats
@onready var _abilities_box: VBoxContainer = %Abilities
@onready var _passive_name: Label = %PassiveName
@onready var _passive_description: Label = %PassiveDescription


## The one-line numbers shown beside an ability: its damage or block, then the cooldown.
static func ability_info(ability: CatAbility) -> String:
	var effect := "-"
	if ability.kind == CatAbility.Kind.GUARD:
		effect = "%d%% BLOCK" % roundi(ability.guard_reduction * 100.0)
	elif ability.damage > 0.0:
		effect = "%d DMG" % roundi(ability.damage)
	return "%s  %.1fs" % [effect, ability.cooldown]


func _ready() -> void:
	for stat_name in STAT_NAMES:
		_add_stat_row(stat_name)
	var group := ButtonGroup.new()
	for race in RaceCatalog.RACES:
		_add_race_button(race, group)
	_choose_button.pressed.connect(_confirm)
	_back_button.pressed.connect(back_requested.emit)
	select_race(RaceCatalog.RACES[0])
	_buttons[0].grab_focus()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		back_requested.emit()


## Shows `race` and marks it in the list.
func select_race(race: CatRace) -> void:
	selected = race
	_buttons[RaceCatalog.RACES.find(race)].set_pressed_no_signal(true)
	for i in _platforms.size():
		var shown := RaceCatalog.RACES[i]
		var base := PLATFORM_COLOR if is_unlocked(shown) else PLATFORM_COLOR.darkened(0.6)
		_platforms[i].color = race.accent if shown == race and is_unlocked(shown) else base
	_name_label.text = race.display_name
	_name_label.add_theme_color_override(&"font_color", race.accent)
	_archetype_label.text = race.archetype
	_description_label.text = race.description
	_portrait.sprite_frames = CatAnimator.build_frames(race.sheet)
	_portrait.play(&"idle")
	var points: Array[int] = [race.stats.strength, race.stats.dexterity, race.stats.defense, race.stats.speed]
	for i in _stat_bars.size():
		_stat_bars[i].fill_color = race.accent
		_stat_bars[i].text = str(points[i])
		_stat_bars[i].set_ratio(float(points[i]) / CatStats.MAX_POINTS)
	_rebuild_abilities(race)
	_passive_name.text = race.passive.display_name
	_passive_name.add_theme_color_override(&"font_color", race.accent)
	_passive_description.text = race.passive.description
	var unlocked := is_unlocked(race)
	_choose_button.disabled = not unlocked
	_choose_button.text = "Choose" if unlocked else "Locked - Lv %d" % race.unlock_level


func is_unlocked(race: CatRace) -> bool:
	return profile == null or LevelRewards.is_race_unlocked(profile, race)


func _confirm() -> void:
	if is_unlocked(selected):
		race_selected.emit(selected)


func _add_stat_row(stat_name: String) -> void:
	var label := Label.new()
	label.text = stat_name
	label.custom_minimum_size.x = 26.0
	_stats_grid.add_child(label)
	var bar := PixelBar.new()
	bar.custom_minimum_size = Vector2(54.0, 8.0)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.low_threshold = 0.0
	_stats_grid.add_child(bar)
	_stat_bars.append(bar)


func _add_race_button(race: CatRace, group: ButtonGroup) -> void:
	var button := Button.new()
	button.toggle_mode = true
	button.button_group = group
	button.custom_minimum_size = Vector2(76.0, 48.0)
	button.tooltip_text = race.display_name
	var empty_style := StyleBoxEmpty.new()
	for style in [&"normal", &"hover", &"pressed", &"hover_pressed", &"focus"]:
		button.add_theme_stylebox_override(style, empty_style)
	var content := VBoxContainer.new()
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_theme_constant_override(&"separation", 0)
	var stage := Control.new()
	stage.custom_minimum_size = Vector2(76.0, 36.0)
	stage.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var shadow := Polygon2D.new()
	shadow.polygon = PackedVector2Array(PLATFORM_POINTS)
	shadow.position = Vector2(38, 32)
	shadow.color = Color(0.07, 0.13, 0.12)
	stage.add_child(shadow)
	var platform := Polygon2D.new()
	platform.polygon = PackedVector2Array(PLATFORM_POINTS)
	platform.position = Vector2(38, 30)
	platform.color = PLATFORM_COLOR
	stage.add_child(platform)
	_platforms.append(platform)
	var sprite := AnimatedSprite2D.new()
	sprite.name = "CatSprite"
	sprite.position = Vector2(38, 18)
	sprite.sprite_frames = CatAnimator.build_frames(race.sheet)
	sprite.play(&"idle")
	stage.add_child(sprite)
	content.add_child(stage)
	var label := Label.new()
	label.text = race.display_name if is_unlocked(race) else "LOCKED LV %d" % race.unlock_level
	if not is_unlocked(race):
		sprite.modulate = Color(0.12, 0.12, 0.16)
		platform.color = PLATFORM_COLOR.darkened(0.6)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override(&"font_size", 6)
	label.add_theme_color_override(&"font_color", race.accent.lightened(0.2))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(label)
	button.add_child(content)
	button.focus_entered.connect(select_race.bind(race))
	button.pressed.connect(_on_race_pressed.bind(race))
	_race_list.add_child(button)
	_buttons.append(button)
	_animate_roster_cat(sprite, _buttons.size() * 0.2)


func _animate_roster_cat(sprite: AnimatedSprite2D, delay: float) -> void:
	var tween := create_tween().set_loops()
	tween.tween_interval(delay + 0.8)
	tween.tween_callback(func() -> void:
		sprite.flip_h = false
		sprite.play(&"walk"))
	tween.tween_property(sprite, "position:x", 44.0, 0.9)
	tween.tween_callback(func() -> void: sprite.play(&"idle"))
	tween.tween_interval(0.8)
	tween.tween_callback(func() -> void:
		sprite.flip_h = true
		sprite.play(&"walk"))
	tween.tween_property(sprite, "position:x", 32.0, 1.8)
	tween.tween_callback(func() -> void: sprite.play(&"idle"))
	tween.tween_interval(0.8)
	tween.tween_callback(func() -> void:
		sprite.flip_h = false
		sprite.play(&"walk"))
	tween.tween_property(sprite, "position:x", 38.0, 0.9)
	tween.tween_callback(func() -> void: sprite.play(&"idle"))


func _on_race_pressed(race: CatRace) -> void:
	select_race(race)
	_choose_button.grab_focus()


func _rebuild_abilities(race: CatRace) -> void:
	for child in _abilities_box.get_children():
		_abilities_box.remove_child(child)
		child.queue_free()
	for slot in CatAbilities.SLOT_COUNT:
		var ability := race.ability_for(slot)
		if ability != null:
			_abilities_box.add_child(_make_ability_row(ability, race.accent))


func _make_ability_row(ability: CatAbility, accent: Color) -> Control:
	var row := VBoxContainer.new()
	row.add_theme_constant_override(&"separation", 0)
	var header := HBoxContainer.new()
	header.add_theme_constant_override(&"separation", 0)
	var slot_label := Label.new()
	slot_label.text = ability.slot_label()
	slot_label.custom_minimum_size.x = SLOT_COLUMN_WIDTH
	slot_label.add_theme_color_override(&"font_color", ability.color)
	header.add_child(slot_label)
	var name_label := Label.new()
	name_label.text = ability.display_name
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(name_label)
	var info_label := Label.new()
	info_label.text = ability_info(ability)
	info_label.add_theme_color_override(&"font_color", accent)
	header.add_child(info_label)
	row.add_child(header)
	var description_row := HBoxContainer.new()
	var indent := Control.new()
	indent.custom_minimum_size.x = SLOT_COLUMN_WIDTH
	description_row.add_child(indent)
	var description := Label.new()
	description.text = ability.description
	description.add_theme_color_override(&"font_color", DIM)
	description_row.add_child(description)
	row.add_child(description_row)
	return row
