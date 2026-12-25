class_name CatPreview
extends SubViewportContainer
## Shows the local cat resting (sitting or lying) on a floor, using the real cat scene and animator.
##
## The preview runs in its own 2D world so its physics never touches the hub.
## Its LocalInput node is removed so the displayed cat is not steered by the player.

@onready var _cat: CatController = $SubViewport/Cat


func _ready() -> void:
	_cat.get_node("LocalInput").queue_free()
	_cat.get_node("Hurtbox").queue_free() # the preview must not be a target in the real world
	# The animator's own rest logic makes the cat sit or lie down shortly after it lands.
	(_cat.get_node("Visual/Animator") as CatAnimator).rest_delay = 0.6
