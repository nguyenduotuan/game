class_name RunCatalog
extends RefCounted
## The run cards of the wave mode: static data and slot rules, no nodes.
##
## Ability cards are buffs; each can be taken up to MAX_LEVEL times and uses one ability slot.
## Element cards (exactly one per run) transform the cat and use no slot.
## Slots come from the player's general level: BASE_SLOTS, plus one every
## PLAYER_LEVELS_PER_SLOT levels, up to MAX_SLOTS.

const MAX_LEVEL := 5
const BASE_SLOTS := 2
const MAX_SLOTS := 5
const PLAYER_LEVELS_PER_SLOT := 5
const OFFER_COUNT := 3

## id: name, text (effect per level), stat it adds to, amount per level.
const ABILITIES := {
	&"sharp_claws": {"name": "Sharp Claws", "text": "+8% damage", "stat": &"damage", "per": 0.08},
	&"keen_eye": {"name": "Keen Eye", "text": "+4% crit chance", "stat": &"crit_chance", "per": 0.04},
	&"deadly_precision": {"name": "Deadly Strike", "text": "+12% crit damage", "stat": &"crit_damage", "per": 0.12},
	&"quick_paws": {"name": "Quick Paws", "text": "-5% attack delay", "stat": &"attack_speed", "per": 0.05},
	&"focus": {"name": "Focus", "text": "-6% special cooldown", "stat": &"cooldown", "per": 0.06},
	&"swift_paws": {"name": "Swift Paws", "text": "+4% move speed", "stat": &"move_speed", "per": 0.04},
	&"nine_lives": {"name": "Nine Lives", "text": "+8% max health", "stat": &"max_health", "per": 0.08},
	&"regrowth": {"name": "Regrowth", "text": "+0.4 health per second", "stat": &"regen", "per": 0.4},
	&"vampiric": {"name": "Vampiric", "text": "+1.5% lifesteal", "stat": &"lifesteal", "per": 0.015},
	&"thick_fur": {"name": "Thick Fur", "text": "-4% damage taken", "stat": &"defense", "per": 0.04},
	&"elemental_might": {"name": "Elem. Might", "text": "+10% element damage", "stat": &"element_power", "per": 0.10},
	&"potent_magic": {"name": "Potent", "text": "+12% status strength", "stat": &"element_potency", "per": 0.12},
	&"lingering_magic": {"name": "Lingering", "text": "+12% status duration", "stat": &"element_duration", "per": 0.12},
}

## id: name, what the special does, colour of the elemental cat.
const ELEMENTS := {
	&"fire": {"name": "Fire", "text": "Fireball, burning blast", "color": Color(1.0, 0.5, 0.2)},
	&"water": {"name": "Water", "text": "Tsunami, slows enemies", "color": Color(0.35, 0.65, 1.0)},
	&"ground": {"name": "Ground", "text": "Spike line from below", "color": Color(0.7, 0.55, 0.35)},
	&"air": {"name": "Air", "text": "Tornado pushes back", "color": Color(0.8, 0.95, 0.95)},
	&"poison": {"name": "Poison", "text": "Fast poison spit", "color": Color(0.55, 0.9, 0.3)},
	&"lightning": {"name": "Lightning", "text": "Zaps many enemies", "color": Color(1.0, 0.95, 0.4)},
}


static func slots_for_level(player_level: int) -> int:
	return clampi(BASE_SLOTS + (maxi(1, player_level) - 1) / PLAYER_LEVELS_PER_SLOT, BASE_SLOTS, MAX_SLOTS)


static func is_element(id: StringName) -> bool:
	return ELEMENTS.has(id)


static func is_ability(id: StringName) -> bool:
	return ABILITIES.has(id)


static func card_name(id: StringName) -> String:
	return str(_entry(id).get("name", id))


static func card_text(id: StringName) -> String:
	return str(_entry(id).get("text", ""))


static func card_color(id: StringName) -> Color:
	return _entry(id).get("color", Color(0.96, 0.78, 0.45))


static func all_ids() -> Array[StringName]:
	var ids: Array[StringName] = []
	for id: StringName in ABILITIES:
		ids.append(id)
	for id: StringName in ELEMENTS:
		ids.append(id)
	return ids


static func _entry(id: StringName) -> Dictionary:
	return ABILITIES.get(id, ELEMENTS.get(id, {}))
