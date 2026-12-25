class_name ElementSlash
extends Node2D
## The element fused into the claw swipe of every third attack: an arc of the element's
## colour following the slash, with flames, droplets, rock shards, wind, drips or forks along
## it. Presentation only; add it under the cat's `Visual` so it mirrors with the cat.

const LIFE := 0.4
const SWEEP := 0.16
const CENTER := Vector2(8.0, -8.0)
const RADIUS := 20.0
const ARC_FROM := deg_to_rad(-85.0)
const ARC_TO := deg_to_rad(65.0)
const POINTS := 8

var kind: StringName = &""
var color: Color = Color.WHITE

var _age: float = 0.0


static func spawn(parent: Node2D, element: StringName) -> void:
	var slash := ElementSlash.new()
	slash.kind = element
	slash.color = RunCatalog.card_color(element)
	slash.z_index = CombatFx.EFFECT_Z
	parent.add_child(slash)


func _process(delta: float) -> void:
	_age += delta
	if _age >= LIFE:
		queue_free()
	queue_redraw()


func _draw() -> void:
	var sweep := clampf(_age / SWEEP, 0.0, 1.0)
	var fade := clampf(1.0 - (_age - SWEEP) / (LIFE - SWEEP), 0.0, 1.0)
	var end := lerpf(ARC_FROM, ARC_TO, sweep)
	draw_arc(CENTER, RADIUS + 1.0, ARC_FROM, end, 20, Color(color, 0.35 * fade), 6.0)
	draw_arc(CENTER, RADIUS, ARC_FROM, end, 20, Color(color, 0.9 * fade), 2.5)
	draw_arc(CENTER, RADIUS - 1.0, ARC_FROM, end, 20, Color(1.0, 1.0, 1.0, 0.9 * fade), 1.0)
	for i in POINTS:
		var angle := lerpf(ARC_FROM, end, float(i) / (POINTS - 1))
		if angle > end:
			continue
		var direction := Vector2.from_angle(angle)
		var point := CENTER + direction * RADIUS
		var life := clampf(_age - i * 0.012, 0.0, LIFE)
		var jitter := RandomNumberGenerator.new()
		jitter.seed = int(_age * 40.0) * 31 + i
		match kind:
			&"fire":
				_draw_flame(point, direction, fade, jitter)
			&"water":
				draw_circle(point + direction * life * 45.0 + Vector2(0.0, life * life * 90.0), 1.6, Color(0.75, 0.9, 1.0, fade))
			&"ground":
				var shard := point + direction * life * 38.0 + Vector2(0.0, life * life * 110.0)
				draw_colored_polygon(PackedVector2Array([shard + Vector2(-2, 1), shard + Vector2(0, -3), shard + Vector2(2, 1)]), Color(color.darkened(0.2), fade))
			&"air":
				var lag := point - direction.orthogonal() * 4.0
				draw_arc(CENTER, RADIUS + 5.0 + life * 20.0, angle - 0.35, angle, 6, Color(0.95, 1.0, 1.0, 0.7 * fade), 1.0)
				draw_circle(lag, 1.0, Color(1.0, 1.0, 1.0, 0.6 * fade))
			&"poison":
				draw_circle(point + Vector2(0.0, life * 40.0), 1.8, Color(color, fade))
			&"lightning":
				var tip := point + direction * 9.0 + Vector2(jitter.randf_range(-3.0, 3.0), jitter.randf_range(-3.0, 3.0))
				var mid := (point + tip) * 0.5 + Vector2(jitter.randf_range(-2.0, 2.0), jitter.randf_range(-2.0, 2.0))
				draw_polyline(PackedVector2Array([point, mid, tip]), Color(1.0, 1.0, 0.8, fade), 1.2)


func _draw_flame(point: Vector2, direction: Vector2, fade: float, jitter: RandomNumberGenerator) -> void:
	var height := 6.0 + jitter.randf_range(0.0, 5.0)
	var tip := point + direction * height + Vector2(0.0, -2.0 - _age * 18.0)
	var side := direction.orthogonal() * 2.2
	draw_colored_polygon(PackedVector2Array([point - side, tip, point + side]), Color(color, 0.85 * fade))
	draw_colored_polygon(PackedVector2Array([point - side * 0.5, point + direction * height * 0.6, point + side * 0.5]), Color(1.0, 0.9, 0.5, fade))
