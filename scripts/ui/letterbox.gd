class_name Letterbox
extends Button
## The hub's mail button: a white envelope that glows on hover, with a badge counting the unread mail (level
## rewards, join requests). Presentation only: the hub sets the count and decides what
## pressing it opens. The envelope bobs while there is mail.

const PAPER := Color(1, 1, 1)
const FOLD := Color(0.62, 0.66, 0.74)
const GLOW := Color(1, 0.95, 0.7)
const FLAG := Color(0.86, 0.22, 0.2)
const ICON_SIZE := Vector2(18.0, 12.0)

var count: int = 0

var _bob: Tween


func _ready() -> void:
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(24.0, 20.0)
	flat = true
	for state: StringName in [&"normal", &"hover", &"pressed", &"focus"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)


func show_count(new_count: int) -> void:
	count = maxi(new_count, 0)
	queue_redraw()
	if _bob != null:
		_bob.kill()
		_bob = null
	pivot_offset = size / 2.0
	scale = Vector2.ONE
	if count > 0:
		_bob = create_tween().set_loops()
		_bob.tween_property(self, "scale", Vector2(1.1, 1.1), 0.5).set_trans(Tween.TRANS_SINE)
		_bob.tween_property(self, "scale", Vector2.ONE, 0.5).set_trans(Tween.TRANS_SINE)


## A white envelope that glows while hovered, with a red badge counting the unread mail.
func _draw() -> void:
	var o := ((size - ICON_SIZE) / 2.0).floor()
	if is_hovered():
		for grow in [4.0, 3.0, 2.0, 1.0]:
			draw_rect(Rect2(o - Vector2(grow, grow), ICON_SIZE + Vector2(grow, grow) * 2.0), Color(GLOW, 0.1 + 0.05 * (4.0 - grow)))
	draw_rect(Rect2(o, ICON_SIZE), PAPER)
	draw_rect(Rect2(o, ICON_SIZE), FOLD, false, 1.0)
	draw_polyline(PackedVector2Array([o + Vector2(0, 0), o + Vector2(9, 7), o + Vector2(18, 0)]), FOLD, 1.0)
	if count <= 0:
		return
	var centre := o + Vector2(ICON_SIZE.x, 0)
	draw_circle(centre, 5.0, FLAG)
	var font := get_theme_default_font()
	var label := str(mini(count, 9))
	var width := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 7).x
	draw_string(font, centre + Vector2(-width / 2.0, 2.5), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 7, Color.WHITE)
