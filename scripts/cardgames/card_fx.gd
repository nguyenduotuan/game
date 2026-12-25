class_name CardFx
extends RefCounted
## Small one-shot visual effects for the card tables (sparks, confetti, floating text, pop and
## shake). Presentation only: each effect is a few throwaway nodes added to `layer` (a Control or
## a Node2D of the table) that tween themselves and free themselves.

const CONFETTI_COLORS: Array[Color] = [
	Color(0.95, 0.45, 0.4), Color(0.95, 0.8, 0.4), Color(0.55, 0.85, 0.45), Color(0.5, 0.7, 0.95), Color(0.9, 0.6, 0.9),
]


## A small bobbing arrow whose tip points down at its position; whoever's turn it is gets one.
## Presentation only: the table shows or hides it and sets its position.
static func turn_arrow(layer: Node) -> Polygon2D:
	var arrow := Polygon2D.new()
	arrow.polygon = PackedVector2Array([Vector2(-5, -7), Vector2(5, -7), Vector2(0, 1)])
	arrow.color = Color(0.96, 0.7, 0.3)
	arrow.z_index = 20
	var outline := Polygon2D.new()
	outline.polygon = PackedVector2Array([Vector2(-7, -8), Vector2(7, -8), Vector2(0, 4)])
	outline.color = Color(0.18, 0.11, 0.063)
	outline.show_behind_parent = true
	arrow.add_child(outline)
	layer.add_child(arrow)
	var tween := arrow.create_tween().set_loops()
	tween.tween_property(arrow, "offset:y", -3.0, 0.35).set_trans(Tween.TRANS_SINE)
	tween.tween_property(arrow, "offset:y", 0.0, 0.35).set_trans(Tween.TRANS_SINE)
	return arrow


## Sparks flying out from `center` and fading.
static func burst(layer: Node, center: Vector2, color: Color, count: int = 12, radius: float = 26.0) -> void:
	for i in count:
		var spark := _square(Vector2(3, 3), color)
		layer.add_child(spark)
		spark.position = center
		var angle := TAU * (i + randf() * 0.6) / count
		var target := center + Vector2.from_angle(angle) * radius * randf_range(0.6, 1.2)
		var tween := spark.create_tween().set_parallel()
		tween.tween_property(spark, "position", target, 0.4).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_property(spark, "modulate:a", 0.0, 0.4).set_delay(0.15)
		tween.chain().tween_callback(spark.queue_free)


## Pieces of paper falling over `width` pixels from the top of the table.
static func confetti(layer: Node, width: float, count: int = 40) -> void:
	for i in count:
		var piece := _square(Vector2(3, 3) if i % 2 == 0 else Vector2(2, 4), CONFETTI_COLORS[i % CONFETTI_COLORS.size()])
		layer.add_child(piece)
		piece.position = Vector2(randf() * width, -6.0)
		var seconds := randf_range(1.4, 2.6)
		var tween := piece.create_tween().set_parallel()
		tween.tween_property(piece, "position:y", 280.0, seconds).set_delay(randf() * 0.5)
		tween.tween_property(piece, "position:x", piece.position.x + randf_range(-30.0, 30.0), seconds).set_delay(randf() * 0.5)
		tween.tween_property(piece, "rotation", randf_range(-6.0, 6.0), seconds)
		tween.chain().tween_callback(piece.queue_free)


## A short text that rises from `center` and fades out.
static func float_text(layer: Node, center: Vector2, text: String, color: Color, rise: float = 18.0) -> void:
	var label := Label.new()
	label.text = text
	label.modulate = color
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.z_index = 10
	layer.add_child(label)
	label.reset_size()
	label.position = center - label.size / 2.0
	var tween := label.create_tween().set_parallel()
	tween.tween_property(label, "position:y", label.position.y - rise, 0.9).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "modulate:a", 0.0, 0.3).set_delay(0.6)
	tween.chain().tween_callback(label.queue_free)


## A quick grow-and-settle bounce; `node` must scale around its centre (a Sprite2D, or a Control
## whose pivot is set here).
static func pop(node: CanvasItem, strength: float = 1.25) -> void:
	if node is Control:
		(node as Control).pivot_offset = (node as Control).size / 2.0
	var tween := node.create_tween()
	tween.tween_property(node, "scale", Vector2.ONE * strength, 0.08)
	tween.tween_property(node, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## A full turn around the centre.
static func spin(node: Control) -> void:
	node.pivot_offset = node.size / 2.0
	node.rotation = 0.0
	var tween := node.create_tween()
	tween.tween_property(node, "rotation", TAU, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_callback(func() -> void: node.rotation = 0.0)


## A sideways wobble around `home` (where the node rests), starting after `delay` seconds.
static func shake(node: Node2D, home: Vector2, delay: float = 0.0, amount: float = 3.0) -> void:
	var tween := node.create_tween()
	tween.tween_interval(delay)
	for sign_value in [1.0, -1.0, 0.6, -0.6]:
		tween.tween_property(node, "position:x", home.x + amount * sign_value, 0.04)
	tween.tween_property(node, "position:x", home.x, 0.04)


static func _square(size: Vector2, color: Color) -> ColorRect:
	var rect := ColorRect.new()
	rect.size = size
	rect.color = color
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.z_index = 10
	return rect
