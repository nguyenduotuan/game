extends SceneTree
## Builds the PvP arena scenes (scenes/pvp/arena_*.tscn) from the layouts below.
##
## Run from the project root (needs the Godot editor binary; scenes are saved, not played):
##   godot --headless --path . --script res://assets/placeholder/generate_arena_scenes.gd
## Layouts are in tile units (16 px, the screen is 30 x 17 tiles). Solid rectangles are
## painted as colliding terrain; "oneway" rectangles are platforms a cat can jump up through.
## Re-running overwrites the scenes, so tweak them in the editor only once the layouts
## are final.

const TILE := 16
const PLATFORM_THICKNESS := 6.0
const GROUND_TERRAIN := 0
## Darkens the backdrop so cats and projectiles stand out against it.
const BACKDROP_DIM := Color(0.6, 0.6, 0.6)

const ARENAS: Array[Dictionary] = [
	{
		"file": "arena_forest",
		"name": "Forest Glade",
		"tileset": "res://resources/forest_cave_tileset.tres",
		"backdrop": "res://assets/backgrounds/bg_arena_forest.png",
		"mood": Color(0.82, 0.94, 0.86),
		"ambient": "leaves",
		"solid": [Rect2i(8, 12, 14, 3)],
		"oneway": [Rect2i(2, 10, 4, 1), Rect2i(24, 10, 4, 1), Rect2i(9, 8, 12, 1)],
		"spawns": [Vector2(11.5, 8), Vector2(18.5, 8), Vector2(3.5, 10), Vector2(26.5, 10)],
	},
	{
		"file": "arena_snow",
		"name": "Snowy Peaks",
		"tileset": "res://resources/snow_tileset.tres",
		"backdrop": "res://assets/backgrounds/bg_arena_snow.png",
		"mood": Color(0.94, 0.97, 1.0),
		"ambient": "snow",
		"solid": [Rect2i(3, 12, 9, 3), Rect2i(18, 12, 9, 3)],
		"oneway": [Rect2i(12, 10, 6, 1), Rect2i(7, 8, 4, 1), Rect2i(19, 8, 4, 1)],
		"spawns": [Vector2(5.5, 12), Vector2(24.5, 12), Vector2(8.5, 8), Vector2(21.5, 8)],
	},
	{
		"file": "arena_rooftops",
		"name": "Sunset Rooftops",
		"tileset": "res://resources/rooftop_tileset.tres",
		"backdrop": "res://assets/backgrounds/bg_arena_rooftops.png",
		"mood": Color(1.0, 0.9, 0.84),
		"ambient": "embers",
		"solid": [Rect2i(2, 11, 8, 6), Rect2i(12, 12, 6, 5), Rect2i(20, 11, 8, 6)],
		"oneway": [Rect2i(4, 9, 4, 1), Rect2i(22, 9, 4, 1), Rect2i(12, 10, 6, 1)],
		"spawns": [Vector2(5.5, 9), Vector2(24.5, 9), Vector2(15.0, 10), Vector2(3.5, 11)],
	},
]


var _root: Node2D


func _initialize() -> void:
	for layout in ARENAS:
		var root := _build(layout)
		var packed := PackedScene.new()
		packed.pack(root)
		var path := "res://scenes/pvp/%s.tscn" % layout["file"]
		var error := ResourceSaver.save(packed, path)
		print("%s %s" % ["saved" if error == OK else "FAILED (%d)" % error, path])
		root.free()
	quit()


func _build(layout: Dictionary) -> Node2D:
	var root := Node2D.new()
	_root = root
	root.name = "Arena"
	root.set_script(load("res://scripts/pvp/pvp_arena.gd"))

	var backdrop := Sprite2D.new()
	backdrop.name = "Backdrop"
	backdrop.centered = false
	backdrop.modulate = BACKDROP_DIM
	backdrop.texture = load(layout["backdrop"])
	_add(root, backdrop)

	var mood := CanvasModulate.new()
	mood.name = "Mood"
	mood.color = layout["mood"]
	_add(root, mood)

	var tileset: TileSet = load(layout["tileset"])
	var ground := _tile_layer("Ground", tileset, layout["solid"], true)
	_add(root, ground)
	var platform_art := _tile_layer("PlatformArt", tileset, layout["oneway"], false)
	_add(root, platform_art)

	var platforms := StaticBody2D.new()
	platforms.name = "Platforms"
	_add(root, platforms)
	var index := 1
	for rect: Rect2i in layout["oneway"]:
		var shape := RectangleShape2D.new()
		shape.size = Vector2(rect.size.x * TILE, PLATFORM_THICKNESS)
		var collider := CollisionShape2D.new()
		collider.name = "Platform%d" % index
		collider.shape = shape
		collider.one_way_collision = true
		collider.position = Vector2(rect.position.x * TILE + rect.size.x * TILE * 0.5, rect.position.y * TILE + PLATFORM_THICKNESS * 0.5)
		_add(platforms, collider)
		index += 1

	var spawns := Node2D.new()
	spawns.name = "Spawns"
	_add(root, spawns)
	index = 1
	for tile_position: Vector2 in layout["spawns"]:
		var marker := Marker2D.new()
		marker.name = "Spawn%d" % index
		marker.position = tile_position * TILE
		_add(spawns, marker)
		index += 1

	_add(root, _ambient(layout["ambient"]))
	return root


## Paints `rects` as ground terrain. Solid layers collide; platform art does not (the
## one-way colliders are separate).
func _tile_layer(layer_name: String, tileset: TileSet, rects: Array, collides: bool) -> TileMapLayer:
	var layer := TileMapLayer.new()
	layer.name = layer_name
	layer.tile_set = tileset
	layer.collision_enabled = collides
	var cells: Array[Vector2i] = []
	for rect: Rect2i in rects:
		for x in range(rect.position.x, rect.end.x):
			for y in range(rect.position.y, rect.end.y):
				cells.append(Vector2i(x, y))
	layer.set_cells_terrain_connect(cells, 0, GROUND_TERRAIN)
	return layer


func _ambient(kind: String) -> CPUParticles2D:
	var particles := CPUParticles2D.new()
	particles.name = "Ambient"
	particles.position = Vector2(240, 0)
	particles.z_index = 15
	particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	particles.emission_rect_extents = Vector2(250, 4)
	particles.direction = Vector2(0, 1)
	particles.spread = 20.0
	var fade := Gradient.new()
	match kind:
		"leaves":
			particles.texture = load("res://assets/sprites/leaf.png")
			particles.amount = 24
			particles.lifetime = 14.0
			particles.preprocess = 14.0
			particles.direction = Vector2(0.4, 1)
			particles.gravity = Vector2(3, 5)
			particles.initial_velocity_min = 6.0
			particles.initial_velocity_max = 14.0
			particles.angular_velocity_min = -70.0
			particles.angular_velocity_max = 70.0
			fade.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.9)])
		"snow":
			particles.amount = 140
			particles.lifetime = 9.0
			particles.preprocess = 9.0
			particles.direction = Vector2(0.15, 1)
			particles.spread = 12.0
			particles.gravity = Vector2(2, 4)
			particles.initial_velocity_min = 14.0
			particles.initial_velocity_max = 30.0
			particles.scale_amount_min = 1.0
			particles.scale_amount_max = 2.0
			fade.colors = PackedColorArray([Color(1, 1, 1, 0.95), Color(0.9, 0.95, 1, 0.8)])
		_:
			particles.position = Vector2(240, 270)
			particles.amount = 40
			particles.lifetime = 8.0
			particles.preprocess = 8.0
			particles.direction = Vector2(0.2, -1)
			particles.spread = 25.0
			particles.gravity = Vector2(0, -3)
			particles.initial_velocity_min = 6.0
			particles.initial_velocity_max = 18.0
			particles.scale_amount_min = 1.0
			particles.scale_amount_max = 2.0
			fade.colors = PackedColorArray([Color(1.0, 0.8, 0.45, 0.9), Color(1.0, 0.5, 0.25, 0.0)])
	particles.color_ramp = fade
	return particles


## Adds `child` to `parent` and makes the scene root its owner so it is saved with the scene.
func _add(parent: Node, child: Node) -> void:
	parent.add_child(child)
	child.owner = _root
