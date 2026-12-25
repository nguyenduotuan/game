class_name EnemySprite
extends AnimatedSprite2D
## The animated body of an Infinite enemy: idle, walk and attack from a generated sheet.
## Presentation only; the enemy decides when to walk or attack and reacts to `strike`,
## the frame where the blow lands.
##
## Sheets, cell sizes and rows must match assets/placeholder/generate_enemies.py. Every sprite
## faces right (`face` mirrors it) and is anchored so the node's origin is at its feet.

## Emitted on the frame of the attack animation where the blow lands.
signal strike

const STRIKE_FRAME := 2
## name: [row, first column, frame count, frames per second, loops]
const ANIMATIONS := {
	&"idle": [0, 0, 4, 6.0, true],
	&"walk": [1, 0, 6, 10.0, true],
	&"attack": [2, 0, 5, 10.0, false],
}
## sheet, cell size, hit (the body's width and height in px) and center (its middle, y from the feet).
const LOOKS := {
	&"slime": {"sheet": preload("res://assets/sprites/enemy_slime.png"), "cell": Vector2i(18, 15), "hit": Vector2(11.0, 9.0), "center": -4.5},
	&"thornfox": {"sheet": preload("res://assets/sprites/enemy_thornfox.png"), "cell": Vector2i(28, 15), "hit": Vector2(17.0, 9.0), "center": -5.0},
	&"golem": {"sheet": preload("res://assets/sprites/enemy_golem.png"), "cell": Vector2i(40, 32), "hit": Vector2(22.0, 24.0), "center": -12.0},
	&"spirit_0": {"sheet": preload("res://assets/sprites/enemy_spirit_0.png"), "cell": Vector2i(30, 32), "hit": Vector2(12.0, 22.0), "center": -15.0},
	&"spirit_1": {"sheet": preload("res://assets/sprites/enemy_spirit_1.png"), "cell": Vector2i(34, 30), "hit": Vector2(22.0, 16.0), "center": -12.0},
	&"spirit_2": {"sheet": preload("res://assets/sprites/enemy_spirit_2.png"), "cell": Vector2i(30, 32), "hit": Vector2(16.0, 20.0), "center": -14.0},
	&"spirit_3": {"sheet": preload("res://assets/sprites/enemy_spirit_3.png"), "cell": Vector2i(30, 34), "hit": Vector2(14.0, 20.0), "center": -14.0},
	&"spirit_boss": {"sheet": preload("res://assets/sprites/enemy_spirit_boss.png"), "cell": Vector2i(60, 72), "hit": Vector2(28.0, 50.0), "center": -29.0},
}

var _attacking: bool = false


static func hit_size(look: StringName) -> Vector2:
	return LOOKS[look]["hit"]


## Middle of the body, relative to the feet.
static func hit_center(look: StringName) -> Vector2:
	return Vector2(0.0, LOOKS[look]["center"])


func setup(look: StringName) -> void:
	var info: Dictionary = LOOKS[look]
	var cell: Vector2i = info["cell"]
	sprite_frames = SheetFrames.build(info["sheet"], cell, ANIMATIONS)
	centered = false
	offset = Vector2(-float(cell.x) / 2.0, -float(cell.y - 1))
	frame_changed.connect(_on_frame_changed)
	animation_finished.connect(_on_animation_finished)
	play(&"idle")


## Mirrors the sprite to look toward `direction` (negative: left). Zero keeps the current side.
func face(direction: float) -> void:
	if direction != 0.0:
		flip_h = direction < 0.0


## Plays the walk or idle loop; ignored while an attack plays out.
func set_moving(moving: bool) -> void:
	if _attacking:
		return
	var wanted := &"walk" if moving else &"idle"
	if animation != wanted:
		play(wanted)


func attack() -> void:
	if _attacking:
		return
	_attacking = true
	play(&"attack")


## Drops an attack in progress (the enemy was knocked back), without its strike.
func cancel_attack() -> void:
	if _attacking:
		_attacking = false
		play(&"idle")


func is_attacking() -> bool:
	return _attacking


func _on_frame_changed() -> void:
	if _attacking and animation == &"attack" and frame == STRIKE_FRAME:
		strike.emit()


func _on_animation_finished() -> void:
	if animation == &"attack":
		_attacking = false
		play(&"idle")
