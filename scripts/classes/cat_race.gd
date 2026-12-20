class_name CatRace
extends Resource
## A playable cat race: identity, role, stats, four active abilities (one per slot) and
## a passive. Static configuration only (TD-010); runtime state lives in CatRaceState.

@export var id: StringName = &""
@export var display_name: String = ""
## The role this race plays, e.g. "Tank" or "Assassin".
@export var archetype: String = ""
@export_multiline var description: String = ""
@export var stats: CatStats
@export var abilities: Array[CatAbility] = []
@export var passive: CatPassive
## Sprite sheet with the same layout as the base cat sheet (see assets/placeholder/generate_cat_sheet.py).
@export var sheet: Texture2D
## Accent colour used in menus and effects.
@export var accent: Color = Color(0.96, 0.64, 0.35)
## Player level that offers this race as a reward (LevelRewards); 1 = always unlocked.
@export var unlock_level: int = 1


## The ability in `slot`, or null when the race has none.
func ability_for(slot: CatAbility.Slot) -> CatAbility:
	for ability in abilities:
		if ability.slot == slot:
			return ability
	return null
