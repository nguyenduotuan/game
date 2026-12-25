class_name VineFrame
extends RefCounted
## The vine-covered wooden window of the inventory, as a stylebox any menu panel can use, plus a
## helper that shrinks a panel so it never runs over the edges of a small screen.

const TEXTURE := preload("res://assets/ui/inventory/frame.png")
const TEXTURE_MARGIN := 30.0
const CONTENT_MARGIN := 14.0
const SCREEN_MARGIN := 14.0


static func make_style() -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = TEXTURE
	style.set_texture_margin_all(TEXTURE_MARGIN)
	style.set_content_margin_all(CONTENT_MARGIN)
	return style


## Scales `panel` down (never up) around its centre so it fits inside `area`.
static func fit(panel: Control, area: Vector2) -> void:
	var needed := panel.get_combined_minimum_size()
	var available := area - Vector2.ONE * SCREEN_MARGIN * 2.0
	var factor := minf(1.0, minf(available.x / needed.x, available.y / needed.y))
	panel.pivot_offset = panel.size / 2.0
	panel.scale = Vector2.ONE * maxf(factor, 0.1)
