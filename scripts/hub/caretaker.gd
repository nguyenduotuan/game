class_name Caretaker
extends Interactable
## A hub NPC who cares for the cats. Presentation only: it breathes, blinks and shows the
## face it is told to (`CaretakerPair` picks looks). Interacting makes Pipi smile with a
## heart and Popo flip and fart; the hub does not listen to `activated`.

## Columns of caretakers.png (keep in sync with generate_caretakers.py).
enum Face { FRONT, BLINK, LEFT, RIGHT, HAPPY, PARTNER }
enum Kind { PIPI, POPO }

const FACE_COUNT := 6
const BREATH_SECONDS := 0.9
const HEART_REGION := Rect2(0, 0, 8, 8)
const PUFF_REGION := Rect2(8, 0, 8, 8)
const FX_SHEET := preload("res://assets/sprites/caretaker_fx.png")

@export var kind: Kind = Kind.PIPI

## True while an interaction animation plays; looks are not changed meanwhile.
var busy: bool = false

var _face: Face = Face.FRONT
var _breath_time: float = 0.0
var _blink_in: float = 3.0
var _blink_left: float = 0.0

@onready var _sprite: Sprite2D = $Sprite


func _ready() -> void:
	super()
	activated.connect(_on_activated)
	_blink_in = randf_range(2.0, 5.0)
	_update_frame()


func set_face(face: Face) -> void:
	_face = face
	_update_frame()


## Floats a small pixel heart up from above the head.
func show_heart() -> void:
	var heart := _fx_sprite(HEART_REGION)
	heart.position = Vector2(0, -50)
	var tween := create_tween().set_parallel()
	tween.tween_property(heart, "position:y", -66.0, 1.6)
	tween.tween_property(heart, "modulate:a", 0.0, 0.8).set_delay(0.8)
	tween.chain().tween_callback(heart.queue_free)


func _animate(delta: float) -> void:
	_breath_time = fmod(_breath_time + delta, BREATH_SECONDS * 2.0)
	if _blink_left > 0.0:
		_blink_left -= delta
	else:
		_blink_in -= delta
		if _blink_in <= 0.0:
			_blink_left = 0.15
			_blink_in = randf_range(2.5, 5.5)
	_update_frame()


func _update_frame() -> void:
	var face := _face
	if face == Face.FRONT and _blink_left > 0.0:
		face = Face.BLINK
	var row := int(kind) * 2 + (1 if _breath_time >= BREATH_SECONDS else 0)
	_sprite.frame = row * FACE_COUNT + face


func _on_activated() -> void:
	if busy:
		return
	busy = true
	if kind == Kind.PIPI:
		set_face(Face.HAPPY)
		show_heart()
		await get_tree().create_timer(1.8).timeout
	else:
		await _flip_and_fart()
	set_face(Face.FRONT)
	busy = false


func _flip_and_fart() -> void:
	set_face(Face.HAPPY)
	var rest_y := _sprite.position.y
	var tween := create_tween()
	tween.tween_property(_sprite, "position:y", rest_y - 20.0, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(_sprite, "rotation", -TAU, 0.5)
	tween.tween_property(_sprite, "position:y", rest_y, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	await tween.finished
	_sprite.rotation = 0.0
	for i in 3:
		_fart_puff(i)
		await get_tree().create_timer(0.12).timeout
	await get_tree().create_timer(0.8).timeout


func _fart_puff(index: int) -> void:
	var puff := _fx_sprite(PUFF_REGION)
	puff.position = Vector2(6, -14)
	puff.z_index = -1
	var drift := Vector2(10.0 + index * 6.0, -4.0 - index * 3.0)
	var tween := create_tween().set_parallel()
	tween.tween_property(puff, "position", puff.position + drift, 0.9)
	tween.tween_property(puff, "scale", Vector2.ONE * 1.6, 0.9)
	tween.tween_property(puff, "modulate:a", 0.0, 0.5).set_delay(0.4)
	tween.chain().tween_callback(puff.queue_free)


func _fx_sprite(region: Rect2) -> Sprite2D:
	var sprite := Sprite2D.new()
	sprite.texture = FX_SHEET
	sprite.region_enabled = true
	sprite.region_rect = region
	add_child(sprite)
	return sprite
