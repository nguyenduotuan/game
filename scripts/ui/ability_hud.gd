class_name AbilityHud
extends Control
## Four small slots (neutral, side, up, down) that show the local cat's ability
## cooldowns. Presentation only: it reads CatAbilities and CatRaceState and never
## changes them.

const SLOT_SIZE := 18
const GAP := 3
const READY_BORDER := Color(0.96, 0.78, 0.45)
const WAITING_BORDER := Color(0.3, 0.34, 0.36)
const BACK := Color(0.08, 0.12, 0.13, 0.85)
const SHADE := Color(0.0, 0.0, 0.0, 0.6)

var _abilities: CatAbilities
var _race_state: CatRaceState


func _init() -> void:
	custom_minimum_size = Vector2(CatAbilities.SLOT_COUNT * (SLOT_SIZE + GAP) - GAP, SLOT_SIZE)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func bind(abilities: CatAbilities, race_state: CatRaceState) -> void:
	_abilities = abilities
	_race_state = race_state


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if _abilities == null or _race_state.race == null:
		return
	for slot in CatAbilities.SLOT_COUNT:
		var ability := _race_state.race.ability_for(slot)
		if ability == null:
			continue
		var origin := Vector2(slot * (SLOT_SIZE + GAP), 0)
		var ratio := _abilities.cooldown_ratio(slot)
		var ready := ratio <= 0.0
		draw_rect(Rect2(origin, Vector2(SLOT_SIZE, SLOT_SIZE)), READY_BORDER if ready else WAITING_BORDER)
		draw_rect(Rect2(origin + Vector2.ONE, Vector2(SLOT_SIZE - 2, SLOT_SIZE - 2)), BACK)
		_draw_icon(slot, origin + Vector2(SLOT_SIZE, SLOT_SIZE) * 0.5, ability.color if ready else ability.color.darkened(0.5))
		if not ready:
			var shade_height := roundf((SLOT_SIZE - 2) * ratio)
			draw_rect(Rect2(origin + Vector2.ONE, Vector2(SLOT_SIZE - 2, shade_height)), SHADE)
			var seconds := str(ceili(_abilities.cooldown_left(slot)))
			var font := get_theme_default_font()
			var text_width := font.get_string_size(seconds, HORIZONTAL_ALIGNMENT_LEFT, -1, 8).x
			draw_string(font, origin + Vector2((SLOT_SIZE - text_width) * 0.5, SLOT_SIZE - 5.0), seconds,
					HORIZONTAL_ALIGNMENT_LEFT, -1, 8, Color.WHITE)


## The icon shows the direction that selects the slot: a dot, side arrows, up or down arrow.
func _draw_icon(slot: int, center: Vector2, color: Color) -> void:
	match slot:
		CatAbility.Slot.NEUTRAL:
			draw_rect(Rect2(center - Vector2(2, 2), Vector2(4, 4)), color)
		CatAbility.Slot.SIDE:
			draw_colored_polygon(PackedVector2Array([center + Vector2(-6, 0), center + Vector2(-2, -3), center + Vector2(-2, 3)]), color)
			draw_colored_polygon(PackedVector2Array([center + Vector2(6, 0), center + Vector2(2, -3), center + Vector2(2, 3)]), color)
		CatAbility.Slot.UP:
			draw_colored_polygon(PackedVector2Array([center + Vector2(0, -5), center + Vector2(-4, 3), center + Vector2(4, 3)]), color)
		CatAbility.Slot.DOWN:
			draw_colored_polygon(PackedVector2Array([center + Vector2(0, 5), center + Vector2(-4, -3), center + Vector2(4, -3)]), color)
