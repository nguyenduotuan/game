class_name InventoryPanel
extends Control
## Inventory overlay: food and gear slots beside the local cat preview.
##
## Toggled by the `inventory` action (B key or the BAG touch button); `pause`
## (Escape) also closes it while it is open.

signal opened
signal closed
signal equipment_changed
signal inventory_changed

const SLOT_COUNT := 24
const SLOT_SIZE := Vector2(14, 14)
## Design size of the window in pixels; it is scaled down to fit the screen.
const WINDOW_SIZE := Vector2(208, 112)
const SCREEN_MARGIN := 8.0

@export var slot_style: StyleBox

@onready var _window: Control = $Window
@onready var _grid: GridContainer = $Window/Frame/Grid
@onready var _equipment_icons: Control = $Window/Frame

var inventory: PlayerInventory
var vitals: CatVitals
var _bag_buttons: Array[Button] = []
var _bag_icons: Array[ItemIcon] = []
var _gear_buttons: Dictionary = {}
var _gear_icons: Dictionary = {}


func _ready() -> void:
	_window.pivot_offset = WINDOW_SIZE * 0.5
	for i in SLOT_COUNT:
		var slot := _new_slot_button()
		slot.pressed.connect(_on_bag_slot_pressed.bind(i))
		_grid.add_child(slot)
		_bag_buttons.append(slot)
		_bag_icons.append(slot.get_node("Icon") as ItemIcon)
	var gear_layout: Dictionary = {
		"helmet": Rect2(27, 35, 13, 13),
		"body": Rect2(57, 35, 13, 13),
		"amulet": Rect2(27, 59, 13, 13),
		"claws": Rect2(57, 59, 13, 13),
		"gadget": Rect2(42, 75, 13, 13),
	}
	for slot: String in ItemCatalog.EQUIPMENT_SLOTS:
		var icon := _new_slot_button()
		var bounds: Rect2 = gear_layout[slot]
		icon.position = bounds.position
		icon.size = bounds.size
		icon.pressed.connect(_on_equipment_slot_pressed.bind(slot))
		_equipment_icons.add_child(icon)
		_gear_buttons[slot] = icon
		_gear_icons[slot] = icon.get_node("Icon") as ItemIcon
	resized.connect(_fit_to_screen)
	_fit_to_screen()
	_refresh()


func bind(new_inventory: PlayerInventory, new_vitals: CatVitals) -> void:
	inventory = new_inventory
	vitals = new_vitals
	_refresh()


func _new_slot_button() -> Button:
	var button := Button.new()
	button.custom_minimum_size = SLOT_SIZE
	button.add_theme_stylebox_override(&"normal", slot_style)
	button.add_theme_stylebox_override(&"hover", slot_style)
	button.add_theme_stylebox_override(&"pressed", slot_style)
	button.add_theme_stylebox_override(&"focus", slot_style)
	button.add_theme_font_size_override(&"font_size", 7)
	button.add_theme_color_override(&"font_color", Color("#e8dfc9"))
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	var icon := ItemIcon.new()
	icon.name = "Icon"
	icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(icon)
	var count := Label.new()
	count.name = "Count"
	count.position = Vector2(5.0, 7.0)
	count.size = Vector2(8.0, 6.0)
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	count.add_theme_font_size_override(&"font_size", 5)
	count.add_theme_color_override(&"font_color", Color("#f5e9c9"))
	count.mouse_filter = Control.MOUSE_FILTER_IGNORE
	button.add_child(count)
	return button


func _process(_delta: float) -> void:
	# Polled rather than handled in _unhandled_input so the touch BAG button,
	# which uses Input.action_press, toggles the panel too.
	if Input.is_action_just_pressed(&"inventory"):
		toggle()


func _unhandled_input(event: InputEvent) -> void:
	# Escape closes the panel and is consumed so the hub does not leave to the menu.
	if visible and event.is_action_pressed(&"pause"):
		close()
		get_viewport().set_input_as_handled()


func toggle() -> void:
	if visible:
		close()
	else:
		open()


func open() -> void:
	if visible:
		return
	visible = true
	opened.emit()


func close() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


func _on_bag_slot_pressed(index: int) -> void:
	if inventory == null or index >= _bag_buttons.size():
		return
	var item_ids := _bag_item_ids()
	if index >= item_ids.size():
		return
	var item_id := item_ids[index]
	if ItemCatalog.is_equipment(item_id):
		if inventory.equip(item_id):
			equipment_changed.emit()
			inventory_changed.emit()
	else:
		var item := ItemCatalog.get_item(item_id)
		if inventory.consume(item_id) and vitals != null:
			vitals.heal(float(item.get("heal", 0.0)))
			vitals.restore_hunger(float(item.get("hunger", 0.0)))
			inventory_changed.emit()
	_refresh()


func _on_equipment_slot_pressed(slot: String) -> void:
	if inventory != null and inventory.unequip(slot):
		equipment_changed.emit()
		inventory_changed.emit()
		_refresh()


func refresh_items() -> void:
	_refresh()


func _bag_item_ids() -> Array[String]:
	var item_ids: Array[String] = []
	if inventory != null:
		for item_id: Variant in inventory.items:
			if int(inventory.items[item_id]) > 0:
				item_ids.append(str(item_id))
	item_ids.sort()
	return item_ids


func _refresh() -> void:
	if not is_inside_tree() or not is_instance_valid(_grid):
		return
	var item_ids := _bag_item_ids()
	for index in _bag_buttons.size():
		var button := _bag_buttons[index]
		if index >= item_ids.size():
			button.text = ""
			_bag_icons[index].set_item("")
			(button.get_node("Count") as Label).text = ""
			button.tooltip_text = ""
			button.disabled = true
			continue
		var item_id := item_ids[index]
		var item := ItemCatalog.get_item(item_id)
		button.text = ""
		_bag_icons[index].set_item(item_id)
		(button.get_node("Count") as Label).text = str(inventory.item_count(item_id)) if inventory.item_count(item_id) > 1 else ""
		var gear_level := " Lv.%d" % int(inventory.gear_levels.get(item_id, 1)) if ItemCatalog.is_equipment(item_id) else ""
		button.tooltip_text = "%s%s x%d\n%s\n%s" % [
			item.get("name", item_id), gear_level, inventory.item_count(item_id),
			ItemCatalog.RARITY_NAMES[int(item.get("rarity", 0))],
			ItemCatalog.describe(item_id, int(inventory.gear_levels.get(item_id, 1))),
		]
		button.disabled = false
	for slot: String in ItemCatalog.EQUIPMENT_SLOTS:
		var button := _gear_buttons[slot] as Button
		var item_id := str(inventory.equipment.get(slot, "")) if inventory != null else ""
		if item_id.is_empty():
			button.text = ""
			(_gear_icons[slot] as ItemIcon).set_item("", slot)
			button.tooltip_text = "%s: empty" % slot.capitalize()
		else:
			var item := ItemCatalog.get_item(item_id)
			button.text = ""
			(_gear_icons[slot] as ItemIcon).set_item(item_id, slot)
			var level := int(inventory.gear_levels.get(item_id, 1))
			button.tooltip_text = "%s Lv.%d\n%s\n%s" % [
				item.get("name", item_id), level, ItemCatalog.RARITY_NAMES[int(item.get("rarity", 0))],
				ItemCatalog.describe(item_id, level),
			]


func _fit_to_screen() -> void:
	var available := size - Vector2.ONE * SCREEN_MARGIN * 2.0
	var fit := minf(1.0, minf(available.x / WINDOW_SIZE.x, available.y / WINDOW_SIZE.y))
	_window.scale = Vector2.ONE * fit
