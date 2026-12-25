class_name Hub
extends Node2D
## Flat, parkour-free hub shown after pressing Play. It looks like the world
## (same tileset, backdrop and lighting) but is a calm space with a teleporter.
## Remote players, class selection and session UI will be added in later phases.

signal exit_requested
signal mode_selection_requested

const WORLD_SIZE := Vector2i(960, 270)

@onready var _player: CatController = $Cat
@onready var _cat_input: LocalCatInput = $Cat/LocalInput
@onready var _camera: Camera2D = $Camera2D
@onready var _hud: VitalsHud = $UI/VitalsHud
@onready var _inventory: InventoryPanel = $UI/InventoryPanel
@onready var _teleporter: Teleporter = $Teleporter
@onready var _touch_controls: TouchControls = $UI/TouchControls


func _ready() -> void:
	_camera.limit_left = 0
	_camera.limit_top = 0
	_camera.limit_right = WORLD_SIZE.x
	_camera.limit_bottom = WORLD_SIZE.y
	_camera.global_position = _player.global_position
	_hud.bind(_player.get_node("Vitals") as CatVitals)
	_inventory.opened.connect(_on_inventory_opened)
	_inventory.closed.connect(_on_inventory_closed)
	_teleporter.player_in_range_changed.connect(_touch_controls.set_interact_visible)
	_teleporter.activated.connect(mode_selection_requested.emit)


func _on_inventory_opened() -> void:
	_cat_input.input_enabled = false
	_teleporter.interaction_enabled = false


func _on_inventory_closed() -> void:
	_cat_input.input_enabled = true
	_teleporter.interaction_enabled = true


func _physics_process(_delta: float) -> void:
	_camera.global_position = _player.global_position


func _unhandled_input(event: InputEvent) -> void:
	# "pause" doubles as "back to menu" until a real pause/menu flow exists.
	if event.is_action_pressed(&"pause"):
		exit_requested.emit()
