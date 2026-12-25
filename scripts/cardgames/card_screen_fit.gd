extends Node
## Lets a card game fill any screen shape. The tables are laid out for a 480 x 270 design area, so this
## centres that area (world and UI) and stretches the backdrop and the table plank to the full viewport.
## Add it as a child of a card mode that has Background, Table and Ui/Root nodes.

const DESIGN := Vector2(480.0, 270.0)

var _mode: Node2D


func _ready() -> void:
	_mode = get_parent() as Node2D
	get_viewport().size_changed.connect(_fit)
	_fit()
	_fit.call_deferred()


func _fit() -> void:
	var view := get_viewport().get_visible_rect().size
	var shift := ((view - DESIGN) / 2.0).max(Vector2.ZERO).floor()
	_mode.position = shift
	var background := _mode.get_node("Background") as Node2D
	background.position = -shift
	background.scale = view / DESIGN
	var table := _mode.get_node("Table") as Sprite2D
	var plank_height := float(table.texture.get_height())
	table.position.x = -shift.x
	table.scale.x = view.x / DESIGN.x
	table.scale.y = (view.y - shift.y - table.position.y) / plank_height
	var ui := _mode.get_node("Ui") as CanvasLayer
	ui.offset = shift
	var root := ui.get_node("Root") as Control
	root.set_anchors_preset(Control.PRESET_TOP_LEFT)
	root.offset_left = 0.0
	root.offset_top = 0.0
	root.offset_right = DESIGN.x
	root.offset_bottom = DESIGN.y
