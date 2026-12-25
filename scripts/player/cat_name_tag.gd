class_name CatNameTag
extends Label
## Small, light name above a cat (the `NameTag` child of the cat scene). It is a sibling of
## `Visual`, not a child, so it does not mirror when the cat turns around. Presentation
## only: the mode that creates the cat decides the name and colour. Hidden until a name is set.

const ALPHA := 0.75
const DEFAULT_COLOR := Color(0.94, 0.96, 0.9)


func show_name(display_name: String, color: Color = DEFAULT_COLOR) -> void:
	text = display_name
	modulate = Color(color, ALPHA)
	visible = not display_name.is_empty()
