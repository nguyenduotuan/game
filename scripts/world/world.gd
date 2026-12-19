class_name World
extends Node2D
## Side-scrolling parkour world with obstacles and a pond, entered from the
## hub's mode selection (Infinite). `exit_requested` returns to the hub.

signal exit_requested

const WORLD_SIZE := Vector2i(2400, 270)

@onready var _player: CatController = $Cat
@onready var _cat_input: LocalCatInput = $Cat/LocalInput
@onready var _camera: Camera2D = $Camera2D
@onready var _hud: VitalsHud = $UI/VitalsHud
@onready var _inventory: InventoryPanel = $UI/InventoryPanel


func _ready() -> void:
	_camera.limit_left = 0
	_camera.limit_top = 0
	_camera.limit_right = WORLD_SIZE.x
	_camera.limit_bottom = WORLD_SIZE.y
	_camera.global_position = _player.global_position
	_hud.bind(_player.get_node("Vitals") as CatVitals)
	_inventory.opened.connect(_on_inventory_opened)
	_inventory.closed.connect(_on_inventory_closed)


func _on_inventory_opened() -> void:
	_cat_input.input_enabled = false


func _on_inventory_closed() -> void:
	_cat_input.input_enabled = true


func _physics_process(_delta: float) -> void:
	_camera.global_position = _player.global_position


func _unhandled_input(event: InputEvent) -> void:
	# "pause" doubles as "back to the hub" until a real pause/menu flow exists.
	if event.is_action_pressed(&"pause"):
		exit_requested.emit()
