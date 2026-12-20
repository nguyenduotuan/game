class_name RunBuild
extends RefCounted
## The cards one cat holds in the current run, and the stat bonuses they give.
## Pure rules: the mode applies the numbers to the cat's nodes.

const BASE_CRIT_CHANCE := 0.05
const BASE_CRIT_MULTIPLIER := 1.5
## Extra element damage per level of the chosen element card.
const ELEMENT_LEVEL_BONUS := 0.08
const MIN_SPECIAL_COOLDOWN := 0.5

var slot_limit: int
## Ability card id to its level.
var levels: Dictionary = {}
var element: StringName = &""
var element_level: int = 0


func _init(slots: int = RunCatalog.BASE_SLOTS) -> void:
	slot_limit = clampi(slots, RunCatalog.BASE_SLOTS, RunCatalog.MAX_SLOTS)


func slots_used() -> int:
	return levels.size()


func level_of(id: StringName) -> int:
	if RunCatalog.is_element(id):
		return element_level if id == element else 0
	return int(levels.get(id, 0))


func can_offer(id: StringName) -> bool:
	if RunCatalog.is_element(id):
		return element == &"" or (id == element and element_level < RunCatalog.MAX_LEVEL)
	if not RunCatalog.is_ability(id):
		return false
	if levels.has(id):
		return int(levels[id]) < RunCatalog.MAX_LEVEL
	return levels.size() < slot_limit


func offers() -> Array[StringName]:
	var found: Array[StringName] = []
	for id in RunCatalog.all_ids():
		if can_offer(id):
			found.append(id)
	return found


## Up to `count` different cards. While no element is chosen, one element is always offered.
func draft(count: int, rng: RandomNumberGenerator) -> Array[StringName]:
	var pool := _shuffled(offers(), rng)
	var picked: Array[StringName] = []
	if element == &"":
		for id in pool:
			if RunCatalog.is_element(id):
				picked.append(id)
				break
	for id in pool:
		if picked.size() >= count:
			break
		if not picked.has(id):
			picked.append(id)
	return _shuffled(picked, rng)


## Takes a card (or upgrades it). Returns false when it cannot be taken.
func pick(id: StringName) -> bool:
	if not can_offer(id):
		return false
	if RunCatalog.is_element(id):
		element = id
		element_level += 1
	else:
		levels[id] = level_of(id) + 1
	return true


func to_snapshot() -> Dictionary:
	var saved_levels: Dictionary = {}
	for id: StringName in levels:
		saved_levels[str(id)] = int(levels[id])
	return {
		"slots": slot_limit,
		"levels": saved_levels,
		"element": str(element),
		"element_level": element_level,
	}


static func from_snapshot(snapshot: Variant) -> RunBuild:
	if not snapshot is Dictionary:
		return null
	var slots: Variant = snapshot.get("slots")
	var saved_levels: Variant = snapshot.get("levels")
	var saved_element: Variant = snapshot.get("element")
	var saved_element_level: Variant = snapshot.get("element_level")
	if not slots is int or slots < RunCatalog.BASE_SLOTS or slots > RunCatalog.MAX_SLOTS \
			or not saved_levels is Dictionary or not (saved_element is String or saved_element is StringName) \
			or not saved_element_level is int:
		return null
	var element_id := StringName(str(saved_element))
	if (element_id.is_empty() and saved_element_level != 0) \
			or (not element_id.is_empty() and (not RunCatalog.is_element(element_id) \
			or saved_element_level < 1 or saved_element_level > RunCatalog.MAX_LEVEL)):
		return null
	var result := RunBuild.new(slots)
	result.element = element_id
	result.element_level = saved_element_level
	for raw_id: Variant in saved_levels:
		var raw_level: Variant = saved_levels[raw_id]
		if not (raw_id is String or raw_id is StringName) or not raw_level is int:
			return null
		var id := StringName(str(raw_id))
		if not RunCatalog.is_ability(id) or raw_level < 1 or raw_level > RunCatalog.MAX_LEVEL:
			return null
		result.levels[id] = raw_level
	if result.levels.size() > result.slot_limit:
		return null
	return result


func stat(stat_name: StringName) -> float:
	var total := 0.0
	for id: StringName in levels:
		var entry: Dictionary = RunCatalog.ABILITIES[id]
		if entry["stat"] == stat_name:
			total += float(entry["per"]) * int(levels[id])
	return total


func damage_multiplier() -> float:
	return 1.0 + stat(&"damage")


func crit_chance() -> float:
	return BASE_CRIT_CHANCE + stat(&"crit_chance")


func crit_multiplier() -> float:
	return BASE_CRIT_MULTIPLIER + stat(&"crit_damage")


func damage_after(base: float, crit: bool) -> float:
	return base * damage_multiplier() * (crit_multiplier() if crit else 1.0)


func attack_cooldown_multiplier() -> float:
	return 1.0 - stat(&"attack_speed")


func move_speed_multiplier() -> float:
	return 1.0 + stat(&"move_speed")


func max_health_multiplier() -> float:
	return 1.0 + stat(&"max_health")


func regen_bonus() -> float:
	return stat(&"regen")


func lifesteal() -> float:
	return stat(&"lifesteal")


func damage_taken_multiplier() -> float:
	return 1.0 - stat(&"defense")


func element_damage_multiplier() -> float:
	return 1.0 + stat(&"element_power") + ELEMENT_LEVEL_BONUS * element_level


func status_duration_multiplier() -> float:
	return 1.0 + stat(&"element_duration")


func status_strength_multiplier() -> float:
	return 1.0 + stat(&"element_potency")


## Seconds between two uses of the element special (0 without an element).
func special_cooldown() -> float:
	if element == &"":
		return 0.0
	return maxf(MIN_SPECIAL_COOLDOWN, float(ElementRules.COOLDOWN[element]) * (1.0 - stat(&"cooldown")))


static func _shuffled(items: Array[StringName], rng: RandomNumberGenerator) -> Array[StringName]:
	var result := items.duplicate()
	for i in range(result.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var swap: StringName = result[i]
		result[i] = result[j]
		result[j] = swap
	return result
