class_name Interactable
extends Area2D
## Something in the hub the local cat can walk up to and use. It owns the shared rules:
## - near (the wide `NearZone` child) sets `_near`,
## - close (this area) sets `_in_range`, shows the key prompt and lets `interact`
##   (E, or the touch USE button) emit `activated`.
## Subclasses only add their own presentation by overriding `_animate()`; the hub
## decides what `activated` means. Scenes need `NearZone`, `Prompt` and `Prompt/Key` children.

signal player_in_range_changed(in_range: bool)
signal activated

## Turned off while an overlay such as the inventory is open.
var interaction_enabled: bool = true

var _in_range: bool = false
var _near: bool = false

@onready var _prompt: Node2D = $Prompt
@onready var _prompt_label: Label = $Prompt/Key
@onready var _near_zone: Area2D = $NearZone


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


## Presentation hook, called every physics frame.
func _animate(_delta: float) -> void:
	pass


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
