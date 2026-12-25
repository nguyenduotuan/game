class_name PlayerInventory
extends RefCounted
## Persistent, validated inventory data owned by a local player profile.

const STACK_LIMIT := 99
const GEAR_LEVEL_LIMIT := 10
const SLOT_COUNT := 24

var items: Dictionary = {}
var equipment: Dictionary = {}
var gear_levels: Dictionary = {}


static func from_dict(data: Variant) -> PlayerInventory:
	var inventory := PlayerInventory.new()
	if not data is Dictionary:
		return inventory
	var raw_items: Variant = data.get("items", {})
	if raw_items is Dictionary:
		for raw_id: Variant in raw_items:
			var item_id := str(raw_id)
			var count: Variant = raw_items[raw_id]
			if ItemCatalog.get_item(item_id).is_empty() or not (count is int or count is float):
				continue
			if not inventory.items.has(item_id) and inventory.items.size() >= SLOT_COUNT:
				continue
			var safe_count := clampi(int(count), 0, STACK_LIMIT)
			if safe_count > 0:
				inventory.items[item_id] = safe_count
	var raw_levels: Variant = data.get("gear_levels", {})
	if raw_levels is Dictionary:
		for raw_id: Variant in raw_levels:
			var item_id := str(raw_id)
			var level: Variant = raw_levels[raw_id]
			if ItemCatalog.is_equipment(item_id) and (level is int or level is float):
				inventory.gear_levels[item_id] = clampi(int(level), 1, GEAR_LEVEL_LIMIT)
	var raw_equipment: Variant = data.get("equipment", {})
	if raw_equipment is Dictionary:
		for raw_slot: Variant in raw_equipment:
			var slot := str(raw_slot)
			var item_id := str(raw_equipment[raw_slot])
			if slot in ItemCatalog.EQUIPMENT_SLOTS and ItemCatalog.is_equipment(item_id) \
					and str(ItemCatalog.get_item(item_id).get("slot", "")) == slot:
				inventory.equipment[slot] = item_id
	return inventory


func to_dict() -> Dictionary:
	return {
		"items": items.duplicate(),
		"equipment": equipment.duplicate(),
		"gear_levels": gear_levels.duplicate(),
	}


func has_item(item_id: String) -> bool:
	return int(items.get(item_id, 0)) > 0


func item_count(item_id: String) -> int:
	return int(items.get(item_id, 0))


func can_add_item(item_id: String) -> bool:
	var item := ItemCatalog.get_item(item_id)
	if item.is_empty():
		return false
	if ItemCatalog.is_equipment(item_id):
		var level := int(gear_levels.get(item_id, 1))
		return (has_item(item_id) or equipment.values().has(item_id)) and level < GEAR_LEVEL_LIMIT \
				or (not has_item(item_id) and not equipment.values().has(item_id) and items.size() < SLOT_COUNT)
	if has_item(item_id):
		return item_count(item_id) < STACK_LIMIT
	return items.size() < SLOT_COUNT


func add_item(item_id: String, count: int = 1) -> bool:
	if count <= 0 or not can_add_item(item_id):
		return false
	if ItemCatalog.is_equipment(item_id):
		if has_item(item_id) or equipment.values().has(item_id):
			gear_levels[item_id] = mini(int(gear_levels.get(item_id, 1)) + count, GEAR_LEVEL_LIMIT)
			return true
		elif items.size() >= SLOT_COUNT:
			return false
		gear_levels[item_id] = 1
	elif not has_item(item_id) and items.size() >= SLOT_COUNT:
		return false
	items[item_id] = mini(item_count(item_id) + count, STACK_LIMIT)
	return true


func equip(item_id: String) -> bool:
	if not has_item(item_id) or not ItemCatalog.is_equipment(item_id):
		return false
	var slot := str(ItemCatalog.get_item(item_id).get("slot", ""))
	if slot not in ItemCatalog.EQUIPMENT_SLOTS:
		return false
	var previous := str(equipment.get(slot, ""))
	if previous == item_id:
		return false
	items[item_id] = item_count(item_id) - 1
	if item_count(item_id) <= 0:
		items.erase(item_id)
	if not previous.is_empty():
		items[previous] = mini(item_count(previous) + 1, STACK_LIMIT)
	equipment[slot] = item_id
	return true


func unequip(slot: String) -> bool:
	var item_id := str(equipment.get(slot, ""))
	if item_id.is_empty() or item_count(item_id) >= STACK_LIMIT:
		return false
	equipment.erase(slot)
	items[item_id] = item_count(item_id) + 1
	return true


func consume(item_id: String) -> bool:
	if not has_item(item_id) or int(ItemCatalog.get_item(item_id).get("kind", -1)) != ItemCatalog.Kind.FOOD:
		return false
	items[item_id] = item_count(item_id) - 1
	if item_count(item_id) <= 0:
		items.erase(item_id)
	return true


func equipped_stats() -> Dictionary:
	var result := {"attack": 0.0, "defense": 0.0, "health": 0.0, "regen": 0.0, "speed": 0.0, "lifesteal": 0.0, "crit": 0.0}
	for item_id: Variant in equipment.values():
		var bonuses := ItemCatalog.stats(str(item_id), int(gear_levels.get(str(item_id), 1)))
		for stat: Variant in bonuses:
			result[stat] = float(result[stat]) + float(bonuses[stat])
	return result
