class_name ItemCatalog
extends RefCounted
## Static item data (TD-010 style): food from wildlife and five equipment slots, each with
## one item per rarity. Equipment stats are generated from a slot template, a rarity
## multiplier and slot-specific bonus affixes, so balance lives in the tables below.
## Pure data and rules: no nodes, no files.

enum Kind { FOOD, EQUIPMENT }
enum Rarity { COMMON, UNCOMMON, RARE, EPIC, LEGENDARY }

const RARITY_NAMES: Array[String] = ["COMMON", "UNCOMMON", "RARE", "EPIC", "LEGENDARY"]
const RARITY_COLORS: Array[Color] = [
	Color("#b7b7ad"), Color("#82d28e"), Color("#79bff0"), Color("#d092ef"), Color("#f2c65d"),
]
const EQUIPMENT_SLOTS: Array[String] = ["helmet", "body", "amulet", "claws", "gadget"]
const STAT_ORDER: Array[String] = ["attack", "defense", "health", "regen", "speed", "lifesteal", "crit"]
const STAT_LABELS := {
	"attack": "DMG", "defense": "DEF", "health": "HP", "regen": "REGEN/s",
	"speed": "SPEED", "lifesteal": "LIFESTEAL", "crit": "CRIT",
}
## Stats shown as percentages.
const PERCENT_STATS: Array[String] = ["speed", "lifesteal", "crit"]

const FOOD: Dictionary = {
	"fish_meat": {"name": "Fresh Fish", "color": Color("#84c8e8"), "heal": 8.0, "hunger": 24.0},
	"mouse_meat": {"name": "Field Mouse", "color": Color("#d6aa82"), "heal": 12.0, "hunger": 18.0},
	"bird_meat": {"name": "Forest Bird", "color": Color("#c2d18a"), "heal": 10.0, "hunger": 20.0},
}

## Stats of a common item and the multiplier each rarity applies to them.
const SLOT_BASE: Dictionary = {
	"helmet": {"defense": 1.0, "health": 3.0},
	"body": {"defense": 1.5, "health": 8.0},
	"amulet": {"regen": 0.08, "health": 2.0},
	"claws": {"attack": 1.5, "crit": 0.01},
	"gadget": {"speed": 0.02, "health": 2.0},
}
const RARITY_MULTIPLIER: Array[float] = [1.0, 1.7, 2.6, 3.8, 5.2]
## Extra affixes: rare gains the first, epic and legendary gain both (legendary stronger).
const SLOT_AFFIXES: Dictionary = {
	"helmet": [["regen", 0.10], ["crit", 0.02]],
	"body": [["regen", 0.12], ["speed", 0.02]],
	"amulet": [["lifesteal", 0.02], ["crit", 0.03]],
	"claws": [["lifesteal", 0.025], ["speed", 0.02]],
	"gadget": [["crit", 0.03], ["regen", 0.10]],
}
const LEGENDARY_AFFIX_BONUS := 1.5
const GEAR_LEVEL_STEP := 0.15
const NORMAL_WEIGHTS: Array[float] = [0.60, 0.26, 0.10, 0.035, 0.005]
const BOSS_WEIGHTS: Array[float] = [0.10, 0.20, 0.30, 0.28, 0.12]

const NAMES: Dictionary = {
	"helmet": ["Leaf Cap", "Mossy Hood", "Ember Helm", "Duskwing Crown", "Heartwood Circlet"],
	"body": ["Bark Vest", "Moon-Bark Vest", "Thornweave Coat", "Starfall Mail", "Briar Guard"],
	"amulet": ["Acorn Charm", "Dewdrop Pendant", "Riverstone Charm", "Spiritglass Amulet", "Wildsong Amulet"],
	"claws": ["Twig Claws", "Thorn Claws", "Spirit-Rending Claws", "Nightfang Claws", "Moonfang Claws"],
	"gadget": ["Pebble Bell", "Dusk Lantern", "Mothwing Pack", "Firefly Lantern", "Sunmote Lantern"],
}

static var _equipment: Dictionary = {}


static func equipment_id(slot: String, rarity: int) -> String:
	return "%s_%s" % [slot, RARITY_NAMES[rarity].to_lower()]


static func _build() -> void:
	if not _equipment.is_empty():
		return
	for slot: String in EQUIPMENT_SLOTS:
		for rarity in RARITY_NAMES.size():
			var stats: Dictionary = {}
			var base: Dictionary = SLOT_BASE[slot]
			for stat: String in base:
				stats[stat] = float(base[stat]) * RARITY_MULTIPLIER[rarity]
			var affixes: Array = SLOT_AFFIXES[slot]
			for index in affixes.size():
				if rarity >= Rarity.RARE + index:
					var amount := float(affixes[index][1]) * (LEGENDARY_AFFIX_BONUS if rarity == Rarity.LEGENDARY else 1.0)
					stats[affixes[index][0]] = float(stats.get(affixes[index][0], 0.0)) + amount
			_equipment[equipment_id(slot, rarity)] = {
				"name": NAMES[slot][rarity], "kind": Kind.EQUIPMENT, "slot": slot,
				"rarity": rarity, "color": RARITY_COLORS[rarity], "stats": stats,
			}


## A copy of the item data, or an empty dictionary for an unknown id.
static func get_item(item_id: String) -> Dictionary:
	_build()
	if _equipment.has(item_id):
		return (_equipment[item_id] as Dictionary).duplicate(true)
	if FOOD.has(item_id):
		var item: Dictionary = (FOOD[item_id] as Dictionary).duplicate()
		item["kind"] = Kind.FOOD
		item["rarity"] = Rarity.COMMON
		return item
	return {}


static func is_equipment(item_id: String) -> bool:
	_build()
	return _equipment.has(item_id)


static func rarity_of(item_id: String) -> int:
	return int(get_item(item_id).get("rarity", Rarity.COMMON))


## Equipment stats at a gear level (each level adds GEAR_LEVEL_STEP of the base stats).
static func stats(item_id: String, level: int = 1) -> Dictionary:
	if not is_equipment(item_id):
		return {}
	var scale := 1.0 + GEAR_LEVEL_STEP * float(maxi(1, level) - 1)
	var result: Dictionary = {}
	var base: Dictionary = (_equipment[item_id] as Dictionary)["stats"]
	for stat: String in base:
		result[stat] = float(base[stat]) * scale
	return result


## Short readable stat list, e.g. "DMG +3.0  CRIT +2%".
static func describe(item_id: String, level: int = 1) -> String:
	var item := get_item(item_id)
	if item.is_empty():
		return ""
	if int(item["kind"]) == Kind.FOOD:
		return "HP +%d  HUNGER +%d" % [int(item.get("heal", 0.0)), int(item.get("hunger", 0.0))]
	var values := stats(item_id, level)
	var parts: Array[String] = []
	for stat: String in STAT_ORDER:
		if not values.has(stat):
			continue
		if stat in PERCENT_STATS:
			parts.append("%s +%d%%" % [STAT_LABELS[stat], roundi(float(values[stat]) * 100.0)])
		else:
			parts.append("%s +%s" % [STAT_LABELS[stat], _plain_number(float(values[stat]))])
	return "  ".join(parts)


static func _plain_number(value: float) -> String:
	var text := "%.2f" % value
	return text.rstrip("0").rstrip(".")


## Chance that a defeated spirit drops anything (bosses drop far more often).
static func drop_chance(boss: bool) -> float:
	return 0.88 if boss else 0.36


## Rarity weights for a drop. Common gear is plentiful, legendary is scarce, and bosses
## shift the distribution towards the top.
static func rarity_weights(boss: bool) -> Array[float]:
	return BOSS_WEIGHTS if boss else NORMAL_WEIGHTS


static func pick_rarity(boss: bool, roll: float) -> int:
	var weights := rarity_weights(boss)
	var running := 0.0
	for rarity in weights.size():
		running += weights[rarity]
		if roll < running:
			return rarity
	return weights.size() - 1


## An equipment id, or "" when this kill drops nothing.
static func roll_drop(boss: bool) -> String:
	if randf() >= drop_chance(boss):
		return ""
	var slot: String = EQUIPMENT_SLOTS.pick_random()
	return equipment_id(slot, pick_rarity(boss, randf()))
