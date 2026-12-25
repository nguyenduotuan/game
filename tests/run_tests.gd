extends SceneTree
## Lightweight headless tests (no external framework).
##
## Run from the project root:
##   godot --headless --path . --script res://tests/run_tests.gd
## Exit code is 0 when all checks pass, 1 otherwise.

const REQUIRED_ACTIONS: Array[StringName] = [
	&"move_left", &"move_right", &"jump", &"primary_attack",
	&"ability_primary", &"interact", &"pause", &"inventory", &"sprint", &"dash",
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
	await _test_world_environment()
	await _test_hub()
	await _test_pond_exit()
	await _test_wet_cat()
	await _test_vitals()
	await _test_wildlife()
	await _test_combat()
	await _test_scene_flow()
	await _test_touch_controls()
	await _test_inventory()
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

	cat.move_direction = 0.0
	for i in 60:
		await physics_frame
	cat.move_direction = 1.0
	for i in 40:
		await physics_frame
	_check(absf(cat.velocity.x - cat.walk_speed) < 1.0, "cat walks at walk speed")
	cat.sprint_requested = true
	for i in 40:
		await physics_frame
	_check(absf(cat.velocity.x - cat.sprint_speed) < 1.0, "cat sprints faster than it walks")
	cat.sprint_requested = false
	cat.move_direction = 0.0
	for i in 60:
		await physics_frame

	var jump_reach := await _measure_jump(cat, false, false)
	var sprint_reach := await _measure_jump(cat, true, false)
	var lunge_reach := await _measure_jump(cat, true, true)
	_check(jump_reach > 25.0 and jump_reach < 65.0, "walking jump is short (%.0f px)" % jump_reach)
	_check(sprint_reach > jump_reach * 1.4 and sprint_reach < 110.0, "sprint jump goes further (%.0f px)" % sprint_reach)
	_check(lunge_reach > sprint_reach * 1.2 and lunge_reach < 150.0, "dash-jump lunges furthest (%.0f px)" % lunge_reach)

	cat.position.x = 0.0
	var before_dash := cat.position.x
	cat.dash_requested = true
	for i in 12:
		await physics_frame
	var dash_distance := absf(cat.position.x - before_dash)
	_check(dash_distance > 20.0 and dash_distance < 60.0, "cat dashes a short distance (%.1f px)" % dash_distance)
	_check(cat.dash_cooldown_left > 0.0, "dash starts its cooldown")
	var after_dash := cat.position.x
	cat.dash_requested = true
	for i in 6:
		await physics_frame
	_check(absf(cat.position.x - after_dash) < 1.0, "dash is refused during cooldown")
	for i in 60:
		await physics_frame
	cat.dash_requested = true
	await physics_frame
	await physics_frame
	_check(cat.is_dashing(), "dash works again after the cooldown")

	world.queue_free()
	await process_frame


## Horizontal distance of one jump, starting from a standstill-free run-up.
func _measure_jump(cat: CatController, sprint: bool, dash: bool) -> float:
	cat.position.x = -400.0 # the test floor is 1000 px wide
	cat.velocity = Vector2.ZERO
	cat.move_direction = 1.0
	cat.sprint_requested = sprint
	for i in 40:
		await physics_frame
	cat.dash_cooldown_left = 0.0
	var start_x := cat.position.x
	if dash:
		cat.dash_requested = true
		await physics_frame
	cat.jump_requested = true
	await physics_frame
	cat.jump_requested = false
	for i in 120:
		await physics_frame
		if cat.is_on_floor():
			break
	var reach := cat.position.x - start_x
	cat.sprint_requested = false
	cat.move_direction = 0.0
	for i in 60:
		await physics_frame
	return reach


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


func _test_world_environment() -> void:
	print("World environment")
	var hub := (load("res://scenes/world/world.tscn") as PackedScene).instantiate() as World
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

	_check(World.WORLD_SIZE.x >= 2400 and ground.get_used_rect().end.x * 16 >= World.WORLD_SIZE.x, "world is 2.5x wider than the hub and tiled to its end")
	_check(ground.get_cell_source_id(Vector2i(58, 6)) == -1, "the old east wall is opened up")
	cat.global_position = Vector2(2200.0, 224.0)
	Input.action_press(&"move_right")
	for i in 240:
		await physics_frame
	Input.action_release(&"move_right")
	_check(absf(cat.global_position.x - (World.WORLD_SIZE.x - 106.0)) < 14.0, "far east forest edge blocks the cat (x=%d)" % cat.global_position.x)

	hub.queue_free()
	await process_frame


func _test_hub() -> void:
	print("Hub")
	var hub := (load("res://scenes/hub/hub.tscn") as PackedScene).instantiate() as Hub
	root.add_child(hub)
	var ground := hub.get_node("Ground") as TileMapLayer
	var raised := 0
	for cell in ground.get_used_cells():
		if cell.x >= 2 and cell.x <= 57 and cell.y >= 4 and cell.y <= 13:
			raised += 1
	_check(raised == 0, "hub ground is flat: no platforms between the walls (%d raised cells)" % raised)
	_check(not hub.has_node("Pond") and not hub.has_node("Water"), "hub has no pond")
	_check(hub.find_children("*", "Parallax2D", false, false).size() == 7, "hub keeps the seven parallax layers")

	var cat := hub.get_node("Cat") as CatController
	var teleporter := hub.get_node("Teleporter") as Teleporter
	var use_button := hub.get_node("UI/TouchControls/InteractButton") as Control
	var prompt := teleporter.get_node("Prompt") as Node2D
	var rune := teleporter.get_node("Rune") as Node2D
	var glyph := teleporter.get_node("Rune/Glyph") as Sprite2D
	var light := teleporter.get_node("Rune/GlowLight") as GlowLight
	var activations := [0]
	teleporter.activated.connect(func() -> void: activations[0] += 1)
	for i in 60:
		await physics_frame
	_check(cat.is_on_floor() and absf(cat.global_position.y - 224.0) < 1.0, "cat stands on the flat hub floor")
	_check(not prompt.visible and not use_button.visible, "no interact prompt or button away from the teleporter")
	_check(glyph.modulate.a < 0.3 and is_zero_approx(rune.position.y), "rune is dim and rests on the ground when far away")

	Input.action_press(&"interact")
	await physics_frame
	await physics_frame
	Input.action_release(&"interact")
	_check(activations[0] == 0, "interact does nothing away from the teleporter")

	cat.global_position = Vector2(teleporter.global_position.x + 40.0, 224.0)
	for i in 60:
		await physics_frame
	_check(glyph.modulate.a > 0.95 and light.base_energy > 0.7, "rune glows up when the cat is next to it")
	_check(is_zero_approx(rune.position.y) and not prompt.visible, "rune stays down and no prompt when only near")

	cat.global_position = Vector2(teleporter.global_position.x, 224.0)
	for i in 60:
		await physics_frame
	_check(prompt.visible and use_button.visible, "prompt and touch button show on the teleporter")
	_check(rune.position.y < -5.0, "rune floats when the cat is very close (y=%.1f)" % rune.position.y)

	Input.action_press(&"interact")
	for i in 3:
		await physics_frame
	Input.action_release(&"interact")
	_check(activations[0] == 1, "interact on the teleporter activates it once (%d)" % activations[0])

	teleporter.interaction_enabled = false
	Input.action_press(&"interact")
	for i in 3:
		await physics_frame
	Input.action_release(&"interact")
	teleporter.interaction_enabled = true
	_check(activations[0] == 1, "interact is ignored while an overlay disables interaction")

	cat.global_position = Vector2(teleporter.global_position.x + 80.0, 224.0)
	for i in 60:
		await physics_frame
	_check(not prompt.visible and not use_button.visible, "prompt and button hide after walking away")
	_check(glyph.modulate.a < 0.3 and is_zero_approx(rune.position.y), "rune dims and settles after walking away")

	for side in [[-1, &"move_left", 160.0, 100.0], [1, &"move_right", 800.0, 860.0]]:
		cat.global_position = Vector2(side[2], 224.0)
		Input.action_press(side[1])
		for i in 240:
			await physics_frame
		Input.action_release(side[1])
		var blocked: bool = absf(cat.global_position.x - side[3]) < 14.0
		_check(blocked, "forest edge blocks the cat (moving %s stopped at x=%d)" % [side[1], cat.global_position.x])

	hub.queue_free()
	await process_frame


func _test_wet_cat() -> void:
	print("Wet cat")
	var hub := (load("res://scenes/world/world.tscn") as PackedScene).instantiate() as World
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


func _test_vitals() -> void:
	print("Vitals")
	var vitals := CatVitals.new()
	vitals.max_health = 100.0
	vitals.health = 100.0
	vitals.hunger = 100.0
	_check(is_equal_approx(vitals.hunger_drain_per_second(0.0) * 15.0 * 60.0, 100.0), "standing still empties hunger in 15 minutes")
	_check(is_equal_approx(vitals.hunger_drain_per_second(1.0) * 3.0 * 60.0, 100.0), "moving and jumping empties hunger in 3 minutes")
	var walk := vitals.hunger_drain_per_second(0.5)
	_check(walk > vitals.hunger_drain_per_second(0.0) and walk < vitals.hunger_drain_per_second(1.0), "half activity drains in between")

	vitals.tick(899.0, 0.0)
	_check(vitals.hunger > 0.0 and not vitals.is_starving(), "still not starving just before 15 minutes")
	var died_count := [0]
	vitals.died.connect(func() -> void: died_count[0] += 1)
	vitals.tick(2.0, 0.0)
	_check(vitals.is_starving() and is_equal_approx(vitals.health, 99.9), "damage counts only the second after hunger ran out (%.2f)" % vitals.health)
	vitals.tick(100.0, 0.0)
	_check(is_equal_approx(vitals.health, 89.9), "starvation drains health very slowly (%.2f after 100 s)" % vitals.health)
	vitals.restore_hunger(50.0)
	vitals.tick(100.0, 0.0)
	_check(is_equal_approx(vitals.health, 89.9) and vitals.hunger > 35.0, "eating stops the health loss")
	vitals.tick(60.0 * 60.0, 1.0)
	_check(vitals.is_dead() and vitals.health == 0.0 and died_count[0] == 1, "starving to death emits died exactly once")
	vitals.tick(100.0, 0.0)
	_check(died_count[0] == 1 and vitals.health == 0.0, "a dead cat stops changing")

	var xp := CatVitals.new()
	xp.add_xp(150)
	_check(xp.level == 2 and xp.xp == 50 and xp.xp_needed() == 150, "xp rolls over into the next level")
	vitals.free()
	xp.free()

	var hub := (load("res://scenes/hub/hub.tscn") as PackedScene).instantiate() as Hub
	root.add_child(hub)
	var cat := hub.get_node("Cat") as CatController
	var cat_vitals := cat.get_node("Vitals") as CatVitals
	for i in 60:
		await physics_frame
	var rested := cat_vitals.hunger
	Input.action_press(&"move_right")
	Input.action_press(&"jump")
	for i in 60:
		await physics_frame
	Input.action_release(&"move_right")
	Input.action_release(&"jump")
	var idle_loss := 100.0 - rested
	var active_loss := rested - cat_vitals.hunger
	_check(active_loss > idle_loss * 3.0, "running and jumping drains hunger faster than standing (%.3f vs %.3f)" % [active_loss, idle_loss])

	var hud := hub.get_node("UI/VitalsHud") as VitalsHud
	cat_vitals.hunger = 20.0
	cat_vitals.restore_hunger(0.0)
	_check((hud.get_node("%StatusLabel") as Label).visible and (hud.get_node("%StatusLabel") as Label).text == "HUNGRY", "HUD warns when hungry")
	cat_vitals.hunger = 0.0
	cat_vitals.restore_hunger(0.0)
	cat_vitals.hunger = 0.0
	cat_vitals.tick(1.0, 0.0)
	_check((hud.get_node("%StatusLabel") as Label).text == "STARVING", "HUD shows starving at zero hunger")
	cat_vitals.add_xp(150)
	_check((hud.get_node("%XpBar") as PixelBar).text == "LV2", "HUD shows the level")
	hub.queue_free()
	await process_frame


func _wildlife_floor(width: float = 1200.0) -> Node2D:
	var world := Node2D.new()
	var floor_body := StaticBody2D.new()
	var shape := CollisionShape2D.new()
	var rectangle := RectangleShape2D.new()
	rectangle.size = Vector2(width, 20)
	shape.shape = rectangle
	floor_body.add_child(shape)
	floor_body.position = Vector2(0, 10) # top surface at y = 0
	world.add_child(floor_body)
	root.add_child(world)
	return world


func _test_wildlife() -> void:
	print("Wildlife")
	var sheet_sizes := {"mouse": Vector2i(120, 72), "bird": Vector2i(192, 48), "fish": Vector2i(108, 30)}
	for name: String in sheet_sizes:
		var image := (load("res://assets/sprites/%s_sheet.png" % name) as Texture2D).get_image()
		_check(image.get_size() == sheet_sizes[name], "%s sheet has the expected size" % name)
	var mouse_frames := SheetFrames.build(Mouse.SHEET, Mouse.CELL, Mouse.ANIMATIONS)
	var mouse_image := Mouse.SHEET.get_image()
	var drawn := true
	for animation_name: StringName in Mouse.ANIMATIONS:
		var info: Array = Mouse.ANIMATIONS[animation_name]
		drawn = drawn and mouse_frames.get_frame_count(animation_name) == info[2]
		for column: int in info[2]:
			drawn = drawn and not mouse_image.get_region(Rect2i(column * 20, info[0] * 12, 20, 12)).is_invisible()
	_check(drawn, "every mouse animation frame is drawn")
	var bird_image := Bird.SHEET.get_image()
	var birds_drawn := true
	for species in Bird.SPECIES_COUNT:
		for column in 8:
			birds_drawn = birds_drawn and not bird_image.get_region(Rect2i(column * 24, species * 16, 24, 16)).is_invisible()
	_check(birds_drawn, "every bird frame is drawn")

	# Fish keep inside the water and dart away from a cat faster than the cat walks.
	var world := _wildlife_floor()
	var cat := (load("res://scenes/player/cat.tscn") as PackedScene).instantiate() as CatController
	cat.get_node("LocalInput").free()
	cat.position = Vector2(-300, 0)
	world.add_child(cat)
	var rect := Rect2(0, -22, 100, 14)
	var fish_node := (load("res://scenes/wildlife/fish.tscn") as PackedScene).instantiate() as Fish
	fish_node.water_rect = rect
	fish_node.position = rect.get_center()
	world.add_child(fish_node)
	var inside := true
	for i in 500:
		await physics_frame
		inside = inside and rect.grow(0.01).has_point(fish_node.position)
	_check(inside, "a fish stays inside the pond")
	cat.position = Vector2(fish_node.position.x - 20, 0)
	var start_gap := fish_node.global_position.distance_to(cat.global_position)
	var top_speed := 0.0
	for i in 40:
		await physics_frame
		top_speed = maxf(top_speed, fish_node._velocity.length())
	_check(top_speed > cat.walk_speed * 1.1, "a fish darts faster than the cat walks (%.0f vs %.0f)" % [top_speed, cat.walk_speed])
	_check(fish_node.global_position.distance_to(cat.global_position) > start_gap, "the fish moved away from the cat")
	cat.position = Vector2(-300, 0)

	# A mouse comes out when the cat is far, and bolts into its hole when the cat comes close.
	var hole := (load("res://scenes/wildlife/mouse_hole.tscn") as PackedScene).instantiate() as MouseHole
	hole.position = Vector2(300, -4)
	world.add_child(hole)
	var hole2 := (load("res://scenes/wildlife/mouse_hole.tscn") as PackedScene).instantiate() as MouseHole
	hole2.position = Vector2(380, 0)
	world.add_child(hole2)
	for i in 4:
		await physics_frame
	_check(absf(hole.global_position.y) < 0.6, "a burrow mound sits on the ground surface (y=%.1f)" % hole.global_position.y)
	var mouse := (load("res://scenes/wildlife/mouse.tscn") as PackedScene).instantiate() as Mouse
	mouse.home = hole
	world.add_child(mouse)
	mouse._timer = 0.0
	var sprite := mouse.get_node("Sprite") as AnimatedSprite2D
	var emerged := false
	var farthest := 0.0
	for i in 700:
		await physics_frame
		emerged = emerged or sprite.visible
		farthest = maxf(farthest, absf(mouse.global_position.x - hole.global_position.x))
	_check(emerged, "a mouse comes out of its hole")
	_check(farthest <= Mouse.LEASH + 4.0, "the mouse stays near its burrow (%.0f px)" % farthest)

	while not (mouse._state == Mouse.State.SITTING or mouse._state == Mouse.State.SNIFFING):
		await physics_frame
		if mouse._state == Mouse.State.HIDDEN:
			mouse._timer = 0.0
	mouse.global_position.x = hole.global_position.x + 45.0 # wandered off, so it has to run home
	cat.position = mouse.global_position + Vector2(30, 0)
	var top_mouse_speed := 0.0
	var last_x := mouse.global_position.x
	var fled := false
	for i in 200:
		await physics_frame
		top_mouse_speed = maxf(top_mouse_speed, absf(mouse.global_position.x - last_x) * 60.0)
		last_x = mouse.global_position.x
		fled = fled or mouse._state == Mouse.State.FLEEING
		if mouse._state == Mouse.State.HIDDEN:
			break
	_check(fled, "a mouse flees when the cat comes close")
	_check(top_mouse_speed > cat.walk_speed, "a fleeing mouse is faster than the cat (%.0f px/s)" % top_mouse_speed)
	_check(mouse._state == Mouse.State.HIDDEN and not sprite.visible, "the mouse dives into a hole and disappears")
	cat.position = hole.global_position
	mouse._timer = 0.0
	for i in 120:
		await physics_frame
	_check(not sprite.visible, "a mouse stays hidden while the cat is close")
	world.queue_free()
	await process_frame

	# Birds cross from one screen edge to the other and remove themselves.
	var sky := Node2D.new()
	var camera := Camera2D.new()
	camera.position = Vector2(500, 135)
	sky.add_child(camera)
	root.add_child(sky)
	camera.make_current()
	await process_frame
	var bird := (load("res://scenes/wildlife/bird.tscn") as PackedScene).instantiate() as Bird
	bird.setup(1, 1.0, 200.0, 100.0)
	bird.position = Vector2(500 - 240 - 24, 100)
	sky.add_child(bird)
	var low := 1000.0
	var high := -1000.0
	var frames := 0
	while is_instance_valid(bird) and frames < 400:
		await physics_frame
		frames += 1
		if is_instance_valid(bird):
			low = minf(low, bird.position.y)
			high = maxf(high, bird.position.y)
	_check(not is_instance_valid(bird) or bird.is_queued_for_deletion(), "a bird leaves past the far edge (%d frames)" % frames)
	_check(frames > 120 and frames < 300, "a bird crosses the screen quickly (%d frames)" % frames)
	_check(high - low > 4.0 and high - low < 45.0, "a bird bobs in bounding flight (%.0f px range)" % (high - low))

	var wildlife := (load("res://scenes/wildlife/wildlife.tscn") as PackedScene).instantiate() as Wildlife
	sky.add_child(wildlife)
	wildlife.spawn_birds()
	var spawned := wildlife.get_node("Birds").get_child(0) as Bird
	_check(absf(spawned.position.x - 500.0) > 240.0, "birds spawn outside the screen edge (x=%.0f)" % spawned.position.x)
	_check(wildlife.get_node("Fish").get_child_count() == 4 and wildlife.get_node("Mice").get_child_count() == 4, "wildlife spawns fish and mice")
	sky.queue_free()
	await process_frame

	# In the real world scene every burrow sits on the terrain.
	var level := (load("res://scenes/world/world.tscn") as PackedScene).instantiate()
	root.add_child(level)
	for i in 4:
		await physics_frame
	var grounded := true
	for node in level.get_tree().get_nodes_in_group(MouseHole.GROUP):
		var hole_node := node as MouseHole
		var surface := SurfaceProbe.find(hole_node, hole_node.global_position.x, hole_node.global_position.y - 4.0, 8.0)
		grounded = grounded and not is_nan(surface) and absf(surface - hole_node.global_position.y) < 0.6
	_check(grounded, "every burrow in the world sits on the ground")
	_check(level.get_tree().get_nodes_in_group(MouseHole.GROUP).size() >= 3, "the world has a few burrows")
	level.queue_free()
	await process_frame


func _attack_dummy(world: Node2D, at: Vector2, hit_points: int, xp: int) -> AnimalHealth:
	var dummy := Node2D.new()
	dummy.position = at
	var sprite := Sprite2D.new()
	dummy.add_child(sprite)
	var health := AnimalHealth.new()
	health.max_health = hit_points
	health.xp_reward = xp
	health.hit_offset = Vector2(0, -6)
	health.sprite = sprite
	dummy.add_child(health)
	world.add_child(dummy)
	return health


func _find_label(node: Node, text: String) -> bool:
	for child in node.get_children():
		if (child is Label and (child as Label).text == text) or _find_label(child, text):
			return true
	return false


func _test_combat() -> void:
	print("Combat")
	var attack_events := InputMap.action_get_events(&"primary_attack")
	var has_k := false
	var has_click := false
	for event in attack_events:
		has_k = has_k or (event is InputEventKey and (event as InputEventKey).physical_keycode == KEY_K)
		has_click = has_click or (event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT)
	_check(has_k and has_click, "attack is bound to K and the left mouse button")
	var ability_has_k := false
	for event in InputMap.action_get_events(&"ability_primary"):
		ability_has_k = ability_has_k or (event is InputEventKey and (event as InputEventKey).physical_keycode == KEY_K)
	_check(not ability_has_k, "K no longer triggers the ability action")

	InputMap.add_action(&"test_attack")
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	var key := InputEventKey.new()
	key.physical_keycode = KEY_K
	InputMap.action_add_event(&"test_attack", click)
	InputMap.action_add_event(&"test_attack", key)
	CatAttack.remove_mouse_bindings(&"test_attack")
	var remaining := InputMap.action_get_events(&"test_attack")
	_check(remaining.size() == 1 and remaining[0] is InputEventKey, "mobile builds drop the emulated mouse click but keep the key")
	InputMap.erase_action(&"test_attack")

	var controls := (load("res://scenes/ui/touch_controls.tscn") as PackedScene).instantiate() as TouchControls
	controls.always_show = true
	root.add_child(controls)
	await process_frame
	var attack_button := controls.get_node("AttackButton") as Control
	_send_touch(0, true, attack_button.get_global_rect().get_center())
	_check(Input.is_action_pressed(&"primary_attack"), "the touch ATK button presses the attack action")
	_send_touch(0, false, attack_button.get_global_rect().get_center())
	controls.queue_free()
	await process_frame

	var world := _wildlife_floor()
	var cat := (load("res://scenes/player/cat.tscn") as PackedScene).instantiate() as CatController
	cat.get_node("LocalInput").free()
	cat.position = Vector2(100, 0)
	world.add_child(cat)
	var attack := cat.get_node("Attack") as CatAttack
	var animator := cat.get_node("Visual/Animator") as CatAnimator
	var vitals := cat.get_node("Vitals") as CatVitals
	var visual := cat.get_node("Visual") as Node2D
	for i in 30:
		await physics_frame
	var starts := [0]
	attack.attack_started.connect(func() -> void: starts[0] += 1)

	var front := _attack_dummy(world, Vector2(116, 0), 3, 7)
	var behind := _attack_dummy(world, Vector2(84, 0), 3, 7)
	var far := _attack_dummy(world, Vector2(150, 0), 3, 7)
	Input.action_press(&"primary_attack")
	await physics_frame
	Input.action_release(&"primary_attack")
	await physics_frame
	_check(animator.animation == &"attack", "the cat plays its attack animation")
	for i in 14:
		await physics_frame
	_check(front.health == 2, "an attack hits what is in front of the cat")
	_check(behind.health == 3 and far.health == 3, "it does not hit things behind or out of reach")
	_check(_find_label(world, "1"), "a hit shows a damage number")

	Input.action_press(&"primary_attack")
	await physics_frame
	Input.action_release(&"primary_attack")
	await physics_frame
	_check(starts[0] == 1, "the attack cooldown blocks a second swing right away")
	for i in 40:
		await physics_frame
	visual.scale.x = -1.0
	attack.start_attack()
	for i in 14:
		await physics_frame
	_check(behind.health == 2 and front.health == 2, "a cat facing left hits what is on its left")

	visual.scale.x = 1.0
	front.max_health = 1
	front.health = 1
	var xp_before := vitals.xp
	for i in 40:
		await physics_frame
	attack.start_attack()
	for i in 14:
		await physics_frame
	_check(not front.alive and not front.is_in_group(AnimalHealth.GROUP), "a killed animal is dead and no longer attackable")
	_check(vitals.xp == xp_before + 7, "a kill gives experience (%d -> %d)" % [xp_before, vitals.xp])
	_check(not _find_label(world, "KO!"), "a kill is quiet: no KO text")
	_check(((front.get_parent().get_child(0) as Sprite2D).material as ShaderMaterial).get_shader_parameter(&"flash") > 0.1, "the killed animal glows")
	for dummy in [front, behind, far]:
		dummy.get_parent().queue_free()

	# Each animal reacts to hits in its own way.
	var hole := (load("res://scenes/wildlife/mouse_hole.tscn") as PackedScene).instantiate() as MouseHole
	hole.position = Vector2(300, 0)
	world.add_child(hole)
	var mouse := (load("res://scenes/wildlife/mouse.tscn") as PackedScene).instantiate() as Mouse
	mouse.home = hole
	world.add_child(mouse)
	var mouse_gone := [false]
	mouse.gone.connect(func() -> void: mouse_gone[0] = true)
	var mouse_health := mouse.get_node("Health") as AnimalHealth
	var mouse_sprite := mouse.get_node("Sprite") as AnimatedSprite2D
	for i in 4:
		await physics_frame
	_check(not mouse_health.can_be_hit(), "a mouse hidden in its hole cannot be hit")
	mouse._timer = 0.0
	while not mouse_sprite.visible:
		await physics_frame
	mouse._state = Mouse.State.SITTING
	mouse._timer = 100.0
	mouse_health.take_hit(1, mouse.global_position + Vector2(-10, 0))
	_check(mouse._state == Mouse.State.STUNNED and mouse_health.health == 1, "the first hit stuns the mouse")
	var start_x := mouse.global_position.x
	for i in 10:
		await physics_frame
	_check(mouse.global_position.x > start_x + 1.0, "a hit mouse is knocked back")
	for i in 40:
		await physics_frame
	_check(mouse._state == Mouse.State.FLEEING or mouse._state == Mouse.State.DUCKING or mouse._state == Mouse.State.HIDDEN, "a wounded mouse panics and runs for a hole")
	mouse._state = Mouse.State.SITTING
	mouse._sprite.visible = true
	mouse_health.take_hit(1, mouse.global_position + Vector2(-10, 0))
	_check(mouse._state == Mouse.State.DEAD, "the second hit kills the mouse")
	_check(mouse_sprite.flip_v and mouse_sprite.rotation == 0.0, "a killed mouse just lies down, no tumbling")
	for i in 8:
		await physics_frame
	_check(mouse_sprite.flip_v and (mouse.get_node("DeadMark") as Node2D).visible, "the mouse lies belly-up with X eyes")
	for i in 60:
		await physics_frame
	_check(mouse_gone[0] and not is_instance_valid(mouse), "the corpse fades away and is removed")

	var fish := (load("res://scenes/wildlife/fish.tscn") as PackedScene).instantiate() as Fish
	fish.water_rect = Rect2(0, -30, 100, 20)
	fish.position = Vector2(50, -15)
	world.add_child(fish)
	var fish_gone := [false]
	fish.gone.connect(func() -> void: fish_gone[0] = true)
	await physics_frame
	var fish_start_y := fish.position.y
	(fish.get_node("Health") as AnimalHealth).take_hit(1, fish.global_position + Vector2(-10, 0))
	for i in 20:
		await physics_frame
	_check((fish.get_node("Sprite") as AnimatedSprite2D).flip_v and fish.position.y < fish_start_y, "a killed fish turns belly-up and floats up")
	for i in 60:
		await physics_frame
	_check(fish_gone[0], "a dead fish fades away")

	var sky := Node2D.new()
	var camera := Camera2D.new()
	camera.position = Vector2(500, 135)
	sky.add_child(camera)
	world.add_child(sky)
	camera.make_current()
	var bird := (load("res://scenes/wildlife/bird.tscn") as PackedScene).instantiate() as Bird
	bird.setup(0, 1.0, 200.0, -60.0)
	bird.position = Vector2(100, -60)
	world.add_child(bird)
	var bird_gone := [false]
	bird.gone.connect(func() -> void: bird_gone[0] = true)
	await physics_frame
	(bird.get_node("Health") as AnimalHealth).take_hit(1, bird.global_position + Vector2(-10, 0))
	for i in 6:
		await physics_frame
	_check(bird.get_node("Sprite").rotation == 0.0 and (bird.get_node("Sprite") as AnimatedSprite2D).flip_v, "a shot bird drops belly-up without tumbling")
	for i in 50:
		await physics_frame
	_check(bird_gone[0], "the dead bird fades away")
	world.queue_free()
	await process_frame

	# Killed fish and mice are replaced after a while.
	var wildlife_root := Node2D.new()
	var floor_node := _wildlife_floor()
	var wildlife := (load("res://scenes/wildlife/wildlife.tscn") as PackedScene).instantiate() as Wildlife
	wildlife.respawn_delay = Vector2(0.1, 0.2)
	floor_node.add_child(wildlife)
	wildlife_root.free()
	await physics_frame
	var fish_root := wildlife.get_node("Fish")
	var victim := fish_root.get_child(0) as Fish
	(victim.get_node("Health") as AnimalHealth).take_hit(1, victim.global_position + Vector2(-5, 0))
	for i in 420:
		await physics_frame
	var alive := 0
	for f in fish_root.get_children():
		if not (f as Fish)._dead:
			alive += 1
	_check(alive == 4, "a killed fish is replaced (%d alive)" % alive)
	floor_node.queue_free()
	await process_frame


func _test_pond_exit() -> void:
	print("Pond")
	var hub := (load("res://scenes/world/world.tscn") as PackedScene).instantiate() as World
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
	_check(_current_scene(main) is MainMenu, "main menu shown on start")

	var music := main.get_node("Music") as AudioStreamPlayer
	_check(music.playing and (music.stream as AudioStreamMP3).loop, "background music plays and loops")

	(_current_scene(main) as MainMenu).play_requested.emit()
	await process_frame
	_check(main.get_child_count() == 2 and _current_scene(main) is Hub, "play opens the hub")
	_check(music.playing, "music keeps playing across scene changes")

	(_current_scene(main) as Hub).mode_selection_requested.emit()
	await process_frame
	_check(main.get_child_count() == 2 and _current_scene(main) is GameModeMenu, "teleporter opens the mode selection")

	(_current_scene(main) as GameModeMenu).back_requested.emit()
	await process_frame
	_check(main.get_child_count() == 2 and _current_scene(main) is Hub, "mode selection back returns to the hub")

	(_current_scene(main) as Hub).mode_selection_requested.emit()
	await process_frame
	(_current_scene(main) as GameModeMenu).mode_selected.emit(&"unknown")
	await process_frame
	_check(_current_scene(main) is GameModeMenu, "an unknown mode keeps the mode selection open")
	(_current_scene(main) as GameModeMenu).mode_selected.emit(GameModeMenu.MODE_INFINITE)
	await process_frame
	_check(main.get_child_count() == 2 and _current_scene(main) is World, "Infinite mode opens the world")

	(_current_scene(main) as World).exit_requested.emit()
	await process_frame
	_check(_current_scene(main) is Hub, "world exit returns to the hub")

	(_current_scene(main) as Hub).exit_requested.emit()
	await process_frame
	_check(main.get_child_count() == 2 and _current_scene(main) is MainMenu, "hub exit returns to the menu")

	main.queue_free()
	await process_frame


## Main keeps the Music player as its first child; the active scene is the last.
func _current_scene(main: Node) -> Node:
	return main.get_child(main.get_child_count() - 1)


func _test_inventory() -> void:
	print("Inventory")
	var hub := (load("res://scenes/hub/hub.tscn") as PackedScene).instantiate() as Hub
	root.add_child(hub)
	await process_frame
	var panel := hub.get_node("UI/InventoryPanel") as InventoryPanel
	var cat_input := hub.get_node("Cat/LocalInput") as LocalCatInput
	var cat := hub.get_node("Cat") as CatController
	var exits := [0]
	hub.exit_requested.connect(func() -> void: exits[0] += 1)

	_check(not panel.visible, "inventory starts closed")
	Input.action_press(&"inventory")
	await process_frame
	Input.action_release(&"inventory")
	await process_frame
	_check(panel.visible and not cat_input.input_enabled, "B opens the inventory and blocks cat input")

	var start_x := cat.global_position.x
	Input.action_press(&"move_right")
	for i in 30:
		await physics_frame
	Input.action_release(&"move_right")
	_check(is_equal_approx(cat.global_position.x, start_x), "cat does not move while the inventory is open")

	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.physical_keycode = KEY_ESCAPE
	esc.pressed = true
	Input.parse_input_event(esc)
	await process_frame
	await process_frame
	_check(not panel.visible and cat_input.input_enabled, "Esc closes the inventory")
	_check(exits[0] == 0, "Esc closing the inventory does not leave the hub")
	hub.queue_free()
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
