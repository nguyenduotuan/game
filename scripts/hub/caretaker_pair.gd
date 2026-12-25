class_name CaretakerPair
extends Node2D
## Idle behaviour of the hub caretakers: now and then each looks around, and sometimes
## both look at each other and float a heart. Presentation only.

const PARTNER_CHANCE := 0.35

@onready var pipi: Caretaker = $Pipi
@onready var popo: Caretaker = $Popo

var _timer: float = 2.0


func _process(delta: float) -> void:
	_timer -= delta
	if _timer > 0.0 or pipi.busy or popo.busy:
		return
	if randf() < PARTNER_CHANCE:
		_look_at_each_other()
		_timer = 3.0
	else:
		for caretaker in [pipi, popo]:
			_look_around(caretaker)
		_timer = randf_range(1.5, 3.5)


func _look_around(caretaker: Caretaker) -> void:
	var faces := [Caretaker.Face.FRONT, Caretaker.Face.FRONT, Caretaker.Face.LEFT, Caretaker.Face.RIGHT]
	caretaker.set_face(faces.pick_random())


func _look_at_each_other() -> void:
	for caretaker in [pipi, popo]:
		caretaker.set_face(Caretaker.Face.PARTNER)
	await get_tree().create_timer(0.5).timeout
	for caretaker in [pipi, popo]:
		if not caretaker.busy:
			caretaker.show_heart()
	await get_tree().create_timer(2.0).timeout
	for caretaker in [pipi, popo]:
		if not caretaker.busy:
			caretaker.set_face(Caretaker.Face.FRONT)
