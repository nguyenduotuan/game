class_name LootDrop
extends Node2D
## A small, automatically collected pickup. The world validates multiplayer claims.

var world: World
var drop_id: int = -1
var item_id: String = ""
var _age: float = 0.0
var _base_y: float
var _label: Label


func setup(owner_world: World, new_id: int, new_item_id: String) -> void:
	world = owner_world
	drop_id = new_id
	item_id = new_item_id


func _ready() -> void:
	add_to_group(&"loot_drops")
	_base_y = position.y
	var item := ItemCatalog.get_item(item_id)
	_label = Label.new()
	_label.position = Vector2(-5.0, -17.0)
	_label.size = Vector2(10.0, 10.0)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_label.add_theme_font_size_override(&"font_size", 8)
	_label.add_theme_color_override(&"font_color", item.get("color", Color.WHITE))
	_label.add_theme_color_override(&"font_shadow_color", Color(0.06, 0.05, 0.08))
	_label.add_theme_constant_override(&"shadow_offset_x", 1)
	_label.add_theme_constant_override(&"shadow_offset_y", 1)
	_label.text = str(item.get("symbol", "?"))
	add_child(_label)
	queue_redraw()


func _process(delta: float) -> void:
	_age += delta
	position.y = _base_y + sin(_age * 3.2) * 2.0
	var cat := world.local_player_cat() if world != null else null
	if cat != null and cat.is_visible_in_tree() and cat.global_position.distance_to(global_position) <= 16.0:
		world.request_collect_drop(drop_id)


func _draw() -> void:
	var item := ItemCatalog.get_item(item_id)
	var rarity := int(item.get("rarity", ItemCatalog.Rarity.COMMON))
	var border := ItemCatalog.RARITY_COLORS[rarity]
	draw_rect(Rect2(-6, -6, 12, 12), Color(0.12, 0.1, 0.14, 0.96))
	draw_rect(Rect2(-6, -6, 12, 12), border, false, 1.0)
