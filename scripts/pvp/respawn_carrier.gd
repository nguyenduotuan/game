class_name RespawnCarrier
extends Node2D
## The balloon that brings a cat back into the arena (Brawlhalla-style respawn). It
## floats down from above the screen with the cat hanging under it, releases the cat a
## short drop above its spawn point, then floats away. While it carries the cat, the match
## has switched the cat's processing off, so only this node moves it.
##
## Presentation plus a single signal: `released` tells the match when the cat may play again.

signal released(cat: CatController)

const BALLOON: Texture2D = preload("res://assets/sprites/respawn_balloon.png")
## Where the cat hangs below the balloon's hook, and how far it falls after the release.
const HANG_OFFSET := Vector2(0.0, 17.0)
const DROP_HEIGHT := 22.0
const START_ABOVE_SCREEN := 48.0
const MAX_SPEED := 150.0
const MIN_SPEED := 36.0
const RISE_SPEED := 50.0
const RISE_SECONDS := 1.6

var _cat: CatController
var _stop_y: float = 0.0
var _rising: bool = false
var _balloon: Sprite2D


## `landing` is the spot on the platform (the cat's feet) the cat will fall to.
func start(cat: CatController, landing: Vector2) -> void:
	_cat = cat
	z_index = CombatFx.EFFECT_Z
	global_position = Vector2(landing.x, -START_ABOVE_SCREEN)
	_stop_y = landing.y - DROP_HEIGHT - HANG_OFFSET.y
	_balloon = Sprite2D.new()
	_balloon.texture = BALLOON
	_balloon.position = Vector2(0.0, -15.0) # the sprite's hook ring sits on this node's origin
	add_child(_balloon)
	_follow_cat()


func _physics_process(delta: float) -> void:
	if _rising:
		global_position.y -= RISE_SPEED * delta
		return
	var distance := _stop_y - global_position.y
	var speed := clampf(distance * 2.0, MIN_SPEED, MAX_SPEED)
	global_position.y = move_toward(global_position.y, _stop_y, speed * delta)
	_follow_cat()
	if is_equal_approx(global_position.y, _stop_y):
		_release()


func _draw() -> void:
	if _rising:
		return
	# Two ropes from the hook to the cat's back.
	draw_line(Vector2(0.0, -2.0), HANG_OFFSET + Vector2(-4.0, -9.0), Color(0.18, 0.11, 0.12), 1.0)
	draw_line(Vector2(0.0, -2.0), HANG_OFFSET + Vector2(4.0, -9.0), Color(0.18, 0.11, 0.12), 1.0)


func _follow_cat() -> void:
	_cat.global_position = global_position + HANG_OFFSET


func _release() -> void:
	_rising = true
	queue_redraw()
	released.emit(_cat)
	var fade := create_tween()
	fade.tween_property(self, "modulate:a", 0.0, RISE_SECONDS).set_delay(0.3)
	fade.tween_callback(queue_free)
