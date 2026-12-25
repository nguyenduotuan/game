class_name PathSteering
extends RefCounted
## Tells a ground enemy how to reach a goal through the terrain: it follows a GroundNav path and,
## each physics frame, answers with a walking direction and, when it must jump, a take-off speed.
## The enemy owns the body and the physics; this only decides. It re-plans twice a second and when
## it leaves the path, and a stuck enemy hops to get free.
##
## Feed it `update()` every physics frame, then read `move_dir` (-1..1) and `jump_speed`
## (above 0: jump now with that upward speed).

const REPATH_SECONDS := 0.5
const STUCK_SECONDS := 0.7
const STUCK_HOP_TILES := 2
## How close (px) to a node's centre counts as being there for a take-off.
const ARRIVE := 4.0
## How far past the centre of its cell (px) an enemy runs up before it jumps a gap.
const GAP_TAKE_OFF := 5.0

var move_dir: float = 0.0
var jump_speed: float = 0.0

var _nav: GroundNav
var _gravity: float
var _path: PackedInt64Array = PackedInt64Array()
var _repath_left: float
var _stuck: float = 0.0
var _last_x: float = 0.0
var _air_target_x: float = NAN


func _init(nav: GroundNav, gravity: float) -> void:
	_nav = nav
	_gravity = gravity
	_repath_left = randf() * REPATH_SECONDS # spreads the planning of a crowd over several frames


## `feet` and `goal` are world positions; `goal` is where the target stands.
func update(delta: float, feet: Vector2, on_floor: bool, on_wall: bool, goal: Vector2) -> void:
	move_dir = 0.0
	jump_speed = 0.0
	if not on_floor:
		if not is_nan(_air_target_x) and absf(_air_target_x - feet.x) > 2.0:
			move_dir = signf(_air_target_x - feet.x)
		return
	var here := _nav.node_at(feet)
	var goal_node := _nav.node_below(goal)
	if here < 0 or goal_node < 0:
		_head_for(goal.x, feet.x, on_wall)
		return
	_repath_left -= delta
	if _repath_left <= 0.0 or _path.is_empty() or _path[_path.size() - 1] != goal_node or _path.find(here) < 0:
		_path = _nav.find_path(here, goal_node)
		_repath_left = REPATH_SECONDS
	var index := _path.find(here)
	if index < 0 or index >= _path.size() - 1:
		# Arrived: close in on the target, or wait where the closest reachable point is.
		_head_for(goal.x if here == goal_node else _nav.node_position(here).x, feet.x, on_wall)
	else:
		_follow(here, _path[index + 1], feet, on_wall)
	_watch_for_stuck(delta, feet.x)


func _head_for(x: float, feet_x: float, on_wall: bool) -> void:
	_air_target_x = x
	if absf(x - feet_x) > 2.0:
		move_dir = signf(x - feet_x)
	if on_wall and move_dir != 0.0:
		jump_speed = GroundNav.jump_speed(STUCK_HOP_TILES, _gravity)


func _follow(here: int, next: int, feet: Vector2, on_wall: bool) -> void:
	var here_x := _nav.node_position(here).x
	var next_x := _nav.node_position(next).x
	_air_target_x = next_x
	var kind := _nav.edge_kind(here, next)
	var side := signf(next_x - here_x)
	if kind == GroundNav.Edge.FALL:
		# Keep walking until the body is clear of the ledge, even past the centre of the next cell.
		move_dir = side
		return
	if kind == GroundNav.Edge.WALK:
		move_dir = signf(next_x - feet.x)
		return
	move_dir = side
	var rise := _nav.rise_between(here, next)
	var gap := absf(next_x - here_x) > GroundNav.TILE * 1.5
	# Take off once at the centre of this cell (a gap jump: at its edge), or when pressed against a ledge.
	var take_off := (feet.x - here_x) * side >= (GAP_TAKE_OFF if gap else -ARRIVE)
	if take_off or on_wall:
		jump_speed = GroundNav.jump_speed(maxi(rise, 0) + (1 if gap else 0), _gravity)


func _watch_for_stuck(delta: float, feet_x: float) -> void:
	if move_dir != 0.0 and absf(feet_x - _last_x) < 8.0 * delta:
		_stuck += delta
	else:
		_stuck = 0.0
	_last_x = feet_x
	if _stuck > STUCK_SECONDS:
		_stuck = 0.0
		_repath_left = 0.0
		jump_speed = GroundNav.jump_speed(STUCK_HOP_TILES, _gravity)
