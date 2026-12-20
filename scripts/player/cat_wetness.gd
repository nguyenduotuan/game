class_name CatWetness
extends Node2D
## Presentation-only "wet cat" state: a cool tint and drips that fade as the cat
## dries, plus the spray used by the shake-off animation. Nothing here affects
## movement, health or any other gameplay.

## Wetness at or above this makes the cat want to shake itself dry.
const SHAKE_THRESHOLD := 0.3
## Wetness left after a shake (fur stays a little damp).
const DAMP_AFTER_SHAKE := 0.2

@export var sprite: CanvasItem
@export var wet_tint: Color = Color(0.6, 0.76, 0.94)
## Seconds for a soaked cat to air-dry completely.
@export var dry_seconds: float = 14.0

var wetness: float = 0.0
var in_water: bool = false

@onready var _drips: CPUParticles2D = $Drips
@onready var _spray: CPUParticles2D = $Spray


func enter_water() -> void:
	in_water = true
	wetness = 1.0


func exit_water() -> void:
	in_water = false


func wants_to_shake() -> bool:
	return not in_water and wetness >= SHAKE_THRESHOLD


## Status ids for the overhead EntityBar.
func statuses() -> Array[StringName]:
	return [&"wet"] if wetness > 0.05 else []


func start_spray() -> void:
	_spray.restart()


func finish_shake() -> void:
	wetness = minf(wetness, DAMP_AFTER_SHAKE)


func _process(delta: float) -> void:
	if in_water:
		wetness = 1.0
	else:
		wetness = move_toward(wetness, 0.0, delta / dry_seconds)
	if sprite != null:
		sprite.modulate = Color.WHITE.lerp(wet_tint, wetness)
	_drips.emitting = wetness > 0.05 and not in_water
	# CPUParticles2D has no amount_ratio: a longer lifetime spaces drips out when nearly dry.
	_drips.lifetime = lerpf(2.4, 0.7, clampf(wetness, 0.0, 1.0))
