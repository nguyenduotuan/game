class_name ProfileStatue
extends Interactable
## A hub structure whose glow layer lights up when the local cat is near (the interaction
## itself is Interactable). Used by the profile statue, the class shrine and the rune
## totem; the hub decides what each one's `activated` opens.

const DIM_GLOW_ALPHA := 0.15
const GLOW_ENERGY := 0.7
const GLOW_SPEED := 2.5

var _glow: float = 0.0

@onready var _glow_sprite: Sprite2D = $Glow
@onready var _light: GlowLight = $GlowLight


func _animate(delta: float) -> void:
	_glow = move_toward(_glow, 1.0 if _near else 0.0, GLOW_SPEED * delta)
	_glow_sprite.modulate.a = lerpf(DIM_GLOW_ALPHA, 1.0, _glow)
	_light.base_energy = GLOW_ENERGY * _glow
