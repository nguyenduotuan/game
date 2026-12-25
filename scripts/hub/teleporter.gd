class_name Teleporter
extends Area2D
## Rune stone the local cat can interact with. Three presentation states, all
## driven by where the local cat is:
## - far: the glyph is dim,
## - near (wide `NearZone`): the glyph glows up,
## - close (this area): the rune floats and a prompt is shown; pressing
##   `interact` (E, or the touch USE button) emits `activated`.
## The hub forwards `activated` so Main can open the mode selection.

signal player_in_range_changed(in_range: bool)
signal activated

const DIM_GLYPH_ALPHA := 0.2
const GLOW_ENERGY := 0.8
const GLOW_SPEED := 2.5
const FLOAT_SPEED := 3.0
const FLOAT_HEIGHT := 10.0
const BOB_HEIGHT := 1.5
const BOB_SPEED := 3.0

## Turned off while an overlay such as the inventory is open.
var interaction_enabled: bool = true

var _in_range: bool = false
var _near: bool = false
var _glow: float = 0.0
var _lift: float = 0.0
var _time: float = 0.0

@onready var _prompt: Node2D = $Prompt
@onready var _prompt_label: Label = $Prompt/Key
@onready var _near_zone: Area2D = $NearZone
@onready var _rune: Node2D = $Rune
@onready var _glyph: Sprite2D = $Rune/Glyph
@onready var _light: GlowLight = $Rune/GlowLight


func _ready() -> void:
	body_entered.connect(_on_body_changed)
	body_exited.connect(_on_body_changed)
	_near_zone.body_entered.connect(_on_near_body_changed)
	_near_zone.body_exited.connect(_on_near_body_changed)
	_prompt_label.text = _prompt_text()
	_prompt.visible = false
	var bob := create_tween().set_loops()
	bob.tween_property(_prompt, "position:y", _prompt.position.y - 3.0, 0.5).set_trans(Tween.TRANS_SINE)
	bob.tween_property(_prompt, "position:y", _prompt.position.y, 0.5).set_trans(Tween.TRANS_SINE)


func _physics_process(delta: float) -> void:
	# Polled rather than handled as an event so touch buttons, which press the
	# action directly, behave exactly like the keyboard.
	if _in_range and interaction_enabled and Input.is_action_just_pressed(&"interact"):
		activated.emit()
	_animate(delta)


func _animate(delta: float) -> void:
	_time += delta
	_glow = move_toward(_glow, 1.0 if _near else 0.0, GLOW_SPEED * delta)
	_lift = move_toward(_lift, 1.0 if _in_range else 0.0, FLOAT_SPEED * delta)
	_glyph.modulate.a = lerpf(DIM_GLYPH_ALPHA, 1.0, _glow)
	_light.base_energy = GLOW_ENERGY * _glow
	_rune.position.y = -_lift * (FLOAT_HEIGHT + BOB_HEIGHT * sin(_time * BOB_SPEED))


func _on_body_changed(_body: Node2D) -> void:
	var in_range := _has_local_cat(self)
	if in_range == _in_range:
		return
	_in_range = in_range
	_prompt.visible = in_range
	player_in_range_changed.emit(in_range)


func _on_near_body_changed(_body: Node2D) -> void:
	_near = _has_local_cat(_near_zone)


func _has_local_cat(zone: Area2D) -> bool:
	for body in zone.get_overlapping_bodies():
		if body.get_node_or_null(^"LocalInput") != null:
			return true
	return false


func _prompt_text() -> String:
	if DisplayServer.is_touchscreen_available():
		return "USE"
	for event in InputMap.action_get_events(&"interact"):
		if event is InputEventKey:
			return (event as InputEventKey).as_text_physical_keycode()
	return "E"
