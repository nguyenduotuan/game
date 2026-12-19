class_name CatAbility
extends Resource
## One active ability, in the style of a Smash Bros special move. Static configuration
## only: CatAbilities runs it and keeps the cooldown.
##
## A single button (`ability_primary`) plus the held direction picks the slot:
## nothing = NEUTRAL, left/right = SIDE, up = UP, down = DOWN.
## `kind` says what the ability does; the numbers below mean different things per kind.

enum Slot { NEUTRAL, SIDE, UP, DOWN }
enum Kind {
	PROJECTILE, ## Throws a shot forward. speed, duration (flight time), damage.
	LUNGE, ## Rushes forward and hits whatever it passes. speed, duration, damage.
	RECOVERY, ## Launches the cat upward to get back to the stage. speed (launch), radius + damage (optional hit).
	SLAM, ## A shockwave around the cat. radius, damage.
	GUARD, ## Takes less damage for a moment. duration, guard_reduction.
}

const SLOT_LABELS: Array[String] = ["NEUTRAL", "SIDE", "UP", "DOWN"]
const KIND_LABELS: Array[String] = ["Ranged", "Charge", "Recovery", "Shockwave", "Guard"]

@export var id: StringName = &""
@export var display_name: String = ""
@export var description: String = ""
@export var slot: Slot = Slot.NEUTRAL
@export var kind: Kind = Kind.PROJECTILE
## Base cooldown in seconds, before the race's dexterity.
@export var cooldown: float = 5.0
## Base damage per hit, before the race's strength.
@export var damage: float = 0.0
@export var speed: float = 0.0
@export var duration: float = 0.0
@export var radius: float = 0.0
## Fraction of incoming damage blocked while a GUARD is up.
@export_range(0.0, 1.0) var guard_reduction: float = 0.0
@export var color: Color = Color(1.0, 0.9, 0.7)


func slot_label() -> String:
	return SLOT_LABELS[slot]


func kind_label() -> String:
	return KIND_LABELS[kind]
