class_name DealerCat
extends Sprite2D
## The dealer cat, seen from the front: a four-frame sheet (idle, blink, smug, shocked) from
## assets/cardgames/dealer_cat.png. Presentation only: the table view picks the mood, and the
## cat blinks now and then while idle.

enum Mood { IDLE, BLINK, SMUG, SHOCKED }

const BLINK_SECONDS := 0.12
const MIN_BLINK_GAP := 2.0
const MAX_BLINK_GAP := 5.0

var _mood: Mood = Mood.IDLE
var _blink_gap_left: float = 3.0
var _blink_left: float = 0.0


func _ready() -> void:
	frame = Mood.IDLE


func set_mood(mood: Mood) -> void:
	_mood = mood
	_blink_left = 0.0
	frame = mood


func _process(delta: float) -> void:
	if _mood != Mood.IDLE:
		return
	if _blink_left > 0.0:
		_blink_left -= delta
		if _blink_left <= 0.0:
			frame = Mood.IDLE
		return
	_blink_gap_left -= delta
	if _blink_gap_left <= 0.0:
		_blink_gap_left = randf_range(MIN_BLINK_GAP, MAX_BLINK_GAP)
		_blink_left = BLINK_SECONDS
		frame = Mood.BLINK
