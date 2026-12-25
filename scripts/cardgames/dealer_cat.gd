class_name DealerCat
extends Sprite2D
## The dealer cat, seen from the front: a four-frame sheet (idle, blink, smug, shocked) from
## assets/cardgames/dealer_cat.png. Presentation only: the table view picks the mood, and the
## cat blinks now and then while idle.

enum Mood { IDLE, BLINK, SMUG, SHOCKED }

const BLINK_SECONDS := 0.12
const MIN_BLINK_GAP := 2.0
const MAX_BLINK_GAP := 5.0

const SHEET := preload("res://assets/cardgames/dealer_cat.png")
const MAX_HELD_CARDS := 5
const HELD_SCALE := 0.5
const HELD_STEP := 6.0
const HELD_TOP := 44.0
const FRAME_SIZE := Vector2(56, 64)

var _held: Array[Sprite2D] = []
var _count_label: Label
var _mood: Mood = Mood.IDLE
var _blink_gap_left: float = 3.0
var _blink_left: float = 0.0


## A front-view cat for another player, with its top-left corner at `top_left`.
static func make_opponent(top_left: Vector2, cat_scale: float) -> DealerCat:
	var cat := DealerCat.new()
	cat.texture = SHEET
	cat.hframes = 4
	cat.centered = false
	cat.position = top_left
	cat.scale = Vector2(cat_scale, cat_scale)
	return cat


## Shows up to MAX_HELD_CARDS of `textures` as a small fan held in front of the chest, with
## `count_text` (how many cards the cat really holds) written over the backs of the cards.
func hold_cards(textures: Array[Texture2D], count_text: String = "") -> void:
	for old in _held:
		old.queue_free()
	_held.clear()
	if _count_label != null:
		_count_label.queue_free()
		_count_label = null
	var shown := mini(textures.size(), MAX_HELD_CARDS)
	for i in shown:
		var card := Sprite2D.new()
		card.texture = textures[i]
		card.scale = Vector2(HELD_SCALE, HELD_SCALE)
		var spread := float(i) - (shown - 1) / 2.0
		card.position = FRAME_SIZE * Vector2(0.5, 0.0) + Vector2(spread * HELD_STEP, HELD_TOP - absf(spread) * 1.5)
		card.rotation = spread * 0.18
		add_child(card)
		_held.append(card)
	if shown > 0 and not count_text.is_empty():
		_count_label = _make_count_label(count_text)
		add_child(_count_label)


## A label that keeps its own pixel size however much the cat is scaled, centred on the fan.
func _make_count_label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.size = Vector2(24, 10)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.scale = Vector2.ONE / scale
	label.position = FRAME_SIZE * Vector2(0.5, 0.0) + Vector2(0.0, HELD_TOP) - label.size * label.scale / 2.0
	label.z_index = 2
	label.add_theme_color_override("font_color", Color(1, 0.95, 0.75))
	label.add_theme_color_override("font_outline_color", Color(0.1, 0.06, 0.04))
	label.add_theme_constant_override("outline_size", 4)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


func _ready() -> void:
	frame = Mood.IDLE


func set_mood(mood: Mood) -> void:
	_mood = mood
	_blink_left = 0.0
	frame = mood


func _process(delta: float) -> void:
	if _mood != Mood.IDLE:
		return
	if _blink_left > 0.0:
		_blink_left -= delta
		if _blink_left <= 0.0:
			frame = Mood.IDLE
		return
	_blink_gap_left -= delta
	if _blink_gap_left <= 0.0:
		_blink_gap_left = randf_range(MIN_BLINK_GAP, MAX_BLINK_GAP)
		_blink_left = BLINK_SECONDS
		frame = Mood.BLINK
