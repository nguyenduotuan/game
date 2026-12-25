class_name Main
extends Node
## Application root and the single place that switches top-level scenes.
##
## Scenes never load each other directly; they emit signals (play_requested,
## exit_requested, ...) and this node decides what to show next.

const MAIN_MENU_SCENE: PackedScene = preload("res://scenes/menus/main_menu.tscn")
const HUB_SCENE: PackedScene = preload("res://scenes/hub/hub.tscn")

var _current_scene: Node


func _ready() -> void:
	show_main_menu()


func show_main_menu() -> void:
	var menu := _switch_to(MAIN_MENU_SCENE) as MainMenu
	menu.play_requested.connect(show_hub)
	menu.quit_requested.connect(get_tree().quit)


func show_hub() -> void:
	var hub := _switch_to(HUB_SCENE) as Hub
	hub.exit_requested.connect(show_main_menu)


func _switch_to(scene: PackedScene) -> Node:
	if _current_scene != null:
		remove_child(_current_scene)
		_current_scene.queue_free()
	_current_scene = scene.instantiate()
	add_child(_current_scene)
	return _current_scene
