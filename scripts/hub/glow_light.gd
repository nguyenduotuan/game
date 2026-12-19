class_name GlowLight
extends PointLight2D
## Slowly pulsing light for glowing plants. Presentation only.

@export var base_energy: float = 0.7
@export var pulse_amount: float = 0.25
@export var pulse_speed: float = 1.6

var _phase: float = randf() * TAU


func _process(_delta: float) -> void:
	energy = base_energy + pulse_amount * sin(Time.get_ticks_msec() * 0.001 * pulse_speed + _phase)
