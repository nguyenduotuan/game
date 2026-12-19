class_name PixelBar
extends Control
## Slim pixel-art bar in the style of a Pokemon HP bar: dark frame, shaded fill,
## optional orange tag and small pixel text. It draws a value; it knows nothing
## about gameplay. A pale "trail" lingers when the value drops, then slides down.

const GLYPHS := {
	"0": ["111", "101", "101", "101", "111"],
	"1": ["010", "110", "010", "010", "111"],
	"2": ["111", "001", "111", "100", "111"],
	"3": ["111", "001", "111", "001", "111"],
	"4": ["101", "101", "111", "001", "001"],
	"5": ["111", "100", "111", "001", "111"],
	"6": ["111", "100", "111", "101", "111"],
	"7": ["111", "001", "010", "010", "010"],
	"8": ["111", "101", "111", "101", "111"],
	"9": ["111", "101", "111", "001", "111"],
	"/": ["001", "001", "010", "100", "100"],
	" ": ["000", "000", "000", "000", "000"],
	"E": ["111", "100", "110", "100", "111"],
	"X": ["101", "101", "010", "101", "101"],
	"P": ["111", "101", "111", "100", "100"],
	"H": ["101", "101", "111", "101", "101"],
	"L": ["100", "100", "100", "100", "111"],
	"V": ["101", "101", "101", "101", "010"],
}
const GLYPH_STEP := 4

@export var fill_color: Color = Color(0.45, 0.8, 0.4)
## Colour used once the bar is at or below `low_threshold`.
@export var low_color: Color = Color(0.9, 0.25, 0.22)
@export_range(0.0, 1.0) var low_threshold: float = 0.25
@export var back_color: Color = Color(0.16, 0.2, 0.22)
@export var border_color: Color = Color(0.06, 0.09, 0.1)
@export var alert_color: Color = Color(0.95, 0.3, 0.25)
@export var trail_color: Color = Color(0.96, 0.92, 0.8)
@export var tag_color: Color = Color(0.93, 0.6, 0.14)
## Orange label at the left end, e.g. "HP". It is drawn in the first `indent` pixels.
@export var tag: String = ""
## Space reserved on the left so bars with and without a tag line up.
@export var indent: int = 0
## Faint text inside the bar, left aligned (e.g. "EXP").
@export var caption: String = ""
## Text inside the bar, right aligned (e.g. "119/119").
@export var text: String = "":
	set(value):
		text = value
		queue_redraw()
## While true the border flashes, e.g. when starving.
@export var alert: bool = false:
	set(value):
		alert = value
		queue_redraw()

var _value: float = 1.0
var _trail: float = 1.0
var _has_value: bool = false


## `ratio` is 0..1.
func set_ratio(ratio: float) -> void:
	_value = clampf(ratio, 0.0, 1.0)
	if _value >= _trail or not _has_value:
		_has_value = true
		_trail = _value
	queue_redraw()


func _process(delta: float) -> void:
	if _trail > _value:
		_trail = move_toward(_trail, _value, 0.35 * delta)
		queue_redraw()
	elif alert:
		queue_redraw() # keeps the border flashing


func _draw() -> void:
	var width := int(size.x)
	var height := int(size.y)
	var flash_on := alert and int(Time.get_ticks_msec() / 300) % 2 == 0
	var frame := Rect2(indent, 0, width - indent, height)
	_draw_pill(frame, alert_color if flash_on else border_color)
	var inner := frame.grow(-1)
	_draw_pill(inner, back_color)
	_draw_fill(inner, _trail, trail_color)
	_draw_fill(inner, _value, low_color if _value <= low_threshold else fill_color)
	if tag != "":
		_draw_tag(height)
	var text_y := inner.position.y + floorf((inner.size.y - 5.0) / 2.0)
	if caption != "":
		_draw_text(caption, Vector2(inner.position.x + 2, text_y), Color(1, 1, 1, 0.55), false)
	if text != "":
		var text_x := inner.end.x - 2.0 - (text.length() * GLYPH_STEP - 1)
		_draw_text(text, Vector2(text_x, text_y), Color.WHITE, true)


## Rectangle with its four corner pixels cut off, so ends look rounded.
func _draw_pill(rect: Rect2, color: Color) -> void:
	draw_rect(Rect2(rect.position + Vector2(1, 0), rect.size - Vector2(2, 0)), color)
	draw_rect(Rect2(rect.position + Vector2(0, 1), rect.size - Vector2(0, 2)), color)


func _draw_fill(inner: Rect2, ratio: float, color: Color) -> void:
	var fill_width := int(roundf(inner.size.x * ratio))
	if fill_width <= 0:
		return
	var h := int(inner.size.y)
	var area := Rect2(inner.position, Vector2(fill_width, h))
	_draw_pill(area, color)
	# Light top band and darker lower third, like the reference bars.
	if h >= 4:
		draw_rect(Rect2(area.position + Vector2(1, 0), Vector2(maxf(fill_width - 2, 1), 1)), color.lightened(0.4))
		var low_rows := maxi(h / 3, 1)
		draw_rect(Rect2(area.position + Vector2(1, h - low_rows), Vector2(maxf(fill_width - 2, 1), low_rows)), color.darkened(0.25))


func _draw_tag(height: int) -> void:
	var rect := Rect2(0, 0, indent + 1, height)
	_draw_pill(rect, border_color)
	_draw_pill(rect.grow(-1), tag_color)
	draw_rect(Rect2(2, 1, indent - 3, 1), tag_color.lightened(0.4))
	var y := floorf((height - 5.0) / 2.0)
	_draw_text(tag, Vector2(floorf((indent + 1 - (tag.length() * GLYPH_STEP - 1)) / 2.0), y), border_color, false)


func _draw_text(value: String, pos: Vector2, color: Color, shadow: bool) -> void:
	if shadow:
		_draw_glyphs(value, pos + Vector2(1, 1), border_color)
	_draw_glyphs(value, pos, color)


func _draw_glyphs(value: String, pos: Vector2, color: Color) -> void:
	for i in value.length():
		var rows: Array = GLYPHS.get(value[i], [])
		for row in rows.size():
			for col in 3:
				if rows[row][col] == "1":
					draw_rect(Rect2(pos.x + i * GLYPH_STEP + col, pos.y + row, 1, 1), color)
