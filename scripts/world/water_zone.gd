class_name WaterZone
extends Area2D
## Marks a pond. Bodies that enter or leave it make a splash and get wet or
## start drying. Purely presentational: no swimming mechanics, no physics changes.

signal splashed(world_position: Vector2, strength: float)

const SPLASH_SCENE: PackedScene = preload("res://scenes/world/water_splash.tscn")
const MIN_SPLASH_GAP_MSEC := 120

## World y of the water surface, where splashes appear.
@export var surface_y: float = 224.0

var _last_splash_msec: int = -MIN_SPLASH_GAP_MSEC


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)


func _on_body_entered(body: Node2D) -> void:
	var wetness := body.get_node_or_null(^"Wetness") as CatWetness
	if wetness != null:
		wetness.enter_water()
	_splash(body, 1.0)


func _on_body_exited(body: Node2D) -> void:
	var wetness := body.get_node_or_null(^"Wetness") as CatWetness
	if wetness != null:
		wetness.exit_water()
	_splash(body, 0.6)


func _splash(body: Node2D, base_strength: float) -> void:
	var now := Time.get_ticks_msec()
	if now - _last_splash_msec < MIN_SPLASH_GAP_MSEC:
		return
	_last_splash_msec = now
	var strength := base_strength
	if body is CharacterBody2D:
		strength *= clampf(absf((body as CharacterBody2D).velocity.y) / 180.0, 0.7, 1.4)
	var splash := SPLASH_SCENE.instantiate() as WaterSplash
	splash.setup(strength)
	add_child(splash)
	splash.global_position = Vector2(body.global_position.x, surface_y)
	splashed.emit(splash.global_position, strength)
