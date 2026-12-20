class_name ItemIcon
extends Control
## Small procedural pixel-style silhouettes for inventory and equipment slots.

var item_id: String = ""
var slot: String = ""


func set_item(new_item_id: String, slot_id: String = "") -> void:
	item_id = new_item_id
	slot = slot_id
	queue_redraw()


func _draw() -> void:
	var item := ItemCatalog.get_item(item_id)
	if item.is_empty():
		_draw_equipment_icon(slot, Color("#716d60"))
		return
	var rarity := int(item.get("rarity", ItemCatalog.Rarity.COMMON))
	var kind := int(item.get("kind", -1))
	if kind == ItemCatalog.Kind.EQUIPMENT and rarity > ItemCatalog.Rarity.COMMON:
		draw_rect(Rect2(0, 0, 13, 13), ItemCatalog.RARITY_COLORS[rarity], false, 1.0)
	if kind == ItemCatalog.Kind.FOOD:
		_draw_food_icon(item_id, item.get("color", Color.WHITE))
	else:
		_draw_equipment_icon(str(item.get("slot", "")), item.get("color", Color.WHITE))


func _draw_food_icon(id: String, color: Color) -> void:
	match id:
		"fish_meat":
			draw_colored_polygon(PackedVector2Array([
				Vector2(2, 7), Vector2(6, 4), Vector2(11, 6), Vector2(8, 9), Vector2(4, 9),
			]), color)
			draw_colored_polygon(PackedVector2Array([
				Vector2(2, 7), Vector2(0, 4), Vector2(0, 10),
			]), color.darkened(0.25))
			draw_circle(Vector2(9, 6), 0.6, Color("#20252b"))
		"mouse_meat":
			draw_circle(Vector2(6, 7), 3.2, color)
			draw_circle(Vector2(9, 5), 2.0, color)
			draw_circle(Vector2(8, 3), 1.2, color.lightened(0.15))
			draw_line(Vector2(3, 8), Vector2(0, 10), color.darkened(0.2), 1.0)
		_:
			draw_colored_polygon(PackedVector2Array([
				Vector2(6, 2), Vector2(10, 5), Vector2(8, 11), Vector2(4, 9), Vector2(3, 5),
			]), color)
			draw_line(Vector2(6, 3), Vector2(7, 9), color.darkened(0.25), 1.0)


func _draw_equipment_icon(kind: String, color: Color) -> void:
	match kind:
		"helmet":
			draw_colored_polygon(PackedVector2Array([
				Vector2(2, 9), Vector2(3, 4), Vector2(6, 2), Vector2(10, 4),
				Vector2(11, 9), Vector2(8, 8), Vector2(5, 8),
			]), color)
			draw_line(Vector2(2, 10), Vector2(12, 10), color.lightened(0.25), 1.0)
		"body":
			draw_colored_polygon(PackedVector2Array([
				Vector2(4, 2), Vector2(8, 2), Vector2(11, 5), Vector2(10, 11),
				Vector2(2, 11), Vector2(1, 5),
			]), color)
			draw_line(Vector2(6, 3), Vector2(6, 10), color.darkened(0.3), 1.0)
		"amulet":
			draw_line(Vector2(3, 2), Vector2(6, 6), color, 1.0)
			draw_line(Vector2(9, 2), Vector2(6, 6), color, 1.0)
			draw_colored_polygon(PackedVector2Array([
				Vector2(6, 5), Vector2(10, 8), Vector2(6, 12), Vector2(2, 8),
			]), color.lightened(0.12))
		"claws":
			for index in 3:
				var x := 3.0 + index * 3.0
				draw_line(Vector2(x, 10), Vector2(x + 2.0, 3), color, 1.3)
				draw_line(Vector2(x + 1.0, 8), Vector2(x + 4.0, 6), color.darkened(0.18), 1.0)
		"gadget":
			draw_rect(Rect2(3, 3, 7, 7), color)
			draw_rect(Rect2(5, 5, 3, 3), color.lightened(0.3))
			draw_line(Vector2(6, 1), Vector2(6, 3), color, 1.0)
			draw_line(Vector2(10, 6), Vector2(12, 6), color, 1.0)
		_:
			draw_circle(Vector2(6, 6), 3.0, color)
