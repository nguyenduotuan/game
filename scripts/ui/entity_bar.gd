class_name EntityBar
extends Node2D
## A very small health bar with status icons floating over one entity (cat, animal or enemy).
## Presentation only: it reads `health` and `max_health` from a health source every frame
## and the active status names from `statuses()` on an optional status source, so it also
## works on clients, where those numbers are mirrored from the host. It hides itself when the
## source is gone or out of health, or when the node in `hide_with` is not visible.
##
## Status ids drawn: &"burn", &"poison", &"slow", &"wet".

const BAR_HEIGHT := 2.0
const ICON_SIZE := 5.0
const ICON_GAP := 1.0
const BACK_COLOR := Color(0.05, 0.06, 0.08, 0.85)
const HIGH_COLOR := Color(0.45, 0.85, 0.4)
const MID_COLOR := Color(0.95, 0.8, 0.3)
const LOW_COLOR := Color(0.9, 0.3, 0.28)
const BURN_COLOR := Color(1.0, 0.55, 0.2)
const POISON_COLOR := Color(0.6, 0.9, 0.3)
const SLOW_COLOR := Color(0.55, 0.8, 1.0)
const WET_COLOR := Color(0.45, 0.7, 0.95)

@export var health_source: Node
@export var status_source: Node
## Total width of the bar in pixels.
@export var bar_width: float = 14.0
## Optional node whose visibility the bar follows (a mouse that is hidden in its hole).
@export var hide_with: CanvasItem

var _ratio: float = 1.0
var _statuses: Array = []


## Adds a bar to `entity`, centred `height` pixels above its origin (negative is up).
static func attach(entity: Node2D, source: Node, height: float, width: float = 14.0, statuses: Node = null) -> EntityBar:
	var bar := EntityBar.new()
	bar.health_source = source
	bar.status_source = statuses if statuses != null else source
	bar.bar_width = width
	bar.position = Vector2(0.0, height)
	entity.add_child(bar)
	return bar


func _ready() -> void:
	z_index = 19
	_refresh()


func _process(_delta: float) -> void:
	_refresh()


func _refresh() -> void:
	var ratio := -1.0
	if is_instance_valid(health_source):
		var maximum := float(health_source.get(&"max_health"))
		if maximum > 0.0:
			ratio = float(health_source.get(&"health")) / maximum
	var shown := ratio > 0.0 and (hide_with == null or hide_with.visible)
	visible = shown
	if not shown:
		return
	ratio = clampf(ratio, 0.0, 1.0)
	var statuses: Array = []
	if is_instance_valid(status_source) and status_source.has_method(&"statuses"):
		statuses = status_source.statuses()
	if not is_equal_approx(ratio, _ratio) or statuses != _statuses:
		_ratio = ratio
		_statuses = statuses
		queue_redraw()


func _draw() -> void:
	var left := -bar_width * 0.5
	draw_rect(Rect2(left - 1.0, -1.0, bar_width + 2.0, BAR_HEIGHT + 2.0), BACK_COLOR)
	var fill := Rect2(left, 0.0, bar_width * _ratio, BAR_HEIGHT)
	draw_rect(fill, _health_color())
	var x := bar_width * 0.5 + 2.0
	for status: StringName in _statuses:
		_draw_icon(status, Vector2(x, BAR_HEIGHT * 0.5 - ICON_SIZE * 0.5))
		x += ICON_SIZE + ICON_GAP


func _health_color() -> Color:
	if _ratio > 0.5:
		return HIGH_COLOR
	return MID_COLOR if _ratio > 0.25 else LOW_COLOR


## Draws one status icon with its top-left corner at `origin`; each fits in ICON_SIZE squared.
func _draw_icon(status: StringName, origin: Vector2) -> void:
	var s := ICON_SIZE
	match status:
		&"burn":
			draw_colored_polygon(PackedVector2Array([
				origin + Vector2(s * 0.5, 0.0), origin + Vector2(s * 0.85, s * 0.45), origin + Vector2(s, s * 0.75),
				origin + Vector2(s * 0.5, s), origin + Vector2(0.0, s * 0.75), origin + Vector2(s * 0.2, s * 0.4),
			]), BURN_COLOR)
			draw_rect(Rect2(origin + Vector2(s * 0.4, s * 0.6), Vector2(1.0, 2.0)), Color(1.0, 0.9, 0.5))
		&"poison":
			draw_rect(Rect2(origin + Vector2(1.0, 0.0), Vector2(s - 2.0, s)), POISON_COLOR)
			draw_rect(Rect2(origin + Vector2(0.0, 1.0), Vector2(s, s - 2.0)), POISON_COLOR)
			draw_rect(Rect2(origin + Vector2(1.0, 1.0), Vector2(1.0, 1.0)), BACK_COLOR)
			draw_rect(Rect2(origin + Vector2(s - 2.0, 1.0), Vector2(1.0, 1.0)), BACK_COLOR)
			draw_rect(Rect2(origin + Vector2(2.0, s - 1.0), Vector2(1.0, 1.0)), BACK_COLOR)
		&"slow":
			var center := origin + Vector2(s, s) * 0.5
			draw_line(center - Vector2(s * 0.5, 0.0), center + Vector2(s * 0.5, 0.0), SLOW_COLOR, 1.0)
			draw_line(center - Vector2(0.0, s * 0.5), center + Vector2(0.0, s * 0.5), SLOW_COLOR, 1.0)
			draw_line(center - Vector2(s, s) * 0.35, center + Vector2(s, s) * 0.35, SLOW_COLOR, 1.0)
			draw_line(center - Vector2(s, -s) * 0.35, center + Vector2(s, -s) * 0.35, SLOW_COLOR, 1.0)
		&"wet":
			draw_colored_polygon(PackedVector2Array([
				origin + Vector2(s * 0.5, 0.0), origin + Vector2(s, s * 0.65), origin + Vector2(s * 0.75, s),
				origin + Vector2(s * 0.25, s), origin + Vector2(0.0, s * 0.65),
			]), WET_COLOR)
