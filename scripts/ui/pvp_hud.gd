class_name PvpHud
extends Control
## Shows every fighter's name and remaining lives (hearts) and the result banner of a PvP
## match. Presentation only: PvpMatch tells it what to show.

const HEART: Texture2D = preload("res://assets/ui/icon_heart.png")
const ROW_HEIGHT := 16.0
const NAME_WIDTH := 100.0
const HEART_STEP := 15.0
const LOST_HEART := Color(1.0, 1.0, 1.0, 0.18)

var _names: Array[String] = []
var _colors: Array[Color] = []
var _lives: Array[int] = []
var _max_lives: int = 3

var _banner: Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var settings := LabelSettings.new()
	settings.font_size = 16
	settings.outline_size = 4
	settings.outline_color = Color(0.05, 0.08, 0.09)
	_banner = Label.new()
	_banner.label_settings = settings
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_banner.grow_vertical = Control.GROW_DIRECTION_BOTH
	_banner.visible = false
	add_child(_banner)


## One entry per fighter, in the same order later used by `set_lives`.
func setup(names: Array[String], colors: Array[Color], max_lives: int) -> void:
	_names = names
	_colors = colors
	_max_lives = max_lives
	_lives.clear()
	for _name in names:
		_lives.append(max_lives)
	queue_redraw()


func set_lives(index: int, lives: int) -> void:
	_lives[index] = lives
	queue_redraw()


func show_banner(text: String, color: Color) -> void:
	_banner.text = text
	_banner.label_settings.font_color = color
	_banner.visible = true


func _draw() -> void:
	var font := get_theme_default_font()
	var row_width := NAME_WIDTH + _max_lives * HEART_STEP
	var left := floorf((size.x - row_width) * 0.5)
	for i in _names.size():
		var top := 6.0 + i * ROW_HEIGHT
		draw_string(font, Vector2(left, top + 10.0), _names[i].to_upper(), HORIZONTAL_ALIGNMENT_LEFT, NAME_WIDTH - 4.0, 8, _colors[i])
		for life in _max_lives:
			var heart_tint := Color.WHITE if life < _lives[i] else LOST_HEART
			draw_texture(HEART, Vector2(left + NAME_WIDTH + life * HEART_STEP, top), heart_tint)
