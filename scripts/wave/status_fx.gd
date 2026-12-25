class_name StatusFx
extends Node2D
## The visible side of an enemy's burn, poison and slow (a child of the enemy): flames and
## embers, toxic bubbles, frost and chill, plus a tint of the body. Each fades out over the
## last moments of its status, so the visuals despawn with it. Presentation only: it reads
## EnemyHealth and never changes it.

const BURN_TINT := Color(1.0, 0.62, 0.5)
const POISON_TINT := Color(0.65, 1.0, 0.55)
const SLOW_TINT := Color(0.6, 0.8, 1.15)

var _health: EnemyHealth
var _size: Vector2 = Vector2(10.0, 10.0)
var _body: CanvasItem
var _clock: float = 0.0


## `size` is the enemy's body box standing on the origin; `body` is the sprite to tint.
func setup(health: EnemyHealth, size: Vector2, body: CanvasItem) -> void:
	_health = health
	_size = size
	_body = body
	z_index = 1


func _process(delta: float) -> void:
	_clock += delta
	var burn := _health.burn_fade()
	var poison := _health.poison_fade()
	var slow := _health.slow_fade()
	if _body != null:
		_body.modulate = Color.WHITE.lerp(BURN_TINT, burn).lerp(POISON_TINT, poison).lerp(SLOW_TINT, slow)
	queue_redraw()


func _draw() -> void:
	var burn := _health.burn_fade()
	var poison := _health.poison_fade()
	var slow := _health.slow_fade()
	if burn > 0.0:
		_draw_burn(burn)
	if poison > 0.0:
		_draw_poison(poison)
	if slow > 0.0:
		_draw_slow(slow)


## Flames lick up from the back and embers rise.
func _draw_burn(fade: float) -> void:
	var half := _size.x * 0.5
	for i in 4:
		var x := lerpf(-half, half, (i + 0.5) / 4.0)
		var height := (4.0 + _size.y * 0.25 + 3.0 * sin(_clock * 22.0 + i * 1.7)) * fade
		var base := Vector2(x, -_size.y * 0.75)
		draw_colored_polygon(PackedVector2Array([base + Vector2(-1.8, 0.0), base + Vector2(0.0, -height), base + Vector2(1.8, 0.0)]), Color(1.0, 0.5, 0.15, 0.85 * fade))
		draw_colored_polygon(PackedVector2Array([base + Vector2(-0.9, 0.0), base + Vector2(0.0, -height * 0.6), base + Vector2(0.9, 0.0)]), Color(1.0, 0.9, 0.5, fade))
	for i in 3:
		var rise := fmod(_clock * 18.0 + i * 5.0, 14.0)
		draw_circle(Vector2(lerpf(-half, half, (i + 0.5) / 3.0) + sin(_clock * 8.0 + i), -_size.y - rise), 0.9, Color(1.0, 0.7, 0.3, fade * (1.0 - rise / 14.0)))


## Toxic bubbles drift up from the body and pop.
func _draw_poison(fade: float) -> void:
	var half := _size.x * 0.5
	for i in 4:
		var rise := fmod(_clock * 12.0 + i * 4.0, 14.0)
		var bubble := Vector2(lerpf(-half, half, (i + 0.5) / 4.0) + sin(_clock * 5.0 + i * 2.0), -_size.y * 0.4 - rise)
		var radius := 1.0 + 1.2 * (rise / 14.0)
		draw_circle(bubble, radius, Color(0.55, 0.9, 0.3, 0.5 * fade * (1.0 - rise / 16.0)))
		draw_arc(bubble, radius, 0.0, TAU, 8, Color(0.8, 1.0, 0.5, 0.8 * fade), 0.8)
	draw_arc(Vector2(0.0, -_size.y * 0.5), maxf(_size.x, _size.y) * 0.7, 0.0, TAU, 20, Color(0.55, 0.9, 0.3, 0.25 * fade), 1.5)


## A cold ring, icicles at the feet and dripping meltwater.
func _draw_slow(fade: float) -> void:
	var half := _size.x * 0.5
	draw_arc(Vector2(0.0, -_size.y * 0.5), maxf(_size.x, _size.y) * 0.75, 0.0, TAU, 24, Color(0.55, 0.8, 1.0, 0.55 * fade), 1.2)
	for i in 3:
		var x := lerpf(-half, half, (i + 0.5) / 3.0)
		draw_colored_polygon(PackedVector2Array([Vector2(x - 1.5, 0.0), Vector2(x, -4.0 * fade), Vector2(x + 1.5, 0.0)]), Color(0.75, 0.92, 1.0, 0.9 * fade))
	var drip := fmod(_clock * 20.0, 10.0)
	draw_circle(Vector2(half * 0.6, -_size.y * 0.8 + drip), 0.9, Color(0.7, 0.9, 1.0, fade * (1.0 - drip / 10.0)))
