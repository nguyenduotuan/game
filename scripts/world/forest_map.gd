class_name ForestMap
extends Node2D
## The Infinite forest level: mostly flat ground with a few hills, valleys, ponds, ledges and
## obstacles, 2400 px wide. It is level data and presentation only (terrain, backdrop, water,
## wildlife); the modes that use it (World for parties, WaveMode for solo) own the rules.
##
## It also knows where enemies may appear: they walk in from the forest just beyond the screen
## edge, or fall out of the canopy onto the ledges. `nav_for` gives ground enemies a walking graph
## of the terrain (GroundNav) so they can path around obstacles and jump up ledges.

const SIZE := Vector2i(2400, 270)
const EDGE_MARGIN := 40.0
const WALK_IN_DISTANCE := 270.0
## Below the cave ceiling, so a falling enemy starts inside the open forest.
const SKY_Y := 56.0
## Ground (or a pond bed) above this y counts as a ledge, hill top or platform.
const LEDGE_MAX_Y := 215.0
const SKY_DROP_EVERY := 3
const SKY_SPREAD := 150.0
const SKY_TRIES := 8

## Where a lone cat starts (global position, at the feet).
@export var player_start: Vector2 = Vector2(232.0, 224.0)

var _navs: Dictionary = {}


func _enter_tree() -> void:
	add_to_group(&"forest_map")


## The walking graph for enemies `clearance` tiles tall that jump up to `max_jump` tiles
## (built on first use, then shared).
func nav_for(clearance: int, max_jump: int) -> GroundNav:
	var key := clearance * 100 + max_jump
	if not _navs.has(key):
		var ground := get_node("Ground") as TileMapLayer
		var tiles := SIZE / GroundNav.TILE
		_navs[key] = GroundNav.new(tiles, clearance, max_jump, func(cell: Vector2i) -> bool:
			return ground.get_cell_source_id(cell) != -1)
	return _navs[key]


## Whether the enemy with this spawn index falls out of the sky instead of walking in.
static func is_sky_drop(index: int) -> bool:
	return index % SKY_DROP_EVERY == SKY_DROP_EVERY - 1


## `point` moved down onto the terrain below it (unchanged when nothing is found).
func on_ground(point: Vector2) -> Vector2:
	var surface_y := SurfaceProbe.find(self, point.x, maxf(point.y, 52.0), 230.0)
	return Vector2(point.x, point.y if is_nan(surface_y) else surface_y)


## Spawn point for an enemy that walks in from the forest beyond the screen edge, alternating
## sides by `index` (the other side when this one is past the end of the map).
func walk_in_position(index: int, center_x: float) -> Vector2:
	var side := -1.0 if index % 2 == 0 else 1.0
	var distance := WALK_IN_DISTANCE + 18.0 * floorf(index / 2.0)
	var x := center_x + side * distance
	if x < EDGE_MARGIN or x > SIZE.x - EDGE_MARGIN:
		x = center_x - side * distance
	x = clampf(x, EDGE_MARGIN, SIZE.x - EDGE_MARGIN)
	# A column that is solid all the way (a wall of rock) has no ground: take the nearest open one.
	for step in 24:
		for candidate in [x + step * 8.0, x - step * 8.0]:
			var surface_y := SurfaceProbe.find(self, clampf(candidate, EDGE_MARGIN, SIZE.x - EDGE_MARGIN), 52.0, 230.0)
			if not is_nan(surface_y):
				return Vector2(clampf(candidate, EDGE_MARGIN, SIZE.x - EDGE_MARGIN), surface_y)
	return on_ground(Vector2(x, 0.0))


## Spawn point in the sky above a ledge near `center_x`: the first of a few spread-out columns
## whose terrain is raised. Falls back to the first column when the area is flat.
func sky_drop_position(index: int, center_x: float) -> Vector2:
	var first_x := 0.0
	for attempt in SKY_TRIES:
		var spread := fposmod(float(index * 53 + attempt * 37), SKY_SPREAD * 2.0) - SKY_SPREAD
		var x := clampf(center_x + spread, EDGE_MARGIN, SIZE.x - EDGE_MARGIN)
		if attempt == 0:
			first_x = x
		var surface_y := SurfaceProbe.find(self, x, SKY_Y, SIZE.y - SKY_Y)
		if not is_nan(surface_y) and surface_y <= LEDGE_MAX_Y:
			return Vector2(x, SKY_Y)
	return Vector2(first_x, SKY_Y)
