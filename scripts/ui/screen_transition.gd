class_name ScreenTransition
extends CanvasLayer
## Simple scene transition that Main plays whenever it switches scenes: the screen closes to
## dark, then the new scene opens up from the dark.
##
## `play` is called right after the new scene has been added. The screen still shows the
## previous frame at that point, so a screenshot of it covers the new scene while the dark
## closes in. Once it is fully dark the screenshot is dropped and the dark fades away. While it
## plays the viewport ignores input, so nothing can be triggered on a scene that is not fully
## visible yet.

signal finished

const CLOSE_SECONDS := 0.2
const OPEN_SECONDS := 0.25
## A long frame (a scene loading) must not eat the animation, so one step is capped.
const MAX_STEP := 1.0 / 30.0

var _elapsed: float = 0.0

@onready var _snapshot: TextureRect = $Snapshot
@onready var _dim: ColorRect = $Dim


func _ready() -> void:
	set_process(false)


func is_playing() -> bool:
	return _dim.visible


## `from_dark` skips the closing half and only opens (nothing was on screen yet).
func play(from_dark: bool = false) -> void:
	_elapsed = CLOSE_SECONDS if from_dark else 0.0
	_snapshot.texture = null if from_dark else _capture()
	_snapshot.visible = _snapshot.texture != null
	_dim.modulate.a = 1.0 if from_dark else 0.0
	_dim.visible = true
	get_viewport().gui_disable_input = true
	set_process(true)


func _process(delta: float) -> void:
	_elapsed += minf(delta, MAX_STEP)
	if _elapsed < CLOSE_SECONDS:
		_dim.modulate.a = smoothstep(0.0, 1.0, _elapsed / CLOSE_SECONDS)
		return
	_snapshot.visible = false
	_snapshot.texture = null
	var opened := (_elapsed - CLOSE_SECONDS) / OPEN_SECONDS
	_dim.modulate.a = 1.0 - smoothstep(0.0, 1.0, opened)
	if opened >= 1.0:
		_finish()


func _exit_tree() -> void:
	if is_playing():
		get_viewport().gui_disable_input = false


func _finish() -> void:
	set_process(false)
	_dim.visible = false
	get_viewport().gui_disable_input = false
	finished.emit()


func _capture() -> ImageTexture:
	if DisplayServer.get_name() == "headless":
		return null # no renderer to read from
	var image := get_viewport().get_texture().get_image()
	if image == null or image.is_empty():
		return null
	return ImageTexture.create_from_image(image)
