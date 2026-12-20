class_name ArenaInfo
extends Resource
## Menu information and scene of one PvP map. Static configuration only.

@export var id: StringName = &""
@export var display_name: String = ""
@export var theme: String = ""
@export var description: String = ""
@export var scene: PackedScene
## Backdrop shown on the map card.
@export var preview: Texture2D
@export var accent: Color = Color(0.9, 0.7, 0.4)
