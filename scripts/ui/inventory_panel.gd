class_name InventoryPanel
extends Control
## Inventory overlay: a slot grid beside a preview of the local cat.
##
## Toggled by the `inventory` action (B key or the BAG touch button); `pause`
## (Escape) also closes it while it is open. Slots hold no items yet.

signal opened
signal closed

const SLOT_COUNT := 24
const SLOT_SIZE := Vector2(14, 14)
## Design size of the window in pixels; it is scaled down to fit the screen.
const WINDOW_SIZE := Vector2(208, 112)
const SCREEN_MARGIN := 8.0

@export var slot_style: StyleBox

@onready var _window: Control = $Window
@onready var _grid: GridContainer = $Window/Frame/Grid


func _ready() -> void:
	_window.pivot_offset = WINDOW_SIZE * 0.5
	for i in SLOT_COUNT:
		var slot := Panel.new()
		slot.custom_minimum_size = SLOT_SIZE
		slot.add_theme_stylebox_override(&"panel", slot_style)
		_grid.add_child(slot)
	resized.connect(_fit_to_screen)
	_fit_to_screen()


func _process(_delta: float) -> void:
	# Polled rather than handled in _unhandled_input so the touch BAG button,
	# which uses Input.action_press, toggles the panel too.
	if Input.is_action_just_pressed(&"inventory"):
		toggle()


func _unhandled_input(event: InputEvent) -> void:
	# Escape closes the panel and is consumed so the hub does not leave to the menu.
	if visible and event.is_action_pressed(&"pause"):
		close()
		get_viewport().set_input_as_handled()


func toggle() -> void:
	if visible:
		close()
	else:
		open()


func open() -> void:
	if visible:
		return
	visible = true
	opened.emit()


func close() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


func _fit_to_screen() -> void:
	var available := size - Vector2.ONE * SCREEN_MARGIN * 2.0
	var fit := minf(1.0, minf(available.x / WINDOW_SIZE.x, available.y / WINDOW_SIZE.y))
	_window.scale = Vector2.ONE * fit
