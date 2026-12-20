class_name CastPose
extends Node2D
## The cat's body language while it casts its element special (a child of the cat's `Visual`,
## so it mirrors with the cat): a wind-up and release pose, plus the prop of each element:
## a poison blowgun barrel, fire breathed from the mouth, a tail whip for wind and water, a
## stomp for ground and crackling arcs for lightning.
## Presentation only: ElementalCaster calls play() and spawns the effect at the release.

const RECOVER := 0.3
const WINDUP := {&"poison": 0.14, &"fire": 0.3, &"air": 0.3, &"water": 0.3, &"ground": 0.26, &"lightning": 0.22}
const MOUTH := Vector2(10.0, -10.0)
const TAIL_BASE := Vector2(-6.0, -6.0)
const TAIL_LENGTH := 15.0

var kind: StringName = &""
var color: Color = Color.WHITE

var _visual: Node2D
var _base_position: Vector2
var _t: float = 0.0
var _windup: float = 0.2
var _active: bool = false


func setup(visual: Node2D) -> void:
	_visual = visual
	z_index = 1
	visual.add_child(self)


static func windup_for(element: StringName) -> float:
	return WINDUP.get(element, 0.2)


func play(element: StringName) -> void:
	kind = element
	color = RunCatalog.card_color(element)
	_windup = windup_for(element)
	_t = 0.0
	if not _active:
		_base_position = _visual.position
	_active = true


## Puts the body back (the cat died or the pose ended).
func stop() -> void:
	_active = false
	_visual.rotation = 0.0
	_visual.position = _base_position
	_visual.scale.y = 1.0
	queue_redraw()


func _process(delta: float) -> void:
	if not _active:
		return
	_t += delta
	if _t >= _windup + RECOVER:
		stop()
		return
	_pose()
	queue_redraw()


func _pose() -> void:
	var facing := signf(_visual.scale.x)
	var wind := clampf(_t / _windup, 0.0, 1.0)
	var release := clampf((_t - _windup) / RECOVER, 0.0, 1.0)
	var lean := 0.0
	var lift := 0.0
	var squash := 0.0
	var shiver := 0.0
	var lean_back := 0.0
	var lean_forward := 0.0
	match kind:
		&"poison":
			lean_back = 0.08
			lean_forward = 0.1
		&"fire":
			lean_back = 0.26
			lean_forward = 0.16
		&"air", &"water":
			lean_back = -0.1
			lean_forward = -0.16
		&"ground":
			lift = 5.0
			squash = 0.18
		&"lightning":
			shiver = 1.0
	if _t < _windup:
		lean = -lean_back * ease(wind, 0.4)
		_visual.position = _base_position + Vector2(-lean_back * 6.0 * wind * facing, -lift * sin(wind * PI * 0.5))
		_visual.position.x += sin(_t * 90.0) * shiver * wind
	else:
		var settle := (1.0 - release) * (1.0 - release)
		lean = lean_forward * settle
		_visual.position = _base_position + Vector2(0.0, -lift * (1.0 - release * 4.0) if release < 0.25 else 0.0)
		_visual.position.x += sin(_t * 90.0) * shiver * settle
		_visual.scale.y = 1.0 - squash * settle
	if _t < _windup:
		_visual.scale.y = 1.0
	_visual.rotation = lean * facing


func _draw() -> void:
	if not _active:
		return
	var wind := clampf(_t / _windup, 0.0, 1.0)
	var release := clampf((_t - _windup) / RECOVER, 0.0, 1.0)
	match kind:
		&"poison":
			_draw_barrel(wind, release)
		&"fire":
			_draw_fire_mouth(wind, release)
		&"air", &"water":
			_draw_tail_whip(wind, release)
		&"ground":
			_draw_stomp(release)
		&"lightning":
			_draw_crackle(wind, release)


# A dark blowgun barrel slides out of the mouth, fires and slides back.
func _draw_barrel(wind: float, release: float) -> void:
	var out := ease(wind, 0.4) if _t < _windup else 1.0 - release * release
	var length := 13.0 * out
	if length < 1.0:
		return
	var recoil := Vector2(-2.0 * (1.0 - release) if _t >= _windup else 0.0, 0.0)
	var start := MOUTH + recoil
	draw_rect(Rect2(start + Vector2(0.0, -2.0), Vector2(length, 4.0)), Color(0.16, 0.2, 0.2))
	draw_rect(Rect2(start + Vector2(0.0, -1.0), Vector2(length, 1.0)), Color(0.4, 0.48, 0.46))
	for band in [0.25, 0.6]:
		draw_rect(Rect2(start + Vector2(length * band, -2.5), Vector2(1.5, 5.0)), Color(0.55, 0.9, 0.3))
	var tip := start + Vector2(length, 0.0)
	draw_circle(tip, 2.2, Color(color, 0.5 + 0.4 * wind))
	if _t >= _windup:
		var puff := release
		draw_circle(tip + Vector2(4.0 * puff, -1.0), 2.0 + 4.0 * puff, Color(color, 0.6 * (1.0 - puff)))
		draw_circle(tip + Vector2(8.0 * puff, 1.0), 1.5 + 3.0 * puff, Color(0.8, 1.0, 0.6, 0.5 * (1.0 - puff)))


# The cat inhales (a glow gathers at the mouth) and breathes the fireball out.
func _draw_fire_mouth(wind: float, release: float) -> void:
	if _t < _windup:
		var size := 1.0 + 5.0 * ease(wind, 2.0)
		var flicker := 1.0 + 0.2 * sin(_t * 60.0)
		draw_circle(MOUTH + Vector2(2.0, 0.0), size * 1.6 * flicker, Color(color, 0.3))
		draw_circle(MOUTH + Vector2(2.0, 0.0), size * flicker, color)
		draw_circle(MOUTH + Vector2(2.0, 0.0), size * 0.5, Color(1.0, 0.95, 0.6))
		return
	var fade := 1.0 - release
	var reach := 8.0 + 18.0 * ease(release, 0.4)
	var width := 3.0 + 6.0 * release
	draw_colored_polygon(PackedVector2Array([MOUTH, MOUTH + Vector2(reach, -width), MOUTH + Vector2(reach * 1.1, 0.0), MOUTH + Vector2(reach, width)]), Color(color, 0.75 * fade))
	draw_colored_polygon(PackedVector2Array([MOUTH, MOUTH + Vector2(reach * 0.6, -width * 0.5), MOUTH + Vector2(reach * 0.65, width * 0.5)]), Color(1.0, 0.9, 0.5, fade))


# The tail raises behind the cat, then whips forward; the whip leaves a trail.
func _draw_tail_whip(wind: float, release: float) -> void:
	var raised := deg_to_rad(250.0)
	var resting := deg_to_rad(185.0)
	var forward := deg_to_rad(380.0)
	var angle := lerpf(resting, raised, ease(wind, 0.5))
	var whip := 0.0
	if _t >= _windup:
		whip = clampf(release / 0.4, 0.0, 1.0)
		angle = lerpf(raised, forward, ease(whip, 2.0))
	var tail_color := Color(0.95, 0.9, 0.85)
	var points := PackedVector2Array()
	for i in 6:
		var along := float(i) / 5.0
		var curl := 1.0 if _t < _windup else 1.0 - whip
		var bend := angle - along * 0.5 * curl
		points.append(TAIL_BASE + Vector2.from_angle(bend) * TAIL_LENGTH * along)
	if _t >= _windup and release < 0.7:
		var trail_alpha := clampf(1.0 - release * 1.4, 0.0, 1.0)
		draw_arc(TAIL_BASE, TAIL_LENGTH, raised, angle, 14, Color(color, 0.8 * trail_alpha), 3.0)
		draw_arc(TAIL_BASE, TAIL_LENGTH - 2.0, raised, angle, 14, Color(1.0, 1.0, 1.0, 0.7 * trail_alpha), 1.0)
	draw_polyline(points, tail_color.darkened(0.5), 4.0)
	draw_polyline(points, tail_color, 2.5)
	var tip := points[points.size() - 1]
	if kind == &"air":
		for i in 3:
			draw_arc(tip, 3.0 + i * 2.5 + release * 8.0, _t * 12.0 + i, _t * 12.0 + i + 2.2, 6, Color(0.95, 1.0, 1.0, 0.7 * (1.0 - release)), 1.0)
	elif _t >= _windup:
		for i in 5:
			var spray := tip + Vector2(4.0 + i * 3.0 * release, -3.0 + i * 1.5 * release * release * 6.0)
			draw_circle(spray, 1.4, Color(0.8, 0.93, 1.0, 0.9 * (1.0 - release)))


# A hop and a hard stomp: dust rings spread along the ground.
func _draw_stomp(release: float) -> void:
	if _t < _windup:
		return
	var fade := 1.0 - release
	for side in [-1.0, 1.0]:
		var reach := 4.0 + 22.0 * ease(release, 0.5)
		draw_arc(Vector2(side * reach * 0.5, 0.0), reach * 0.5, PI, TAU, 8, Color(0.85, 0.75, 0.6, 0.7 * fade), 2.0)
		draw_circle(Vector2(side * reach, -2.0 - 4.0 * release), 2.0, Color(color.lightened(0.2), fade))


# Blue-white arcs jump around the body and the fur crackles.
func _draw_crackle(wind: float, release: float) -> void:
	var strength := wind if _t < _windup else 1.0 - release
	var jitter := RandomNumberGenerator.new()
	jitter.seed = int(_t * 50.0)
	for i in 5:
		var from := Vector2(jitter.randf_range(-8.0, 8.0), jitter.randf_range(-14.0, 0.0))
		var to := from + Vector2(jitter.randf_range(-6.0, 6.0), jitter.randf_range(-6.0, 6.0))
		var mid := (from + to) * 0.5 + Vector2(jitter.randf_range(-2.0, 2.0), jitter.randf_range(-2.0, 2.0))
		draw_polyline(PackedVector2Array([from, mid, to]), Color(1.0, 1.0, 0.75, strength), 1.2)
	draw_circle(Vector2(0.0, -7.0), 9.0 * strength, Color(color, 0.18 * strength))
