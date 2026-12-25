class_name ProgressionMenu
extends Control
## The level reward track (LevelRewards): one card per level, claimed / claimable /
## locked, with empty cards kept for future rewards. Presentation only: CLAIM emits
## `level_claimed`; Main applies it to the profile and saves, then the card animates.

signal level_claimed(level: int)
signal back_requested

const CARD_SIZE := Vector2(66, 104)
const WOOD := Color(0.243, 0.141, 0.078, 0.95)
const WOOD_DARK := Color(0.102, 0.063, 0.043, 0.9)
const EDGE := Color(0.478, 0.29, 0.149)
const AMBER := Color(0.957, 0.635, 0.349)
const PARCHMENT := Color(0.851, 0.729, 0.541)
const DIM := Color(0.45, 0.4, 0.36)
const RUNE := Color(0.47, 1.0, 0.86)
const STAR_ICON: Texture2D = preload("res://assets/ui/mode_menu/emblem_star.png")
const LOCK_ICON: Texture2D = preload("res://assets/ui/mode_menu/emblem_lock.png")

## Set by Main before the menu enters the tree.
var profile: PlayerProfile

var _cards: Dictionary = {}

@onready var _track: HBoxContainer = %Track
@onready var _scroll: ScrollContainer = %Scroll
@onready var _level_label: Label = %LevelLabel
@onready var _xp_bar: PixelBar = %XpBar
@onready var _back_button: Button = %BackButton
@onready var _fx: Node2D = %Fx


func _ready() -> void:
	_back_button.pressed.connect(back_requested.emit)
	_level_label.text = "LEVEL %d" % profile.level
	var needed := CatVitals.xp_needed_for(profile.level)
	_xp_bar.fill_color = AMBER
	_xp_bar.low_threshold = 0.0
	_xp_bar.text = "%d/%d" % [profile.xp, needed]
	_xp_bar.set_ratio(float(profile.xp) / maxf(1.0, needed))
	for level in range(1, LevelRewards.TRACK_LENGTH + 1):
		var card := _build_card(level)
		_track.add_child(card)
		_cards[level] = card
		# Cards deal in from below one after another.
		card.modulate.a = 0.0
		var tween := create_tween().set_parallel()
		tween.tween_property(card, "modulate:a", 1.0, 0.25).set_delay(0.04 * level)
	_scroll_to_focus.call_deferred()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		back_requested.emit()


## Scrolls to the first claimable card, else the current level, and focuses it.
func _scroll_to_focus() -> void:
	var claimable := LevelRewards.claimable_levels(profile)
	var level: int = claimable[0] if not claimable.is_empty() else mini(profile.level, LevelRewards.TRACK_LENGTH)
	var card: Control = _cards[level]
	var target := int(card.position.x + CARD_SIZE.x / 2.0 - _scroll.size.x / 2.0)
	create_tween().tween_property(_scroll, "scroll_horizontal", maxi(0, target), 0.6) \
			.set_delay(0.3).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	var claim := card.find_child("Claim", true, false) as Button
	(claim if claim != null else _back_button).grab_focus()


func _state(level: int) -> StringName:
	if not LevelRewards.has_reward(level):
		return &"empty"
	if profile.claimed_levels.has(level):
		return &"claimed"
	return &"claimable" if level <= profile.level else &"locked"


func _build_card(level: int) -> Control:
	var state := _state(level)
	var card := PanelContainer.new()
	card.custom_minimum_size = CARD_SIZE
	card.pivot_offset = CARD_SIZE / 2.0
	card.add_theme_stylebox_override(&"panel", _card_style(state, level == profile.level))
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 2)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(column)
	column.add_child(_label("LV %d" % level, 8, AMBER if level <= profile.level else DIM))
	var rewards := LevelRewards.rewards_at(level)
	var art := Control.new()
	art.custom_minimum_size = Vector2(CARD_SIZE.x - 8, 34)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(art)
	if rewards.is_empty():
		var unknown := _label("?", 16, DIM.darkened(0.3))
		unknown.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		unknown.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		art.add_child(unknown)
		column.add_child(_label("SOON", 6, DIM))
	else:
		_add_reward_art(art, rewards[0], state)
		for reward in rewards:
			var text := _label(LevelRewards.describe(reward).replace(" ", "\n"), 6, PARCHMENT if state != &"locked" else DIM)
			column.add_child(text)
	match state:
		&"claimable":
			var claim := Button.new()
			claim.name = "Claim"
			claim.text = "CLAIM"
			claim.add_theme_font_size_override(&"font_size", 6)
			claim.pressed.connect(_on_claim_pressed.bind(level))
			column.add_child(claim)
			_pulse(card)
		&"claimed":
			column.add_child(_label("CLAIMED", 6, RUNE))
		&"locked":
			var lock := TextureRect.new()
			lock.texture = LOCK_ICON
			lock.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
			lock.custom_minimum_size = Vector2(0, 10)
			lock.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			lock.modulate = DIM
			column.add_child(lock)
	return card


func _add_reward_art(art: Control, reward: Dictionary, state: StringName) -> void:
	var center := Vector2(art.custom_minimum_size.x / 2.0, 22)
	if reward["kind"] == LevelRewards.KIND_CLASS:
		var sprite := AnimatedSprite2D.new()
		sprite.sprite_frames = CatAnimator.build_frames((reward["race"] as CatRace).sheet)
		sprite.position = center
		sprite.play(&"idle" if state != &"claimed" else &"sit_idle")
		if state == &"locked":
			sprite.modulate = Color(0.12, 0.12, 0.16)
		art.add_child(sprite)
	else:
		var star := Sprite2D.new()
		star.texture = STAR_ICON
		star.position = center - Vector2(0, 4)
		star.scale = Vector2(0.75, 0.75)
		if state == &"locked":
			star.modulate = Color(0.25, 0.22, 0.2)
		art.add_child(star)


func _card_style(state: StringName, current: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = WOOD if state in [&"claimable", &"claimed"] else WOOD_DARK
	style.set_border_width_all(2)
	style.border_color = {&"claimable": AMBER, &"claimed": RUNE.darkened(0.35)}.get(state, EDGE)
	if current:
		style.border_color = style.border_color.lightened(0.3)
		style.set_border_width_all(3)
	style.set_content_margin_all(4)
	style.shadow_color = Color(0, 0, 0, 0.45)
	style.shadow_offset = Vector2(2, 2)
	style.anti_aliasing = false
	return style


func _label(text: String, font_size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _pulse(card: Control) -> void:
	var tween := card.create_tween().set_loops()
	tween.tween_property(card, "scale", Vector2(1.05, 1.05), 0.55).set_trans(Tween.TRANS_SINE)
	tween.tween_property(card, "scale", Vector2.ONE, 0.55).set_trans(Tween.TRANS_SINE)
	card.set_meta(&"pulse", tween)


func _on_claim_pressed(level: int) -> void:
	level_claimed.emit(level)
	if not profile.claimed_levels.has(level):
		return
	var old: Control = _cards[level]
	(old.get_meta(&"pulse") as Tween).kill()
	var burst_at := old.get_global_rect().get_center()
	# Pop and flash, then swap in the claimed card.
	var tween := create_tween()
	tween.tween_property(old, "scale", Vector2(1.25, 1.25), 0.12).set_trans(Tween.TRANS_BACK)
	tween.parallel().tween_property(old, "modulate", Color(2.2, 2.0, 1.4), 0.12)
	tween.tween_callback(func() -> void:
		_burst(burst_at)
		var fresh := _build_card(level)
		var index := old.get_index()
		_track.remove_child(old)
		old.queue_free()
		_track.add_child(fresh)
		_track.move_child(fresh, index)
		_cards[level] = fresh
		fresh.scale = Vector2(1.25, 1.25)
		fresh.modulate = Color(2.0, 2.0, 1.6)
		var settle := fresh.create_tween().set_parallel()
		settle.tween_property(fresh, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		settle.tween_property(fresh, "modulate", Color.WHITE, 0.4)
		_float_text(burst_at, LevelRewards.describe(LevelRewards.rewards_at(level)[0]))
		_scroll_to_focus())


## A one-shot spray of sparks and rune motes at `at` (global position).
func _burst(at: Vector2) -> void:
	for color in [AMBER, RUNE]:
		var sparks := CPUParticles2D.new()
		sparks.global_position = at
		sparks.one_shot = true
		sparks.explosiveness = 0.9
		sparks.amount = 24
		sparks.lifetime = 0.9
		sparks.spread = 180.0
		sparks.initial_velocity_min = 30.0
		sparks.initial_velocity_max = 90.0
		sparks.gravity = Vector2(0, 60)
		sparks.scale_amount_min = 1.0
		sparks.scale_amount_max = 2.0
		sparks.color = color
		_fx.add_child(sparks)
		sparks.emitting = true
		sparks.finished.connect(sparks.queue_free)


func _float_text(at: Vector2, text: String) -> void:
	var label := _label("UNLOCKED!\n" + text, 8, AMBER)
	label.add_theme_color_override(&"font_outline_color", Color(0.18, 0.11, 0.063))
	label.add_theme_constant_override(&"outline_size", 4)
	add_child(label)
	label.reset_size()
	label.global_position = at - Vector2(label.size.x / 2.0, 70)
	var tween := label.create_tween().set_parallel()
	tween.tween_property(label, "position:y", label.position.y - 24.0, 1.4).set_trans(Tween.TRANS_SINE)
	tween.tween_property(label, "modulate:a", 0.0, 0.6).set_delay(0.8)
	tween.chain().tween_callback(label.queue_free)
