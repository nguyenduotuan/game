class_name Wildlife
extends Node2D
## Populates a level with ambient animals: fish in the pond, mice that live at
## the burrow mounds placed under `Holes`, and birds that cross the screen now
## and then. Each animal owns its own behaviour; Infinite handles their food drops.

const MOUSE_SCENE: PackedScene = preload("res://scenes/wildlife/mouse.tscn")
const FISH_SCENE: PackedScene = preload("res://scenes/wildlife/fish.tscn")
const BIRD_SCENE: PackedScene = preload("res://scenes/wildlife/bird.tscn")

## Where fish may swim (centres of the fish), in world coordinates.
@export var pond_rect: Rect2 = Rect2(618, 233, 108, 17)
@export var fish_count: int = 4
## Fish species that live here (rows of fish_sheet.png).
@export var fish_species: PackedInt32Array = PackedInt32Array([0, 1, 2])
@export var mouse_count: int = 4
## Seconds between birds, chosen at random in this range.
@export var bird_delay_min: float = 6.0
@export var bird_delay_max: float = 16.0
## Chance that a bird arrives with a small flock.
@export_range(0.0, 1.0) var flock_chance: float = 0.3
## Bird altitude range, in pixels below the top of the screen.
@export var bird_altitude: Vector2 = Vector2(76.0, 192.0)
## Seconds before a killed fish or mouse is replaced, chosen at random in this range.
@export var respawn_delay: Vector2 = Vector2(18.0, 32.0)

var _bird_timer: float = 0.0

@onready var _fish: Node2D = $Fish
@onready var _mice: Node2D = $Mice
@onready var _holes: Node2D = $Holes
@onready var _birds: Node2D = $Birds


func _ready() -> void:
	for i in fish_count:
		_spawn_fish(fish_species[i % fish_species.size()])
	for i in mouse_count:
		_spawn_mouse(_holes.get_child(i % _holes.get_child_count()) as MouseHole)
	_bird_timer = randf_range(2.0, bird_delay_min)


func _process(delta: float) -> void:
	_bird_timer -= delta
	if _bird_timer <= 0.0:
		_bird_timer = randf_range(bird_delay_min, bird_delay_max)
		spawn_birds()


func _spawn_mouse(hole: MouseHole) -> void:
	var mouse := MOUSE_SCENE.instantiate() as Mouse
	mouse.home = hole
	mouse.gone.connect(_replace_later.bind(_respawn_mouse))
	_mice.add_child(mouse)


func _respawn_mouse() -> void:
	var holes := _holes.get_children()
	if not holes.is_empty():
		_spawn_mouse(holes.pick_random() as MouseHole)


## Brings a replacement after a random delay, so killed animals do not empty the level.
func _replace_later(respawn: Callable) -> void:
	get_tree().create_timer(randf_range(respawn_delay.x, respawn_delay.y)).timeout.connect(respawn)


func _spawn_fish(species: int) -> void:
	var fish := FISH_SCENE.instantiate() as Fish
	fish.species = species
	fish.water_rect = pond_rect
	fish.gone.connect(_replace_later.bind(_spawn_fish.bind(species)))
	fish.position = Vector2(randf_range(pond_rect.position.x, pond_rect.end.x),
			randf_range(pond_rect.position.y, pond_rect.end.y))
	_fish.add_child(fish)


## Sends one bird, or a small flock, across the screen from just outside an edge.
func spawn_birds() -> void:
	var camera := get_viewport().get_camera_2d()
	if camera == null:
		return
	var direction := [-1.0, 1.0].pick_random() as float
	var center := camera.get_screen_center_position()
	var half := get_viewport_rect().size * 0.5
	var edge_x := center.x - direction * (half.x + 24.0)
	var top := center.y - half.y
	var altitude := top + randf_range(bird_altitude.x, bird_altitude.y)
	var species := randi() % Bird.SPECIES_COUNT
	var speed := randf_range(150.0, 230.0)
	var count := randi_range(2, 3) if randf() < flock_chance else 1
	for i in count:
		var bird := BIRD_SCENE.instantiate() as Bird
		bird.setup(species, direction, speed * randf_range(0.93, 1.07), altitude + randf_range(-9.0, 9.0))
		bird.position = Vector2(edge_x - direction * i * randf_range(12.0, 22.0), altitude + randf_range(-9.0, 9.0))
		_birds.add_child(bird)
