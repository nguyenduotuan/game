extends SceneTree
## Lightweight headless tests (no external framework).
##
## Run from the project root:
##   godot --headless --path . --script res://tests/run_tests.gd
## Exit code is 0 when all checks pass, 1 otherwise.

const REQUIRED_ACTIONS: Array[StringName] = [
	&"move_left", &"move_right", &"jump", &"primary_attack",
	&"ability_primary", &"interact", &"pause",
]

var _failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_test_project_settings()
	_test_input_actions()
	await _test_cat_movement()
	await _test_cat_animation()
	await _test_hold_to_jump()
	await _test_hub_environment()
	await _test_pond_exit()
	await _test_wet_cat()
	await _test_scene_flow()
	await _test_touch_controls()
	print("\n%s (%d failure(s))" % ["FAILED" if _failures > 0 else "ALL TESTS PASSED", _failures])
	quit(1 if _failures > 0 else 0)


func _check(condition: bool, description: String) -> void:
	if condition:
		print("  ok   ", description)
	else:
		_failures += 1
		printerr("  FAIL ", description)


func _test_project_settings() -> void:
	print("Project settings")
	_check(ProjectSettings.get_setting("display/window/size/viewport_width") == 480, "viewport width is 480")
	_check(ProjectSettings.get_setting("display/window/size/viewport_height") == 270, "viewport height is 270")
	_check(ProjectSettings.get_setting("rendering/textures/canvas_textures/default_texture_filter") == 0, "nearest texture filtering")
	_check(SessionConfig.MAX_PLAYERS == 8, "max players is 8")


func _test_input_actions() -> void:
	print("Input actions")
	for action in REQUIRED_ACTIONS:
		_check(InputMap.has_action(action) and not InputMap.action_get_events(action).is_empty(), "%s has bindings" % action)


func _test_cat_movement() -> void:
	print("Cat movement")
	var world := Node2D.new()
	var floor_body := StaticBody2D.new()
	var floor_shape := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = Vector2(1000, 20)
	floor_shape.shape = rectangle
	floor_body.add_child(floor_shape)
	floor_body.position = Vector2(0, 10)
	world.add_child(floor_body)

	var cat := (load("res://scenes/player/cat.tscn") as PackedScene).instantiate() as CatController
	cat.position = Vector2(0, -30)
	cat.get_node("LocalInput").free() # drive the cat directly, like a remote cat
	world.add_child(cat)
	root.add_child(world)

	for i in 60:
		await physics_frame
	_check(cat.is_on_floor(), "cat falls and lands on the floor")

	cat.move_direction = 1.0
	for i in 30:
		await physics_frame
	_check(cat.position.x > 20.0, "cat moves right")

	cat.move_direction = 0.0
	var start_y := cat.position.y
	cat.jump_requested = true
	for i in 10:
		await physics_frame
	_check(cat.position.y < start_y - 5.0, "cat jumps")

	cat.move_direction = -1.0
	for i in 5:
		await physics_frame
	_check(cat.get_node("Visual").scale.x < 0.0, "cat visual flips when moving left")

	world.queue_free()
	await process_frame


func _test_cat_animation() -> void:
	print("Cat animation")
	var frames := CatAnimator.new()._build_frames()
	var sheet := CatAnimator.SHEET.get_image()
	var all_frames_drawn := true
	for animation_name: StringName in CatAnimator.ANIMATIONS:
		var info: Array = CatAnimator.ANIMATIONS[animation_name]
		all_frames_drawn = all_frames_drawn and frames.get_frame_count(animation_name) == info[1]
		for column: int in info[1]:
			var cell := sheet.get_region(Rect2i(column * 32, info[0] * 24, 32, 24))
			all_frames_drawn = all_frames_drawn and not cell.is_invisible()
	_check(all_frames_drawn, "every animation frame is sliced and drawn")

	var world := Node2D.new()
	var floor_body := StaticBody2D.new()
	var floor_shape := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = Vector2(1000, 20)
	floor_shape.shape = rectangle
	floor_body.add_child(floor_shape)
	floor_body.position = Vector2(0, 10)
	world.add_child(floor_body)
	var cat := (load("res://scenes/player/cat.tscn") as PackedScene).instantiate() as CatController
	cat.get_node("LocalInput").free() # drive the cat directly
	var animator := cat.get_node("Visual/Animator") as CatAnimator
	animator.rest_delay = 1.0
	cat.position = Vector2(0, -2)
	world.add_child(cat)
	root.add_child(world)

	for i in 25: # lets the short spawn drop and its landing animation finish
		await physics_frame
	_check(animator.animation == &"idle", "cat plays idle when standing")

	for i in 100:
		await physics_frame
	var rest_names: Array[StringName] = [&"sit_down", &"sit_idle", &"lay_down", &"lay_idle"]
	_check(animator.animation in rest_names, "cat sits or lies down after the idle delay (%s)" % animator.animation)
	for i in 80:
		await physics_frame
	_check(animator.animation in [&"sit_idle", &"lay_idle"], "rest transition ends in its looping pose (%s)" % animator.animation)

	cat.move_direction = 1.0
	for i in 40:
		await physics_frame
	_check(animator.animation == &"run", "cat runs at full speed and stops resting")

	cat.move_direction = 0.0
	cat.jump_requested = true
	for i in 6:
		await physics_frame
	_check(animator.animation == &"jump_up", "cat plays jump_up while rising")
	var saw_fall := false
	var saw_land := false
	for i in 80:
		await physics_frame
		saw_fall = saw_fall or animator.animation == &"fall"
		saw_land = saw_land or animator.animation == &"land"
	_check(saw_fall, "cat plays fall while descending")
	_check(saw_land, "cat plays land after touching the ground")

	world.queue_free()
	await process_frame


func _test_hold_to_jump() -> void:
	print("Hold to jump")
	var world := Node2D.new()
	var floor_body := StaticBody2D.new()
	var floor_shape := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = Vector2(1000, 20)
	floor_shape.shape = rectangle
	floor_body.add_child(floor_shape)
	floor_body.position = Vector2(0, 10)
	world.add_child(floor_body)
	var cat := (load("res://scenes/player/cat.tscn") as PackedScene).instantiate() as CatController
	cat.position = Vector2(0, -2)
	world.add_child(cat)
	root.add_child(world)
	for i in 20:
		await physics_frame

	var takeoffs := 0
	var was_on_floor := true
	Input.action_press(&"jump")
	for i in 150:
		await physics_frame
		if was_on_floor and not cat.is_on_floor():
			takeoffs += 1
		was_on_floor = cat.is_on_floor()
	_check(takeoffs >= 3, "holding jump re-jumps after each landing (%d jumps)" % takeoffs)

	Input.action_release(&"jump")
	for i in 90:
		await physics_frame
	_check(cat.is_on_floor(), "cat stays on the floor once jump is released")
	var rest_y := cat.position.y
	for i in 30:
		await physics_frame
	_check(is_equal_approx(cat.position.y, rest_y), "cat does not jump again after release")

	world.queue_free()
	await process_frame


func _test_hub_environment() -> void:
	print("Hub environment")
	var hub := (load("res://scenes/hub/hub.tscn") as PackedScene).instantiate() as Hub
	root.add_child(hub)
	var ground := hub.get_node("Ground") as TileMapLayer
	_check(ground.get_used_cells().size() > 100, "ground tile layer is populated")
	_check(ground.tile_set.tile_size == Vector2i(16, 16), "tile size is 16x16")
	_check(ground.tile_set.get_physics_layers_count() == 1, "tileset has a physics layer")
	_check(ground.tile_set.get_terrains_count(0) == 2, "tileset has ground and stone terrains")
	var decor := hub.get_node("Decor") as TileMapLayer
	var animated_decor := 0
	for cell in decor.get_used_cells():
		var source := decor.tile_set.get_source(decor.get_cell_source_id(cell)) as TileSetAtlasSource
		if source.get_tile_animation_frames_count(decor.get_cell_atlas_coords(cell)) > 1:
			animated_decor += 1
	_check(animated_decor > 20, "decor uses animated tiles (%d cells)" % animated_decor)
	_check((hub.get_node("Water") as TileMapLayer).get_used_cells().size() >= 16, "pond water is placed")

	var cat := hub.get_node("Cat") as CatController
	for i in 90:
		await physics_frame
	_check(cat.is_on_floor(), "cat stands on the tilemap ground")
	_check(absf(cat.global_position.y - 224.0) < 1.0, "cat rests on the top of the ground row")

	var parallax_layers := hub.find_children("*", "Parallax2D", false, false)
	_check(parallax_layers.size() == 7, "seven parallax background layers")

	hub.queue_free()
	await process_frame


func _test_wet_cat() -> void:
	print("Wet cat")
	var hub := (load("res://scenes/hub/hub.tscn") as PackedScene).instantiate() as Hub
	root.add_child(hub)
	var cat := hub.get_node("Cat") as CatController
	var wetness := cat.get_node("Wetness") as CatWetness
	var animator := cat.get_node("Visual/Animator") as CatAnimator
	var pond := hub.get_node("Pond") as WaterZone
	var splashes: Array[Vector2] = []
	pond.splashed.connect(func(at: Vector2, _strength: float) -> void: splashes.append(at))

	_check(wetness.wetness == 0.0 and animator.modulate == Color.WHITE, "cat starts dry")
	cat.global_position = Vector2(38.0 * 16 + 40, 200)
	for i in 40:
		await physics_frame
	_check(splashes.size() == 1 and is_equal_approx(splashes[0].y, 224.0), "entering the pond makes a splash at the surface")
	_check(wetness.in_water and wetness.wetness == 1.0, "cat is soaked in the pond")
	_check(animator.modulate != Color.WHITE, "wet cat is tinted")
	_check(pond.get_child_count() >= 2, "splash effect is spawned (%d children)" % pond.get_child_count())

	Input.action_press(&"move_right")
	Input.action_press(&"jump")
	for i in 240:
		await physics_frame
	Input.action_release(&"move_right")
	Input.action_release(&"jump")
	_check(splashes.size() >= 2, "leaving the pond makes a splash")
	_check(not wetness.in_water and wetness.wetness > 0.5, "cat stays wet after leaving (%.2f)" % wetness.wetness)

	var saw_shake := false
	for i in 120:
		await physics_frame
		saw_shake = saw_shake or animator.animation == &"shake"
	_check(saw_shake, "wet cat shakes itself once standing still")
	for i in 40:
		await physics_frame
	_check(wetness.wetness < 0.25, "shaking sheds most of the water (%.2f)" % wetness.wetness)
	_check(animator.animation != &"shake", "shake animation ends")

	var slow_dry := CatWetness.new()
	_check(slow_dry.dry_seconds > 5.0, "air-drying takes several seconds")
	slow_dry.free()

	hub.queue_free()
	await process_frame


func _test_pond_exit() -> void:
	print("Pond")
	var hub := (load("res://scenes/hub/hub.tscn") as PackedScene).instantiate() as Hub
	root.add_child(hub)
	var cat := hub.get_node("Cat") as CatController
	cat.global_position = Vector2(38.0 * 16 + 24, 200) # above the pond's west end
	for i in 40:
		await physics_frame
	_check(cat.global_position.y > 235.0, "cat sinks into the pond basin")
	Input.action_press(&"move_right")
	Input.action_press(&"jump")
	for i in 240:
		await physics_frame
	Input.action_release(&"move_right")
	Input.action_release(&"jump")
	_check(cat.global_position.x > 46.0 * 16 and cat.global_position.y < 230.0, "cat can climb out of the pond (x=%d y=%d)" % [cat.global_position.x, cat.global_position.y])
	hub.queue_free()
	await process_frame


func _test_scene_flow() -> void:
	print("Scene flow")
	var main := (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	_check(main.get_child(0) is MainMenu, "main menu shown on start")

	(main.get_child(0) as MainMenu).play_requested.emit()
	await process_frame
	_check(main.get_child_count() == 1 and main.get_child(0) is Hub, "play opens the hub")

	(main.get_child(0) as Hub).exit_requested.emit()
	await process_frame
	_check(main.get_child_count() == 1 and main.get_child(0) is MainMenu, "hub exit returns to the menu")

	main.queue_free()
	await process_frame


func _test_touch_controls() -> void:
	print("Touch controls")
	var controls := (load("res://scenes/ui/touch_controls.tscn") as PackedScene).instantiate() as TouchControls
	controls.always_show = true
	root.add_child(controls)
	await process_frame

	var joystick := controls.get_node("Joystick") as Control
	var jump_button := controls.get_node("JumpButton") as Control

	_send_touch(0, true, jump_button.get_global_rect().get_center())
	_check(Input.is_action_pressed(&"jump"), "jump button presses jump action")

	var stick_center := joystick.get_global_rect().get_center()
	_send_touch(1, true, stick_center)
	_send_drag(1, stick_center + Vector2(40, 0))
	_check(Input.is_action_pressed(&"move_right") and not Input.is_action_pressed(&"move_left"), "joystick right presses move_right")
	_send_drag(1, stick_center + Vector2(-40, 0))
	_check(Input.is_action_pressed(&"move_left") and not Input.is_action_pressed(&"move_right"), "joystick left presses move_left")

	_send_touch(1, false, stick_center)
	_send_touch(0, false, jump_button.get_global_rect().get_center())
	_check(not Input.is_action_pressed(&"move_left") and not Input.is_action_pressed(&"jump"), "releasing touches releases actions")

	_send_touch(0, true, jump_button.get_global_rect().get_center())
	controls.queue_free()
	await process_frame
	_check(not Input.is_action_pressed(&"jump"), "removing controls releases held actions")


func _send_touch(index: int, pressed: bool, position: Vector2) -> void:
	# Events are pushed with local coordinates: the headless window is 64x64,
	# so window-to-viewport stretch conversion would move the touch point.
	var event := InputEventScreenTouch.new()
	event.index = index
	event.pressed = pressed
	event.position = position
	root.push_input(event, true)


func _send_drag(index: int, position: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = index
	event.position = position
	root.push_input(event, true)
