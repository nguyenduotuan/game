class_name GroundNav
extends AStar2D
## A walking graph of a tile map for ground enemies. A node is a tile cell an enemy of a given
## height can stand in (empty above, solid below). Edges are walking one tile, dropping down
## a ledge (up to MAX_FALL tiles) and jumping up onto a ledge (up to `max_jump` tiles).
## Points are in tile units, so A* costs are tile distances.
##
## It only describes the terrain: PathSteering turns a path into walking and jumping, and
## ForestMap builds and caches the graphs (one per body height and jump height).

enum Edge { WALK, FALL, JUMP }

const TILE := 16
const MAX_FALL := 6
## Extra pixels a jump rises above the ledge it climbs, so the enemy clears the corner.
const JUMP_HEADROOM := 10.0
const GOAL_SEARCH_TILES := 8
## A landing that reaches fewer cells than this (and cannot return) is a trap.
const TRAP_CELLS := 30

var _size: Vector2i
var _clearance: int
var _max_jump: int
var _solid: Callable
var _kinds: Dictionary = {}
var _costs: Dictionary = {}


## `size` is the map in tiles, `clearance` the enemy's height in tiles, and `solid` a
## Callable(Vector2i) -> bool telling whether a cell blocks movement.
func _init(size: Vector2i, clearance: int, max_jump: int, solid: Callable) -> void:
	_size = size
	_clearance = maxi(1, clearance)
	_max_jump = max_jump
	_solid = solid
	_build()


## Take-off speed (px/s, upward) of a jump that has to rise `rise_tiles` tiles.
static func jump_speed(rise_tiles: int, gravity: float) -> float:
	return sqrt(2.0 * gravity * (float(rise_tiles) * TILE + JUMP_HEADROOM))


## The node under `feet` (world pixels, between the legs), or a neighbour when the body hangs over
## a ledge. -1 when the feet are not over any standable cell.
func node_at(feet: Vector2) -> int:
	var cell := Vector2i(floori(feet.x / TILE), floori((feet.y - 1.0) / TILE))
	for dx in [0, -1, 1]:
		var id := _id(cell.x + dx, cell.y)
		if has_point(id):
			return id
	return -1


## The first node at or below `point`'s cell (what a jumping cat will land on), or -1.
func node_below(point: Vector2) -> int:
	var cell := Vector2i(floori(point.x / TILE), floori((point.y - 1.0) / TILE))
	for row in GOAL_SEARCH_TILES:
		var id := _id(cell.x, cell.y + row)
		if has_point(id):
			return id
	return -1


## Node ids from `from_id` to `to_id`; when the goal cannot be reached, the way to the closest node.
func find_path(from_id: int, to_id: int) -> PackedInt64Array:
	return get_id_path(from_id, to_id, true)


func node_position(id: int) -> Vector2:
	return Vector2(float(id % _size.x) * TILE + TILE * 0.5, float(floori(float(id) / _size.x) + 1) * TILE)


## The kind of edge between two connected nodes, or -1.
func edge_kind(from_id: int, to_id: int) -> int:
	return _kinds.get(_key(from_id, to_id), -1)


## How many tiles a jump edge climbs.
func rise_between(from_id: int, to_id: int) -> int:
	return int(round((node_position(from_id).y - node_position(to_id).y) / TILE))


func _compute_cost(from_id: int, to_id: int) -> float:
	return _costs.get(_key(from_id, to_id), 1.0)


func _id(x: int, y: int) -> int:
	return y * _size.x + x


func _key(from_id: int, to_id: int) -> int:
	return from_id * _size.x * _size.y + to_id


func _blocked(x: int, y: int) -> bool:
	return x < 0 or y < 0 or x >= _size.x or y >= _size.y or _solid.call(Vector2i(x, y))


## Whether a body whose feet are in row `y` fits in column `x` (all rows it occupies are empty).
func _fits(x: int, y: int) -> bool:
	for row in _clearance:
		if _blocked(x, y - row):
			return false
	return true


func _standable(x: int, y: int) -> bool:
	return _fits(x, y) and _blocked(x, y + 1)


func _build() -> void:
	for y in _size.y:
		for x in _size.x:
			if _standable(x, y):
				add_point(_id(x, y), Vector2(x, y))
	for y in _size.y:
		for x in _size.x:
			if has_point(_id(x, y)):
				for side in [-1, 1]:
					_connect_walk_and_fall(x, y, x + side)
					_connect_jumps(x, y, side)
	_prune_traps()


func _connect_walk_and_fall(x: int, y: int, next_x: int) -> void:
	if not _fits(next_x, y):
		return
	var row := y
	while row - y <= MAX_FALL and not _blocked(next_x, row + 1):
		row += 1
		if not _fits(next_x, row):
			return
	if row - y > MAX_FALL or not has_point(_id(next_x, row)):
		return
	var drop := row - y
	_connect(_id(x, y), _id(next_x, row), Edge.WALK if drop == 0 else Edge.FALL, 1.0 + 0.5 * drop)


func _connect_jumps(x: int, y: int, side: int) -> void:
	# Up onto the ledge next to this cell ...
	for rise in range(1, _max_jump + 1):
		_try_jump(x, y, x + side, y - rise, 2.0 + 1.5 * rise)
	# ... or across a one tile gap (a pit, a valley), a little less high.
	if not _blocked(x + side, y + 1):
		for rise in range(0, _max_jump):
			_try_jump(x, y, x + 2 * side, y - rise, 3.0 + 1.5 * rise)


func _try_jump(x: int, y: int, next_x: int, top: int, cost: float) -> void:
	if not has_point(_id(next_x, top)):
		return
	# The way (with a row of headroom) must be free: up this column, and over to the landing.
	for row in range(top - _clearance, y + 1):
		if _blocked(x, row):
			return
	var step := signi(next_x - x)
	for column in range(x + step, next_x + step, step):
		for row in range(top - _clearance, top + 1):
			if _blocked(column, row):
				return
	_connect(_id(x, y), _id(next_x, top), Edge.JUMP, cost)


func _connect(from_id: int, to_id: int, kind: int, cost: float) -> void:
	connect_points(from_id, to_id, false)
	_kinds[_key(from_id, to_id)] = kind
	_costs[_key(from_id, to_id)] = cost


## An enemy must not plan a drop into a pit it cannot climb out of: remove falls whose landing
## cannot get back and only reaches a handful of cells.
func _prune_traps() -> void:
	var falls: Array[Vector2i] = []
	for key: int in _kinds:
		if _kinds[key] == Edge.FALL:
			falls.append(Vector2i(int(float(key) / (_size.x * _size.y)), key % (_size.x * _size.y)))
	for edge in falls:
		if get_id_path(edge.y, edge.x).is_empty() and _reach_count(edge.y) < TRAP_CELLS:
			disconnect_points(edge.x, edge.y, false)
			_kinds.erase(_key(edge.x, edge.y))


func _reach_count(start: int) -> int:
	var seen := {start: true}
	var open: Array[int] = [start]
	while not open.is_empty():
		var id: int = open.pop_back()
		for next in get_point_connections(id):
			if not seen.has(next):
				seen[next] = true
				open.append(next)
	return seen.size()
