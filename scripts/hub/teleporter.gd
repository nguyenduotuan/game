class_name Teleporter
extends Interactable
## Rune stone the local cat can interact with (the interaction itself is Interactable).
## Presentation follows where the local cat is:
## - far: the glyph is dim,
## - near: the glyph glows up,
## - close: the rune floats.
## The hub forwards `activated` so Main can open the mode selection.

const DIM_GLYPH_ALPHA := 0.2
const GLOW_ENERGY := 0.8
const GLOW_SPEED := 2.5
const FLOAT_SPEED := 3.0
const FLOAT_HEIGHT := 10.0
const BOB_HEIGHT := 1.5
const BOB_SPEED := 3.0

var _glow: float = 0.0
var _lift: float = 0.0
var _time: float = 0.0

@onready var _rune: Node2D = $Rune
@onready var _glyph: Sprite2D = $Rune/Glyph
@onready var _light: GlowLight = $Rune/GlowLight


func _animate(delta: float) -> void:
	_time += delta
	_glow = move_toward(_glow, 1.0 if _near else 0.0, GLOW_SPEED * delta)
	_lift = move_toward(_lift, 1.0 if _in_range else 0.0, FLOAT_SPEED * delta)
	_glyph.modulate.a = lerpf(DIM_GLYPH_ALPHA, 1.0, _glow)
	_light.base_energy = GLOW_ENERGY * _glow
	_rune.position.y = -_lift * (FLOAT_HEIGHT + BOB_HEIGHT * sin(_time * BOB_SPEED))
