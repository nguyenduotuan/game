class_name VitalsHud
extends MarginContainer
## Shows a cat's health, hunger and experience. Presentation only: it listens to
## a CatVitals and never changes it.

const HUNGRY_RATIO := 0.25

@onready var _health_bar: PixelBar = %HealthBar
@onready var _hunger_bar: FishMeter = %HungerBar
@onready var _xp_bar: PixelBar = %XpBar
@onready var _status_label: Label = %StatusLabel


## Modes without survival (PvP) hide the hunger meter.
func set_hunger_visible(shown: bool) -> void:
	_hunger_bar.visible = shown


func bind(vitals: CatVitals) -> void:
	vitals.health_changed.connect(_on_health_changed)
	vitals.hunger_changed.connect(_on_hunger_changed)
	vitals.xp_changed.connect(_on_xp_changed)
	vitals.emit_all()


func _on_health_changed(current: float, maximum: float) -> void:
	_health_bar.set_ratio(current / maximum)
	_health_bar.text = "%d/%d" % [ceili(current), ceili(maximum)]
	_health_bar.alert = current < maximum and _hunger_bar.alert


func _on_hunger_changed(current: float, maximum: float) -> void:
	var ratio := current / maximum
	_hunger_bar.set_ratio(ratio)
	_hunger_bar.alert = current <= 0.0
	if current <= 0.0:
		_status_label.text = "STARVING"
	elif ratio <= HUNGRY_RATIO:
		_status_label.text = "HUNGRY"
	_status_label.visible = ratio <= HUNGRY_RATIO
	_status_label.modulate = Color(0.95, 0.35, 0.3) if current <= 0.0 else Color(0.96, 0.7, 0.3)


func _on_xp_changed(xp: int, needed: int, level: int) -> void:
	_xp_bar.set_ratio(float(xp) / needed)
	_xp_bar.text = "LV%d" % level
