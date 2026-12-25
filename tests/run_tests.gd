extends SceneTree
## Lightweight headless tests (no external framework).
##
## Run from the project root:
##   godot --headless --path . --script res://tests/run_tests.gd
## Exit code is 0 when all checks pass, 1 otherwise.

const REQUIRED_ACTIONS: Array[StringName] = [
	&"move_left", &"move_right", &"jump", &"primary_attack",
	&"ability_primary", &"interact", &"pause", &"inventory", &"sprint", &"dash", &"aim_up", &"aim_down",
]

const SCRATCH_PROFILE := "user://test_profile.json"

var _failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	# `-- cards` runs only the card game tests (fast).
	if "cards" in OS.get_cmdline_user_args():
		await _run_card_tests()
		_finish()
		return
	_test_project_settings()
	_test_input_actions()
	await _test_cat_movement()
	await _test_wall_climb()
	await _test_cat_stacking()
	await _test_cat_animation()
	await _test_hold_to_jump()
	await _test_world_environment()
	await _test_infinite_waves()
	await _test_hub()
	await _test_pond_exit()
	await _test_wet_cat()
	await _test_vitals()
	await _test_wildlife()
	await _test_combat()
	_test_races()
	await _test_abilities()
	_test_run_cards()
	_test_wave_rules()
	_test_wave_prep()
	await _test_enemy_sprites()
	await _test_forest_map()
	_test_ground_nav()
	await _test_enemy_pathing()
	await _test_wave_mode()
	await _test_cat_damage()
	await _test_bot()
	await _test_name_tag()
	_test_profile()
	await _test_profile_recorder()
	await _test_menus()
	await _test_arenas()
	await _test_pvp_match()
	await _test_multiplayer()
	await _test_scene_flow()
	await _test_soulmate()
	await _test_party_host_picking_last()
	await _test_screen_transition()
	await _test_touch_controls()
	await _test_inventory()
	await _run_card_tests()
	_finish()


func _run_card_tests() -> void:
	_test_card_rules()
	_test_poker_rules()
	_test_poker_round()
	_test_blackjack_round()
	_test_blind_auction()
	_test_hand_games()
	_test_skip_bo()
	_test_hand_game_actions()
	_test_special_card_effects()
	await _test_blackjack_mode()
	await _test_hand_game_mode()
	await _test_card_game_flow()


func _finish() -> void:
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


func _test_wall_climb() -> void:
	print("Wall climbing")
	var world := Node2D.new()
	var floor_body := StaticBody2D.new()
	var floor_shape := CollisionShape2D.new()
	var floor_rect := RectangleShape2D.new()
	floor_rect.size = Vector2(200, 20)
	floor_shape.shape = floor_rect
	floor_body.add_child(floor_shape)
	floor_body.position = Vector2(100, 100)
	world.add_child(floor_body)

	var wall := StaticBody2D.new()
	var wall_shape := CollisionShape2D.new()
	var wall_rect := RectangleShape2D.new()
	wall_rect.size = Vector2(8, 110)
	wall_shape.shape = wall_rect
	wall.add_child(wall_shape)
	wall.position = Vector2(12, 35)
	world.add_child(wall)

	var cat := (load("res://scenes/player/cat.tscn") as PackedScene).instantiate() as CatController
	cat.get_node("LocalInput").free()
	cat.wall_climb_enabled = true
	cat.position = Vector2(0, 90)
	world.add_child(cat)
	root.add_child(world)
	cat.move_direction = 1.0
	for _frame in 60:
		await physics_frame
	_check(cat.position.y < 70.0, "a cat can climb upward while pressing into a wall")
	var before_jump := cat.position
	cat.move_direction = 0.0
	cat.jump_requested = true
	for _frame in 2:
		await physics_frame
	_check(cat.position.x < before_jump.x and cat.position.y < before_jump.y, "a wall jump pushes the cat away and upward")
	world.queue_free()
	await process_frame


func _test_cat_stacking() -> void:
	print("Cat stacking")
	var world := Node2D.new()
	var floor_body := StaticBody2D.new()
	var floor_shape := CollisionShape2D.new()
	var floor_rect := RectangleShape2D.new()
	floor_rect.size = Vector2(300, 20)
	floor_shape.shape = floor_rect
	floor_body.add_child(floor_shape)
	floor_body.position = Vector2(150, 110)
	world.add_child(floor_body)

	var lower := (load("res://scenes/player/cat.tscn") as PackedScene).instantiate() as CatController
	lower.get_node("LocalInput").free()
	lower.collision_mask = 3
	lower.position = Vector2(100, 100)
	world.add_child(lower)
	var upper := (load("res://scenes/player/cat.tscn") as PackedScene).instantiate() as CatController
	upper.get_node("LocalInput").free()
	upper.collision_mask = 3
	upper.position = Vector2(100, 35)
	world.add_child(upper)
	root.add_child(world)
	for _frame in 90:
		await physics_frame
	_check(lower.is_on_floor() and upper.is_on_floor() and upper.position.y < lower.position.y - 8.0, "a cat can land and stand on another cat")
	world.queue_free()
	await process_frame


func _test_cat_animation() -> void:
	print("Cat animation")
	var frames := CatAnimator.build_frames(CatAnimator.SHEET)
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


func _test_infinite_waves() -> void:
	print("Infinite waves and loot")
	_remove_scratch_profile()
	var profile := PlayerProfile.new()
	profile.inventory.add_item("claws_uncommon")
	profile.inventory.equip("claws_uncommon")
	profile.inventory.add_item("helmet_common")
	profile.inventory.add_item("mouse_meat", 2)
	var world := (load("res://scenes/world/world.tscn") as PackedScene).instantiate() as World
	world.profile = profile
	world.profile_path = SCRATCH_PROFILE
	root.add_child(world)
	await process_frame
	await process_frame
	_check(world._wave_level == 1 and world._wave_total == 2 and world._enemies.size() == 2, "Infinite starts an endless forest wave with two spirits")
	_check(world._wave_label.text == "WAVE 1 STARTING", "the HUD announces the starting wave")
	_check(world._inventory._gear_buttons.size() == 5 and (world._inventory._gear_icons["claws"] as ItemIcon).item_id == "claws_uncommon", "the inventory shows the equipped claws around the cat")
	_check((world.get_node("Cat/Equipment") as CatEquipment).attack_bonus() > 0.0, "equipped claws improve cat attack damage")
	world._inventory._bag_buttons[0].pressed.emit()
	_check(profile.inventory.equipment.get("helmet") == "helmet_common", "clicking a bag icon equips that item's matching slot")
	world._inventory._bag_buttons[0].pressed.emit()
	_check(profile.inventory.item_count("mouse_meat") == 1, "clicking a food icon consumes one item")

	var first := world._enemies.values()[0] as SpiritEnemy
	first.health.take_hit(1000.0, world._player.global_position, world._player)
	world._wave_banner_left = 0.0
	world._update_wave_hud()
	_check(world._wave_defeated == 1 and world._wave_label.text.contains("SPIRITS 1/2"), "the HUD tracks defeated enemies in the current wave")
	var remaining := world._enemies.values()[0] as SpiritEnemy
	remaining.health.take_hit(1000.0, world._player.global_position, world._player)
	_check(profile.infinite_levels_completed == 1, "clearing a wave saves Infinite progress")
	_check(world._prep.is_active() and is_equal_approx(world._prep.left, WavePrep.SECONDS), "a cleared wave starts the 20 second preparation")
	world._update_wave_hud()
	_check(world._wave_label.text.contains("NEXT IN") and world._wave_label.text.contains("SKIP"), "the host sees the countdown and how to skip it")
	var skip_event := InputEventAction.new()
	skip_event.action = &"interact"
	skip_event.pressed = true
	world._unhandled_input(skip_event)
	_check(world._wave_level == 2 and not world._prep.is_active(), "the host can skip the preparation to start the next wave")

	world._start_wave(5)
	var bosses := 0
	for enemy: Variant in world._enemies.values():
		bosses += 1 if (enemy as SpiritEnemy).boss else 0
	_check(world._wave_total == 5 and bosses == 1, "every fifth wave includes one boss alongside regular spirits")

	world._player.global_position = Vector2(400.0, 224.0)
	world.spawn_animal_food("fish_meat", world._player.global_position, 1.0)
	var newest_drop := int(world._drops.keys().back())
	world.request_collect_drop(newest_drop)
	_check(profile.inventory.item_count("fish_meat") == 1, "collecting a wildlife food drop adds it to the persistent inventory")
	_check(ProfileStore.load_profile(SCRATCH_PROFILE).inventory.item_count("fish_meat") == 1, "collected food survives a profile reload")

	var rising := true
	var legendary_stats := 0
	for slot in ItemCatalog.EQUIPMENT_SLOTS:
		var previous_total := 0.0
		for rarity in ItemCatalog.RARITY_NAMES.size():
			var total := 0.0
			var item_stats := ItemCatalog.stats(ItemCatalog.equipment_id(slot, rarity))
			for value: float in item_stats.values():
				total += value
			rising = rising and total > previous_total
			previous_total = total
			if rarity == ItemCatalog.Rarity.LEGENDARY:
				legendary_stats = maxi(legendary_stats, item_stats.size())
	_check(rising and legendary_stats >= 3, "every slot has five rarities with growing stats, and legendary gear gains extra affixes")
	_check(ItemCatalog.pick_rarity(false, 0.0) == ItemCatalog.Rarity.COMMON and ItemCatalog.pick_rarity(true, 0.999) == ItemCatalog.Rarity.LEGENDARY, "rarity rolls span common to legendary")
	_check(ItemCatalog.drop_chance(false) < 0.5 and ItemCatalog.drop_chance(true) > ItemCatalog.drop_chance(false), "ordinary spirits often drop nothing and bosses drop far more often")
	var normal_good := ItemCatalog.rarity_weights(false)[3] + ItemCatalog.rarity_weights(false)[4]
	var boss_good := ItemCatalog.rarity_weights(true)[3] + ItemCatalog.rarity_weights(true)[4]
	_check(ItemCatalog.rarity_weights(false)[0] > ItemCatalog.rarity_weights(false)[4] and boss_good > normal_good * 4.0, "rarer tiers are less likely, and bosses favour them")
	_check(ItemCatalog.describe("claws_legendary").contains("CRIT"), "item descriptions list their stats")

	var distance := absf(world._spawn_position(0).x - world._player.global_position.x)
	_check(distance >= 200.0, "spirits spawn beyond the screen edge, out of the forest (%.0f px)" % distance)
	var plain_cat := (load("res://scenes/player/cat.tscn") as PackedScene).instantiate() as CatController
	plain_cat.get_node("LocalInput").free()
	root.add_child(plain_cat)
	await process_frame
	var plain_speed := plain_cat.speed_multiplier
	(plain_cat.get_node("Equipment") as CatEquipment)._refresh()
	_check((plain_cat.get_node("Vitals") as CatVitals).max_health == 100.0 and plain_cat.speed_multiplier == plain_speed, "a cat without a bound inventory (PvP) is left untouched by equipment")
	var geared := PlayerInventory.new()
	geared.add_item("body_legendary")
	geared.equip("body_legendary")
	(plain_cat.get_node("Equipment") as CatEquipment).bind(geared)
	_check((plain_cat.get_node("Vitals") as CatVitals).max_health > 100.0, "equipped armour raises maximum health")
	plain_cat.queue_free()
	world.queue_free()
	await process_frame
	_remove_scratch_profile()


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

	cat.global_position = Vector2(teleporter.global_position.x + 40.0, teleporter.global_position.y - 1.0)
	for i in 60:
		await physics_frame
	_check(glyph.modulate.a > 0.95 and light.base_energy > 0.7, "rune glows up when the cat is next to it")
	_check(is_zero_approx(rune.position.y) and not prompt.visible, "rune stays down and no prompt when only near")

	cat.global_position = teleporter.global_position + Vector2(0.0, -1.0)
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

	# The cat statue opens the profile and shares the USE button with the teleporter.
	var statue := hub.get_node("ProfileStatue") as ProfileStatue
	var statue_prompt := statue.get_node("Prompt") as Node2D
	var statue_glow := statue.get_node("Glow") as Sprite2D
	var statue_light := statue.get_node("GlowLight") as GlowLight
	var profile_requests := [0]
	hub.profile_requested.connect(func() -> void: profile_requests[0] += 1)
	_check(statue.global_position.x < teleporter.global_position.x - 200.0, "the statue stands on the left of the hub, away from the teleporter")
	_check(statue_glow.modulate.a < 0.3 and not statue_prompt.visible, "the statue is dim with no prompt when the cat is far")

	cat.global_position = Vector2(statue.global_position.x + 40.0, 224.0)
	for i in 60:
		await physics_frame
	_check(statue_glow.modulate.a > 0.95 and statue_light.base_energy > 0.6, "the statue's eyes glow when the cat is next to it")
	_check(not statue_prompt.visible and not use_button.visible, "no prompt or touch button when only near the statue")

	cat.global_position = Vector2(statue.global_position.x, 224.0)
	for i in 60:
		await physics_frame
	_check(statue_prompt.visible and use_button.visible, "prompt and touch button show at the statue")
	Input.action_press(&"interact")
	for i in 3:
		await physics_frame
	Input.action_release(&"interact")
	_check(profile_requests[0] == 1 and activations[0] == 1, "interact at the statue asks for the profile, not the mode selection (%d, %d)" % [profile_requests[0], activations[0]])

	statue.interaction_enabled = false
	Input.action_press(&"interact")
	for i in 3:
		await physics_frame
	Input.action_release(&"interact")
	statue.interaction_enabled = true
	_check(profile_requests[0] == 1, "the statue ignores interact while an overlay disables interaction")

	cat.global_position = Vector2(statue.global_position.x + 80.0, 224.0)
	for i in 60:
		await physics_frame
	_check(not statue_prompt.visible and not use_button.visible and statue_glow.modulate.a < 0.3, "the statue dims and its prompt hides after walking away")

	cat.global_position = teleporter.global_position + Vector2(0.0, -1.0)
	for i in 60:
		await physics_frame
	Input.action_press(&"interact")
	for i in 3:
		await physics_frame
	Input.action_release(&"interact")
	_check(activations[0] == 2 and profile_requests[0] == 1, "the teleporter still works next to the statue (%d, %d)" % [activations[0], profile_requests[0]])
	cat.global_position = Vector2(teleporter.global_position.x + 80.0, 224.0)
	for i in 60:
		await physics_frame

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


func _attack_dummy(world: Node2D, at: Vector2, hit_points: float, xp: int) -> AnimalHealth:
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

	var front := _attack_dummy(world, Vector2(116, 0), 30.0, 7)
	var behind := _attack_dummy(world, Vector2(84, 0), 30.0, 7)
	var far := _attack_dummy(world, Vector2(150, 0), 30.0, 7)
	cat.attack_requested = true
	await physics_frame
	await physics_frame
	_check(animator.animation == &"attack", "the cat plays its attack animation")
	for i in 14:
		await physics_frame
	_check(front.health == 20.0, "an attack hits what is in front of the cat")
	_check(behind.health == 30.0 and far.health == 30.0, "it does not hit things behind or out of reach")
	_check(_find_label(world, "10"), "a hit shows a damage number")

	cat.attack_requested = true
	await physics_frame
	await physics_frame
	_check(starts[0] == 1, "the attack cooldown blocks a second swing right away")
	for i in 40:
		await physics_frame
	visual.scale.x = -1.0
	attack.start_attack()
	for i in 14:
		await physics_frame
	_check(behind.health == 20.0 and front.health == 20.0, "a cat facing left hits what is on its left")

	visual.scale.x = 1.0
	front.max_health = 10.0
	front.health = 10.0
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
	mouse_health.take_hit(10.0, mouse.global_position + Vector2(-10, 0))
	_check(mouse._state == Mouse.State.STUNNED and mouse_health.health == 10.0, "the first hit stuns the mouse")
	var start_x := mouse.global_position.x
	for i in 10:
		await physics_frame
	_check(mouse.global_position.x > start_x + 1.0, "a hit mouse is knocked back")
	for i in 40:
		await physics_frame
	_check(mouse._state == Mouse.State.FLEEING or mouse._state == Mouse.State.DUCKING or mouse._state == Mouse.State.HIDDEN, "a wounded mouse panics and runs for a hole")
	mouse._state = Mouse.State.SITTING
	mouse._sprite.visible = true
	mouse_health.take_hit(10.0, mouse.global_position + Vector2(-10, 0))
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
	(fish.get_node("Health") as AnimalHealth).take_hit(10.0, fish.global_position + Vector2(-10, 0))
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
	(bird.get_node("Health") as AnimalHealth).take_hit(10.0, bird.global_position + Vector2(-10, 0))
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
	(victim.get_node("Health") as AnimalHealth).take_hit(10.0, victim.global_position + Vector2(-5, 0))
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
	main.set(&"profile_path", SCRATCH_PROFILE)
	_remove_scratch_profile()
	root.add_child(main)
	await process_frame
	_check(_current_scene(main) is MainMenu, "main menu shown on start")

	var music := main.get_node("Music") as AudioStreamPlayer
	_check(music.playing and (music.stream as AudioStreamMP3).loop, "background music plays and loops")
	_check(music.stream == Main.MENU_MUSIC, "the main menu plays the menu track")
	_check([Main.MENU_MUSIC, Main.HUB_MUSIC, Main.MODE_MENU_MUSIC, Main.GAMEPLAY_MUSIC].all(func(track: AudioStream) -> bool: return (track as AudioStreamMP3).loop), "every music track loops")

	(_current_scene(main) as MainMenu).play_requested.emit()
	await process_frame
	_check(main.get_child_count() == 4 and _current_scene(main) is Hub, "play opens the hub")
	_check(music.playing and music.stream == Main.HUB_MUSIC, "the hub plays its own track")

	(_current_scene(main) as Hub).profile_requested.emit()
	await process_frame
	_check(_current_scene(main) is ProfileMenu, "the hub's profile request opens the profile editor")
	(_current_scene(main) as ProfileMenu).name_changed.emit("Hub Cat")
	(_current_scene(main) as ProfileMenu).back_requested.emit()
	await process_frame
	_check(_current_scene(main) is Hub and ProfileStore.load_profile(SCRATCH_PROFILE).display_name == "Hub Cat", "hub profile changes are saved and return to the hub")
	_check(((_current_scene(main) as Hub).get_node("Cat/NameTag") as CatNameTag).text == "Hub Cat", "the hub cat shows the chosen name")

	(_current_scene(main) as Hub).mode_selection_requested.emit()
	await process_frame
	_check(main.get_child_count() == 4 and _current_scene(main) is GameModeMenu, "teleporter opens the mode selection")
	_check(music.playing and music.stream == Main.MODE_MENU_MUSIC, "the mode selection plays its own track")

	(_current_scene(main) as GameModeMenu).back_requested.emit()
	await process_frame
	_check(main.get_child_count() == 4 and _current_scene(main) is Hub, "mode selection back returns to the hub")

	(_current_scene(main) as Hub).mode_selection_requested.emit()
	await process_frame
	(_current_scene(main) as GameModeMenu).mode_selected.emit(&"unknown")
	await process_frame
	_check(_current_scene(main) is GameModeMenu, "an unknown mode keeps the mode selection open")

	(_current_scene(main) as GameModeMenu).mode_selected.emit(GameModeMenu.MODE_SOULMATE)
	await process_frame
	_check(_current_scene(main) is PartyMenu and (_current_scene(main) as PartyMenu).mode == GameModeMenu.MODE_SOULMATE, "Soulmate uses the existing LAN party flow")
	_check(not _find_button(_current_scene(main), "Play solo").visible, "Soulmate requires two network players")
	(_current_scene(main) as PartyMenu).back_requested.emit()
	await process_frame

	(_current_scene(main) as GameModeMenu).mode_selected.emit(GameModeMenu.MODE_INFINITE)
	await process_frame
	_check(_current_scene(main) is PartyMenu, "a mode first opens the party menu")
	(_current_scene(main) as PartyMenu).back_requested.emit()
	await process_frame
	_check(_current_scene(main) is GameModeMenu, "party menu back returns to the mode selection")
	(_current_scene(main) as GameModeMenu).mode_selected.emit(GameModeMenu.MODE_INFINITE)
	await process_frame
	(_current_scene(main) as PartyMenu).solo_requested.emit()
	await process_frame
	_check(main.get_child_count() == 4 and _current_scene(main) is RaceSelectMenu, "playing solo asks for a race first")
	_check(music.stream == Main.MODE_MENU_MUSIC, "the race selection keeps the mode selection track")
	(_current_scene(main) as RaceSelectMenu).back_requested.emit()
	await process_frame
	_check(_current_scene(main) is GameModeMenu, "race selection back returns to the mode selection")
	(_current_scene(main) as GameModeMenu).mode_selected.emit(GameModeMenu.MODE_INFINITE)
	await process_frame
	(_current_scene(main) as PartyMenu).solo_requested.emit()
	await process_frame
	var bengal := RaceCatalog.find(&"bengal")
	(_current_scene(main) as RaceSelectMenu).race_selected.emit(bengal)
	await process_frame
	_check(main.get_child_count() == 4 and _current_scene(main) is WaveMode, "the chosen race opens the solo Infinite forest wave map")
	_check(((_current_scene(main) as WaveMode).get_node("Cat/Race") as CatRaceState).race == bengal, "the forest cat plays the chosen race")
	_check(((_current_scene(main) as WaveMode).get_node("Cat/NameTag") as CatNameTag).text == "Hub Cat", "the forest cat shows the chosen name")
	_check(music.playing and music.stream == Main.GAMEPLAY_MUSIC, "Infinite plays the gameplay track")

	(_current_scene(main) as WaveMode).exit_requested.emit()
	await process_frame
	_check(_current_scene(main) is Hub, "world exit returns to the hub")
	_check(music.playing and music.stream == Main.HUB_MUSIC, "leaving Infinite brings the hub track back")
	_check(((_current_scene(main) as Hub).get_node("Cat/Race") as CatRaceState).race == bengal, "the hub keeps the chosen race")

	(_current_scene(main) as Hub).mode_selection_requested.emit()
	await process_frame
	(_current_scene(main) as GameModeMenu).mode_selected.emit(GameModeMenu.MODE_PVP)
	await process_frame
	(_current_scene(main) as PartyMenu).solo_requested.emit()
	await process_frame
	_check(_current_scene(main) is RaceSelectMenu, "entering PvP asks for a race first")
	var siamese := RaceCatalog.find(&"siamese")
	(_current_scene(main) as RaceSelectMenu).race_selected.emit(siamese)
	await process_frame
	_check(_current_scene(main) is MapSelectMenu, "the race is followed by the map selection")
	_check(music.stream == Main.MODE_MENU_MUSIC, "the map selection keeps the mode selection track")
	(_current_scene(main) as MapSelectMenu).back_requested.emit()
	await process_frame
	_check(_current_scene(main) is RaceSelectMenu, "map selection back returns to the race selection")
	(_current_scene(main) as RaceSelectMenu).race_selected.emit(siamese)
	await process_frame
	(_current_scene(main) as MapSelectMenu).map_selected.emit(ArenaCatalog.ARENAS[1])
	await process_frame
	var match_scene := _current_scene(main) as PvpMatch
	_check(match_scene != null and match_scene.local_race == siamese and match_scene.arena_info == ArenaCatalog.ARENAS[1], "the map opens a PvP match with the chosen race")
	_check(music.playing and music.stream == Main.GAMEPLAY_MUSIC, "PvP plays the gameplay track")
	var local := match_scene.fighter_by_id(PvpMatch.LOCAL_ID)
	var bot := match_scene.fighter_by_id(PvpMatch.BOT_ID)
	for life in MatchRules.LIVES_PER_CAT:
		bot.in_play = true
		bot.vitals.revive()
		bot.hurtbox.alive = true
		bot.hurtbox.make_invulnerable(0.0)
		(local.cat.get_node("Attack") as CatAttack).land_hit(bot.hurtbox, 10000.0)
	await process_frame
	var results := _current_scene(main) as ResultsMenu
	_check(results != null and results.stats.totals[PvpMatch.LOCAL_ID]["kills"] == 3, "the completed match opens results with the final hit included")
	_check(_find_label(results, "Hub Cat") and _find_label(results, "Bot"), "results show the participants")
	var results_column := results.get_node("%Column") as Control
	_check(results_column.get_combined_minimum_size().x <= 480.0 and results_column.get_combined_minimum_size().y <= 270.0, "the results fit the internal viewport")
	(results.get_node("%RematchButton") as Button).pressed.emit()
	await process_frame
	match_scene = _current_scene(main) as PvpMatch
	_check(match_scene != null and match_scene.arena_info == ArenaCatalog.ARENAS[1] and match_scene.local_race == siamese and match_scene.stats.totals[PvpMatch.LOCAL_ID]["kills"] == 0, "rematch starts fresh with the same arena and race")
	match_scene.results_ready.emit(match_scene.stats, PvpMatch.BOT_ID)
	await process_frame
	results = _current_scene(main) as ResultsMenu
	(results.get_node("%HubButton") as Button).pressed.emit()
	await process_frame
	_check(_current_scene(main) is Hub, "results can return to the hub")

	(_current_scene(main) as Hub).exit_requested.emit()
	await process_frame
	_check(main.get_child_count() == 4 and _current_scene(main) is MainMenu, "hub exit returns to the menu")
	_check(music.playing and music.stream == Main.MENU_MUSIC, "the menu track returns on the main menu")

	(_current_scene(main) as MainMenu).profile_requested.emit()
	await process_frame
	_check(_current_scene(main) is ProfileMenu, "the main menu opens the profile")
	(_current_scene(main) as ProfileMenu).name_changed.emit("Mimi")
	_check(main.call(&"get_profile").display_name == "Mimi" and ProfileStore.load_profile(SCRATCH_PROFILE).display_name == "Mimi", "renaming the profile saves it")
	(_current_scene(main) as ProfileMenu).back_requested.emit()
	await process_frame
	_check(_current_scene(main) is MainMenu, "the profile back returns to the menu")

	main.queue_free()
	await process_frame
	_remove_scratch_profile()


## Main keeps the Music player and the ScreenTransition as its first children; the active scene is the last.
func _current_scene(main: Node) -> Node:
	return main.get_child(main.get_child_count() - 1)


func _test_screen_transition() -> void:
	print("Screen transition")
	var main := (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	main.set(&"profile_path", SCRATCH_PROFILE)
	_remove_scratch_profile()
	root.add_child(main)
	await process_frame
	var transition := main.get_node("ScreenTransition") as ScreenTransition
	_check(transition.is_playing(), "the first screen opens with a transition")

	# Enter on the focused Play button must not reach a screen that is still being revealed.
	var plays := [0]
	(_current_scene(main) as MainMenu).play_requested.connect(func() -> void: plays[0] += 1)
	_press_enter()
	await process_frame
	_check(plays[0] == 0 and root.gui_disable_input, "input is ignored while the transition plays")
	await _finish_transition(transition)
	_check(not transition.is_playing() and not root.gui_disable_input, "the transition ends and input works again")
	_press_enter()
	await process_frame
	_check(plays[0] == 1, "the Play button works once the transition is over")

	# The new scene is in place at once and the transition plays over the switch.
	_check(_current_scene(main) is Hub and transition.is_playing(), "a scene change plays the transition immediately")
	transition.call(&"_process", 5.0)
	_check(transition.is_playing(), "one very long frame cannot skip the transition")
	await _finish_transition(transition)

	(_current_scene(main) as Hub).mode_selection_requested.emit()
	_check(transition.is_playing() and root.gui_disable_input, "every scene change plays it, not only the first")
	main.queue_free()
	await process_frame
	_check(not root.gui_disable_input, "input is restored when Main is freed during a transition")
	_remove_scratch_profile()


func _test_party_host_picking_last() -> void:
	print("Party cat selection")
	var main := (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	main.set(&"profile_path", SCRATCH_PROFILE)
	root.add_child(main)
	await process_frame
	var net := main.get("_net") as NetSession
	main.set("_pending_mode", GameModeMenu.MODE_PVP)
	_check(net.host(GameModeMenu.MODE_PVP, 2, "Host", 24623) == OK, "a party host can enter cat selection")
	net.players[2] = {"name": "Guest", "race": ""}
	_check(net.begin_picking(), "the party starts cat selection")
	net.players[2]["race"] = "siamese"
	(_current_scene(main) as RaceSelectMenu).race_selected.emit(RaceCatalog.find(&"tabby"))
	_check(_current_scene(main) is MapSelectMenu, "the host can proceed when their pick completes the roster")
	net.leave()
	main.queue_free()
	await process_frame


## A card int from a rank (0 = Ace ... 12 = King) and a suit (0 = spades).
func _card(rank: int, suit: int = 0) -> int:
	return suit * CardDeck.RANKS_PER_SUIT + rank


func _test_blind_auction() -> void:
	print("Blind Auction")
	var round := BlindAuctionRound.new()
	round.add_seat(1)
	round.add_seat(2)
	# Prizes (hearts) worth 5, 3, 2; bids are the spades Ace-King worth rank + 1.
	round.start([17, 15, 14])
	_check(round.select(1, 3) and round.select(1, 4) and round.reveal.is_empty(), "a selection can change and does not resolve")
	_check(round.snapshot_for(2)["hands"][1].all(func(card: int) -> bool: return card == CardDeck.HIDDEN), "the opponent's hand is face down")
	_check(round.confirm(1), "a confirmed bid is accepted")
	_check(not round.select(1, 5), "a confirmed bid cannot change")
	_check(not round.snapshot_for(2).has("bids") and round.snapshot_for(2)["my_bid"] == -1, "the opponent's bid stays hidden")
	round.submit(2, 4)
	_check(round.reveal["winner"] == 0 and round.pool.size() == 2 and round.tie_streak == 1, "a tie adds a prize to the pool")
	round.advance()
	_check(not round.submit(1, 4), "a used bidding card is gone")
	round.submit(1, 9)
	round.submit(2, 2)
	_check(round.score_of(1) == 8 and round.pool.size() == 1, "the winner takes the whole pool")
	round.advance()
	round.submit(1, 0)
	round.submit(2, 7)
	round.advance()
	_check(round.phase == BlindAuctionRound.Phase.OVER and round.winners() == [1], "the game ends when the prizes run out")


func _test_card_rules() -> void:
	print("Card rules")
	var deck := CardDeck.new()
	var seen := {}
	for _i in CardDeck.CARDS_PER_DECK:
		seen[deck.draw()] = true
	_check(seen.size() == CardDeck.CARDS_PER_DECK and deck.remaining() == 0, "a deck holds 52 different cards")
	_check(deck.draw() >= 0 and deck.remaining() == CardDeck.CARDS_PER_DECK - 1, "an empty shoe is refilled when drawing")
	_check(CardDeck.new(2).remaining() == 2 * CardDeck.CARDS_PER_DECK, "a shoe can hold several decks")
	var stacked := CardDeck.stacked([5, 6, 7])
	_check(stacked.draw() == 5 and stacked.draw() == 6 and stacked.draw() == 7, "a stacked deck deals in the given order")
	_check(CardDeck.rank_of(_card(12, 3)) == 12 and CardDeck.suit_of(_card(12, 3)) == 3, "card ids split into rank and suit")

	var ace := _card(0)
	var king := _card(12)
	_check(BlackjackRules.total([ace, king]) == 21 and BlackjackRules.is_blackjack([ace, king]), "ace and king are a blackjack")
	_check(not BlackjackRules.is_blackjack([_card(6), _card(6), _card(6)]), "three cards making 21 are not a blackjack")
	_check(BlackjackRules.total([ace, ace, _card(8)]) == 21, "one ace counts 11 and the other 1")
	_check(BlackjackRules.total([ace, _card(5)]) == 17 and BlackjackRules.is_soft([ace, _card(5)]), "an ace and a 6 are a soft 17")
	_check(BlackjackRules.total([ace, _card(5), _card(9)]) == 17 and not BlackjackRules.is_soft([ace, _card(5), _card(9)]), "the ace drops to 1 instead of busting")
	_check(BlackjackRules.is_bust([_card(9), king, _card(4)]), "10 + K + 5 is a bust")
	_check(BlackjackRules.total([_card(10), _card(11), _card(9)]) == 30, "jack, queen and 10 all count 10")
	_check(BlackjackRules.dealer_must_hit([_card(9), _card(5)]), "the dealer draws on 16")
	_check(not BlackjackRules.dealer_must_hit([_card(9), _card(6)]) and not BlackjackRules.dealer_must_hit([ace, _card(5)]), "the dealer stands on 17, soft ones too")

	var o := BlackjackRules.Outcome
	var twenty := [_card(9), king]
	var nineteen := [_card(9), _card(8)]
	_check(BlackjackRules.outcome([_card(9), king, _card(4)], [_card(9), _card(6)]) == o.LOSE, "a bust loses even against a bust")
	_check(BlackjackRules.outcome(twenty, nineteen) == o.WIN and BlackjackRules.outcome(nineteen, twenty) == o.LOSE, "the higher total wins")
	_check(BlackjackRules.outcome(twenty, twenty) == o.PUSH, "equal totals push")
	_check(BlackjackRules.outcome(nineteen, [_card(9), king, _card(4)]) == o.WIN, "a player wins when the dealer busts")
	_check(BlackjackRules.outcome([ace, king], twenty) == o.BLACKJACK and BlackjackRules.outcome([ace, king], [ace, king]) == o.PUSH, "a blackjack beats 20 and pushes another blackjack")
	_check(BlackjackRules.outcome(twenty, [ace, king]) == o.LOSE, "a dealer blackjack beats 20")
	_check(BlackjackRules.outcome([_card(6), _card(6), _card(6)], [ace, king]) == o.LOSE, "a dealer blackjack beats a 21 made of three cards")
	_check(BlackjackRules.can_split([_card(9), king]) and not BlackjackRules.can_split([_card(9), _card(8)]) and not BlackjackRules.can_split([ace, ace, ace]), "a pair of equal values may split, ten and king included")
	_check(BlackjackRules.outcome([ace, king], twenty, false) == o.WIN, "a 21 on a split hand beats 20 but is no blackjack")


func _test_poker_rules() -> void:
	print("Poker hand ranking")
	var royal := PokerRules.best_hand([
		_card(0), _card(12), _card(11), _card(10), _card(9), _card(1, 1), _card(2, 2),
	])
	_check(royal[0] == PokerRules.Rank.STRAIGHT_FLUSH and royal[1] == 14, "a royal flush ranks as an ace-high straight flush")
	var wheel := PokerRules.best_hand([
		_card(0), _card(1, 1), _card(2, 2), _card(3, 3), _card(4), _card(8, 1), _card(9, 2),
	])
	_check(wheel[0] == PokerRules.Rank.STRAIGHT and wheel[1] == 5, "an ace can complete a five-high straight")
	var full_house := PokerRules.best_hand([
		_card(12), _card(12, 1), _card(12, 2), _card(11), _card(11, 1), _card(4, 2), _card(5, 3),
	])
	_check(full_house[0] == PokerRules.Rank.FULL_HOUSE and full_house[1] == 13 and full_house[2] == 12, "three kings and two queens form a full house")
	var four_kind := PokerRules.best_hand([
		_card(12), _card(12, 1), _card(12, 2), _card(12, 3), _card(0, 1), _card(4, 2), _card(5, 3),
	])
	_check(four_kind[0] == PokerRules.Rank.FOUR_OF_A_KIND and four_kind[1] == 13 and four_kind[2] == 14, "four of a kind uses its kicker")
	var flush := PokerRules.best_hand([
		_card(1, 2), _card(3, 2), _card(5, 2), _card(7, 2), _card(12, 2), _card(0), _card(2, 1),
	])
	_check(flush[0] == PokerRules.Rank.FLUSH and flush[1] == 13, "a flush is ranked by its highest cards")
	var two_pair := PokerRules.best_hand([
		_card(12), _card(12, 1), _card(11), _card(11, 1), _card(0), _card(4, 2), _card(5, 3),
	])
	_check(two_pair[0] == PokerRules.Rank.TWO_PAIR and two_pair[1] == 13 and two_pair[2] == 12 and two_pair[3] == 14, "two pair compares both pairs before its kicker")
	_check(PokerRules.hand_name(royal) == "Straight flush", "the winning hand has a readable name")


func _test_poker_round() -> void:
	print("Poker round")
	var round := PokerRound.new()
	round.deck = CardDeck.stacked([
		_card(12), _card(3, 3), _card(0), _card(4, 3),
		_card(8, 2), _card(11), _card(10), _card(9), _card(7, 2), _card(1, 2),
		_card(6, 2), _card(2, 2),
	])
	round.add_seat(1)
	round.add_seat(2)
	_check(round.open_hand() and round.phase == PokerRound.Phase.PREFLOP, "two players open a poker hand")
	_check(round.pot == 15 and round.to_act == 1, "the button posts the small blind and the next player acts")
	_check(round.snapshot(1)["seats"][2]["hands"][0]["cards"] == [CardDeck.HIDDEN, CardDeck.HIDDEN], "opponents' hole cards stay private")
	_check(not round.act(2, "check") and not round.act(99, "fold"), "out-of-turn and unseated actions are rejected")
	_check(round.act(1, "call") and round.call_amount(2) == 0, "the small blind can complete the big blind")
	_check(round.act(2, "check") and round.phase == PokerRound.Phase.FLOP and round.community.size() == 3, "the flop is dealt after both players act")
	_check(round.act(2, "check") and round.act(1, "check") and round.phase == PokerRound.Phase.TURN, "checking advances to the turn")
	_check(round.act(2, "check") and round.act(1, "check") and round.phase == PokerRound.Phase.RIVER, "checking advances to the river")
	_check(round.act(2, "check") and round.act(1, "check") and round.phase == PokerRound.Phase.RESULTS, "the river showdown settles the hand")
	_check(round.seats[1].outcome == "WIN" and round.seats[1].chips == 510 and round.seats[2].chips == 490, "a royal flush wins the pot")
	_check(round.snapshot(2)["seats"][1]["hands"][0]["cards"] == round.seats[1].cards, "live hands are revealed at showdown")

	var split := PokerRound.new()
	split.deck = CardDeck.stacked([
		_card(2), _card(3, 2), _card(4), _card(5, 2), _card(8, 3),
		_card(0, 1), _card(12, 1), _card(11, 1), _card(7, 3), _card(10, 1),
		_card(6, 3), _card(9, 1),
	])
	split.add_seat(1)
	split.add_seat(2)
	split.open_hand()
	split.act(1, "call")
	split.act(2, "check")
	for _street in 3:
		split.act(split.to_act, "check")
		split.act(split.to_act, "check")
	_check(split.phase == PokerRound.Phase.RESULTS and split.seats[1].outcome == "SPLIT" and split.seats[2].outcome == "SPLIT", "a tied board splits the pot")
	_check(split.seats[1].chips == 500 and split.seats[2].chips == 500 and split.seats[1].pushes == 1, "split winners recover their matched blinds")

	var folded := PokerRound.new()
	folded.deck = CardDeck.stacked([_card(2), _card(3), _card(4), _card(5), _card(6), _card(7), _card(8), _card(9), _card(10)])
	folded.add_seat(1)
	folded.add_seat(2)
	folded.open_hand()
	_check(folded.act(1, "fold") and folded.phase == PokerRound.Phase.RESULTS, "folding awards the pot immediately")
	_check(folded.seats[2].chips == PokerRound.STARTING_CHIPS + 5, "the remaining player wins both blinds")


func _stacked_round(order: Array[int], seat_ids: Array[int]) -> BlackjackRound:
	var round := BlackjackRound.new()
	round.deck = CardDeck.stacked(order)
	round.reshuffle_below = 0
	for id in seat_ids:
		round.add_seat(id)
	return round


## A round whose shoe deals `order` (draw order: every seat in id order, then the dealer, twice),
## already in the betting phase.
func _betting_round(order: Array[int], seat_ids: Array[int]) -> BlackjackRound:
	var round := _stacked_round(order, seat_ids)
	round.open_betting()
	return round


func _test_blackjack_round() -> void:
	print("Blackjack round")
	_check(not BlackjackRound.new().open_betting(), "nobody at the table means no round")
	# Seat 1 holds 17, seat 2 a blackjack, the dealer 6 + 10 and draws a 5 for 21.
	var round := _betting_round([_card(9), _card(0), _card(5), _card(6), _card(12), _card(9), _card(4)], [2, 1])
	_check(round.phase == BlackjackRound.Phase.BETTING and round.snapshot()["seats"][1]["bet"] == BlackjackRound.MIN_BET, "a round opens with betting")
	_check(round.confirm_bet(1) and round.phase == BlackjackRound.Phase.BETTING and not round.confirm_bet(1), "the cards wait for every bet")
	_check(round.confirm_bet(2) and round.phase == BlackjackRound.Phase.PLAYING, "the last bet deals the cards")
	_check(round.seats[1].hands[0].cards == [_card(9), _card(6)] and round.seats[2].hands[0].cards == [_card(0), _card(12)], "every seat gets two cards in seat order")
	_check(round.seats[2].hands[0].state == BlackjackRound.HandState.BLACKJACK and round.can_act(1) and not round.can_act(2), "a blackjack needs no action")
	var snapshot := round.snapshot()
	_check(snapshot["dealer"] == [_card(5), CardDeck.HIDDEN] and snapshot["dealer_total"] == 6, "the dealer's second card stays hidden")
	_check(snapshot["order"] == [1, 2] and not round.hit(2) and not round.hit(99), "seats are ordered, and unseated or finished players cannot act")
	_check(round.stand(1) and not round.stand(1) and round.phase == BlackjackRound.Phase.DEALER, "when everyone is done the dealer plays")
	_check(round.snapshot()["dealer"] == [_card(5), _card(9)], "the hole card is revealed on the dealer's turn")
	_check(round.dealer_step() and round.dealer == [_card(5), _card(9), _card(4)], "the dealer draws on 16")
	_check(not round.dealer_step() and round.phase == BlackjackRound.Phase.RESULTS, "the dealer stands on 21 and the round is settled")
	_check(round.seats[1].hands[0].outcome == BlackjackRules.Outcome.LOSE and round.seats[2].hands[0].outcome == BlackjackRules.Outcome.BLACKJACK, "each seat is compared with the dealer")
	_check(round.seats[1].losses == 1 and round.seats[2].wins == 1, "the tally counts the results")
	_check(round.seats[1].chips == 190 and round.seats[2].chips == 215, "a blackjack pays 3:2 and a loss costs the bet")

	# Bets: raised in steps, limited by the table and the purse, paid at 1:1.
	round = _betting_round([_card(9), _card(9), _card(8), _card(7)], [1])
	_check(round.adjust_bet(1, 1) and round.seats[1].bet == 20 and round.adjust_bet(1, -5) and round.seats[1].bet == BlackjackRound.MIN_BET and not round.adjust_bet(1, -1), "the bet moves in steps and has a minimum")
	round.adjust_bet(1, 50)
	_check(round.seats[1].bet == BlackjackRound.MAX_BET, "the bet has a maximum")
	round.adjust_bet(1, -8)
	round.confirm_bet(1)
	_check(not round.adjust_bet(1, 1) and round.seats[1].chips == 180, "the bet is taken when the cards are dealt and then locked")
	round.stand(1)
	round.dealer_step()
	_check(round.seats[1].chips == 220 and round.snapshot()["seats"][1]["delta"] == 20, "a win pays the bet back plus the same again")
	round.seats[1].chips = 5
	round.open_betting()
	_check(round.seats[1].chips == BlackjackRound.STARTING_CHIPS, "a broke player gets a new purse")
	round.seats[1].chips = 30
	round.open_betting()
	round.adjust_bet(1, 10)
	_check(round.seats[1].bet == 30, "a bet cannot be more than the chips")

	# Doubling down: one card, then stand, with twice the bet.
	round = _betting_round([_card(4), _card(9), _card(5), _card(6), _card(9)], [1])
	round.confirm_bet(1)
	_check(round.can_double(1) and not round.can_split(1), "a first hand can double, a mixed pair cannot split")
	_check(round.double_down(1) and round.seats[1].hands[0].bet == 20 and round.seats[1].hands[0].cards.size() == 3, "doubling doubles the bet and draws one card")
	_check(round.phase == BlackjackRound.Phase.DEALER and round.seats[1].chips == 180, "a doubled hand stands and the extra bet is taken")
	round.dealer_step()
	_check(round.seats[1].hands[0].outcome == BlackjackRules.Outcome.WIN and round.seats[1].chips == 220, "a doubled win pays twice the bet")

	# Splitting a pair: two hands, played one after the other.
	round = _betting_round([_card(7), _card(9), _card(7), _card(6), _card(9), _card(2), _card(9)], [1])
	round.confirm_bet(1)
	_check(round.can_split(1) and round.split(1) and round.seats[1].hands.size() == 2 and round.seats[1].chips == 180, "a pair splits into two hands with their own bet")
	_check(round.seats[1].hands[0].cards == [_card(7), _card(9)] and round.seats[1].hands[1].cards == [_card(7), _card(2)], "each split hand gets a second card")
	_check(not round.can_split(1) and round.active_hand(1) == round.seats[1].hands[0], "the first hand is played first")
	round.stand(1)
	_check(round.active_hand(1) == round.seats[1].hands[1] and round.hit(1) and round.phase == BlackjackRound.Phase.DEALER, "then the second, and 21 stands by itself")
	round.dealer_step()
	_check(round.seats[1].wins == 2 and round.seats[1].chips == 220, "each split hand is paid on its own")
	round = _betting_round([_card(0), _card(9), _card(0), _card(6), _card(12), _card(12)], [1])
	round.confirm_bet(1)
	round.split(1)
	_check(round.phase == BlackjackRound.Phase.DEALER and round.seats[1].hands[0].state == BlackjackRound.HandState.STOOD, "split aces get one card each and stand")
	round.dealer_step()
	_check(round.seats[1].hands[0].outcome == BlackjackRules.Outcome.WIN and round.seats[1].hands[1].outcome == BlackjackRules.Outcome.WIN, "a 21 on a split hand is not a blackjack")

	# Insurance: offered when the dealer shows an ace and paid 2:1 against a blackjack.
	round = _betting_round([_card(9), _card(0), _card(8), _card(12)], [1])
	round.confirm_bet(1)
	_check(round.phase == BlackjackRound.Phase.INSURANCE and round.snapshot()["dealer"][1] == CardDeck.HIDDEN, "an ace asks for insurance with the hole card hidden")
	_check(not round.hit(1) and round.insure(1, true), "insurance can be taken before play")
	_check(round.phase == BlackjackRound.Phase.DEALER and not round.can_act(1), "a dealer blackjack ends the round")
	round.dealer_step()
	_check(round.seats[1].chips == 200 and round.snapshot()["seats"][1]["delta"] == 0, "insurance pays 2:1 and covers the lost bet")
	round = _betting_round([_card(9), _card(0), _card(8), _card(5)], [1])
	round.confirm_bet(1)
	_check(round.insure(1, false) and round.phase == BlackjackRound.Phase.PLAYING and round.seats[1].chips == 190, "declining goes on to play")
	round = _betting_round([_card(9), _card(0), _card(8), _card(5)], [1])
	round.confirm_bet(1)
	round.timeout()
	_check(round.phase == BlackjackRound.Phase.PLAYING and round.seats[1].insurance == 0, "an unanswered insurance offer is declined")

	# A dealer blackjack without an ace showing ends the round before anybody acts.
	round = _betting_round([_card(9), _card(12), _card(8), _card(0)], [1])
	round.confirm_bet(1)
	_check(round.phase == BlackjackRound.Phase.DEALER and not round.can_act(1), "a dealer blackjack skips the players' turns")
	_check(not round.dealer_step() and round.seats[1].hands[0].outcome == BlackjackRules.Outcome.LOSE, "19 loses to a dealer blackjack")

	# A bust leaves nobody to beat, so the dealer does not draw.
	round = _betting_round([_card(9), _card(9), _card(5), _card(5), _card(9)], [1])
	round.confirm_bet(1)
	_check(round.hit(1) and round.seats[1].hands[0].state == BlackjackRound.HandState.BUST and round.phase == BlackjackRound.Phase.DEALER, "hitting past 21 is a bust")
	_check(not round.dealer_step() and round.dealer.size() == 2 and round.seats[1].hands[0].outcome == BlackjackRules.Outcome.LOSE, "the dealer does not draw against a bust")

	# Reaching 21 stands automatically; a second round keeps the tally and starts clean.
	round = _betting_round([_card(4), _card(9), _card(5), _card(8), _card(9), _card(0), _card(3), _card(12), _card(2)], [1])
	round.confirm_bet(1)
	_check(round.hit(1) and round.seats[1].hands[0].state == BlackjackRound.HandState.STOOD, "reaching 21 stands automatically")
	round.dealer_step()
	_check(round.seats[1].hands[0].outcome == BlackjackRules.Outcome.WIN and round.seats[1].wins == 1, "21 beats the dealer's 19")
	round.open_betting()
	_check(round.round_number == 2 and round.seats[1].hands.is_empty() and round.seats[1].wins == 1, "a new round clears the table and keeps the tally")

	# Players who leave or dawdle must not hold the table up.
	round = _betting_round([_card(9), _card(9), _card(9), _card(5), _card(5), _card(5), _card(6), _card(6)], [1, 2])
	round.confirm_bet(1)
	round.remove_seat(2)
	_check(round.phase == BlackjackRound.Phase.PLAYING and round.seat_ids() == [1], "a player leaving while the others have bet deals the cards")
	round.stand(1)
	_check(round.phase == BlackjackRound.Phase.DEALER, "the round goes on with the players left")
	round = _betting_round([_card(9), _card(9), _card(5), _card(5), _card(5), _card(5)], [1, 2])
	round.timeout()
	_check(round.phase == BlackjackRound.Phase.PLAYING, "the betting timer deals the cards")
	round.timeout()
	_check(round.phase == BlackjackRound.Phase.DEALER and round.seats[1].hands[0].state == BlackjackRound.HandState.STOOD, "the turn timer makes everyone stand")
	round = _betting_round([_card(9), _card(5), _card(6), _card(7)], [1])
	round.confirm_bet(1)
	_check(not round.snapshot()["dealer"].has(round.dealer[1]), "no snapshot leaks the hole card while players act")


## Waits until `condition` holds, in real time.
func _wait_until(condition: Callable, seconds: float) -> bool:
	var deadline := Time.get_ticks_msec() + int(seconds * 1000.0)
	while not condition.call():
		if Time.get_ticks_msec() > deadline:
			return false
		await process_frame
	return true


func _test_blackjack_mode() -> void:
	print("Blackjack table")
	var mode := (load("res://scenes/cardgames/blackjack_mode.tscn") as PackedScene).instantiate() as BlackjackMode
	root.add_child(mode)
	await process_frame
	var round := mode.get("_round") as BlackjackRound
	# Player 10 + 7, dealer 6 + 10 who draws a 5; then a player blackjack against a dealer 9.
	round.deck = CardDeck.stacked([_card(9), _card(5), _card(6), _card(9), _card(4), _card(0), _card(4), _card(12), _card(3)])
	round.reshuffle_below = 0
	var table := mode.get_node("Hands") as BlackjackTable
	var phase := func() -> int: return int(mode.get("_snapshot").get("phase", -1))
	var button := func(button_name: String) -> Button: return mode.get_node("%" + button_name) as Button
	_check(not button.call("HitButton").visible and not button.call("BetButton").visible, "no action buttons before betting opens")
	_check(await _wait_until(func() -> bool: return phase.call() == BlackjackRound.Phase.BETTING, 4.0), "the table opens betting")
	_check(button.call("BetButton").visible and button.call("BetUpButton").visible and not button.call("HitButton").visible, "only the betting buttons show while betting")
	button.call("BetUpButton").pressed.emit()
	_check(button.call("BetButton").text == "Bet 20" and table.seat_view(1).badge.text == "BET 20", "the bet buttons change the bet")
	button.call("BetButton").pressed.emit()
	_check(phase.call() == BlackjackRound.Phase.PLAYING, "confirming the only bet deals the round")
	await _wait_until(func() -> bool: return table.seat_view(1).cards.size() == 2 and (table.get("_dealer_cards") as Array).size() == 2, 2.0)
	_check(table.seat_view(1).cards.size() == 2 and (table.get("_dealer_cards") as Array).size() == 2, "the table shows two cards each")
	var dealer_hole := (table.get("_dealer_cards") as Array)[1] as Sprite2D
	_check(dealer_hole.texture == CardArt.texture_for(CardDeck.HIDDEN), "the dealer's second card is face down")
	_check(table.seat_view(1).badge.text == "17" and table.seat_view(1).chips_label.text == "$180", "the seat shows the hand total and the chips")
	_check(button.call("HitButton").visible and button.call("StandButton").visible and button.call("DoubleButton").visible, "Hit, Stand and Double appear while it is the player's move")
	_check(not button.call("SplitButton").visible, "Split only shows for a pair")
	_check(mode.get_node("%SignLabel").text.begins_with("Your move"), "the sign tells the player it is their move")
	button.call("StandButton").pressed.emit()
	_check(not button.call("HitButton").visible, "the buttons hide once the player stands")
	_check(await _wait_until(func() -> bool: return phase.call() == BlackjackRound.Phase.RESULTS, 6.0), "the dealer plays and the round ends")
	await process_frame
	_check(mode.get_node("%SignLabel").text == "Dealer wins  -20" and mode.get_node("%TallyLabel").text == "CHIPS 180\nWIN 0\nLOSE 1\nPUSH 0", "the result and tally are shown")
	_check((mode.get_node("Dealer") as DealerCat).frame == DealerCat.Mood.SMUG, "the dealer cat is smug after winning")
	_check(button.call("NextButton").visible, "the host can open the next round early")
	button.call("NextButton").pressed.emit()
	_check(round.round_number == 2 and phase.call() == BlackjackRound.Phase.BETTING, "going on opens betting again")
	button.call("BetButton").pressed.emit()
	_check(await _wait_until(func() -> bool: return phase.call() == BlackjackRound.Phase.RESULTS, 4.0), "a player blackjack ends the round without any action")
	await process_frame
	_check(mode.get_node("%SignLabel").text == "Blackjack!  +30" and (mode.get_node("Dealer") as DealerCat).frame == DealerCat.Mood.SHOCKED, "a blackjack is celebrated and shocks the dealer")
	var left := [false]
	mode.exit_requested.connect(func() -> void: left[0] = true)
	button.call("LeaveButton").pressed.emit()
	_check(left[0], "Leave asks Main to go back")
	mode.queue_free()
	await process_frame


func _test_card_game_flow() -> void:
	print("Card game menus")
	var main := (load("res://scenes/main/main.tscn") as PackedScene).instantiate()
	main.set(&"profile_path", SCRATCH_PROFILE)
	_remove_scratch_profile()
	root.add_child(main)
	await process_frame
	var main_menu := _current_scene(main) as MainMenu
	_check(main_menu != null and _find_button(main_menu, "Card Games") != null, "the start menu has a card game shortcut")
	_find_button(main_menu, "Card Games").pressed.emit()
	await process_frame
	var shortcut_menu := _current_scene(main) as CardGameMenu
	_check(shortcut_menu != null, "the start menu opens the card game selector")
	shortcut_menu.game_selected.emit(CardGameMenu.GAME_BLACKJACK)
	await process_frame
	var shortcut_party := _current_scene(main) as PartyMenu
	_check(shortcut_party != null and shortcut_party.mode == CardGameMenu.GAME_BLACKJACK, "the shortcut opens the matching lobby browser")
	shortcut_party.back_requested.emit()
	await process_frame
	(_current_scene(main) as CardGameMenu).back_requested.emit()
	await process_frame
	_check(_current_scene(main) is MainMenu, "backing out of the shortcut returns to the start menu")
	main.show_mode_menu()
	await process_frame
	(_current_scene(main) as GameModeMenu).mode_selected.emit(GameModeMenu.MODE_CARDS)
	await process_frame
	var menu := _current_scene(main) as CardGameMenu
	_check(menu != null, "the Cards mode opens the card game menu")
	_check(_find_label(menu, "Blackjack") and _find_label(menu, "Poker") and _find_label(menu, "Mau Mau") and _find_label(menu, "Uno") and _find_label(menu, "Go Fish") and _find_label(menu, "Blind\nAuction") and _find_label(menu, "Skip-Bo"), "the menu lists the card games")
	_check(menu.find_children("*", "Button", true, false).size() == 8, "every card game and Back can be pressed")
	menu.game_selected.emit(CardGameMenu.GAME_BLACKJACK)
	await process_frame
	var party := _current_scene(main) as PartyMenu
	_check(party != null and party.mode == CardGameMenu.GAME_BLACKJACK and party.mode_title == "Blackjack", "Blackjack uses the party menu")
	_check(_find_button(party, "Play solo").visible, "Blackjack can be played alone")
	party.back_requested.emit()
	await process_frame
	_check(_current_scene(main) is CardGameMenu, "the party menu goes back to the card games")
	(_current_scene(main) as CardGameMenu).game_selected.emit(CardGameMenu.GAME_POKER)
	await process_frame
	var poker_party := _current_scene(main) as PartyMenu
	_check(poker_party != null and poker_party.mode == CardGameMenu.GAME_POKER and not _find_button(poker_party, "Play solo").visible, "Poker requires a party")
	poker_party.solo_requested.emit()
	_check(_current_scene(main) == poker_party, "a solo poker request stays in the party menu")
	var poker := (load("res://scenes/cardgames/poker_mode.tscn") as PackedScene).instantiate() as PokerMode
	root.add_child(poker)
	await process_frame
	_check(poker.get_node("Hands") is BlackjackTable and poker.get_node("Dealer") is DealerCat, "Poker reuses the Blackjack table and dealer")
	_check(poker.get_node("%SignLabel").text == "Waiting for players...", "a party-only Poker table waits for its opponents")
	poker.queue_free()
	await process_frame
	main.show_card_table()
	await process_frame
	_check(_current_scene(main) is PokerMode, "Main opens the Poker table for the selected game")
	(_current_scene(main) as PokerMode).exit_requested.emit()
	await process_frame
	_check(_current_scene(main) is CardGameMenu, "leaving Poker returns to the card game menu")
	(_current_scene(main) as CardGameMenu).game_selected.emit(CardGameMenu.GAME_POKER)
	await process_frame
	poker_party = _current_scene(main) as PartyMenu
	poker_party.back_requested.emit()
	await process_frame
	(_current_scene(main) as CardGameMenu).game_selected.emit(CardGameMenu.GAME_BLACKJACK)
	await process_frame
	(_current_scene(main) as PartyMenu).solo_requested.emit()
	await process_frame
	var table := _current_scene(main) as BlackjackMode
	_check(table != null and table.net == null, "playing solo sits straight down without picking a cat")
	table.exit_requested.emit()
	await process_frame
	_check(_current_scene(main) is CardGameMenu, "leaving the table returns to the card games")
	for game_id in CardGames.HAND_GAMES:
		(_current_scene(main) as CardGameMenu).game_selected.emit(game_id)
		await process_frame
		(_current_scene(main) as PartyMenu).solo_requested.emit()
		await process_frame
		var hand_game := _current_scene(main) as HandGameMode
		_check(hand_game != null and hand_game.game_id == game_id and hand_game.net == null, "%s opens its own table when played alone" % CardGames.title(game_id))
		hand_game.exit_requested.emit()
		await process_frame
	(_current_scene(main) as CardGameMenu).back_requested.emit()
	await process_frame
	_check(_current_scene(main) is GameModeMenu, "the card games go back to the mode selection")
	main.queue_free()
	await process_frame
	_remove_scratch_profile()


## Cards for a hand game stock that deals `hands` one card at a time round the table, then `rest`.
func _dealt_stock(hands: Array, rest: Array[int]) -> Array[int]:
	var stock: Array[int] = []
	for index in hands[0].size():
		for hand: Array in hands:
			stock.append(hand[index])
	stock.append_array(rest)
	return stock


## Every card of a hand game: hands, stock, discard pile and books.
func _cards_in_play(round: HandGameRound) -> int:
	var total := round.stock.size() + round.discard.size()
	for id: int in round.hands:
		total += (round.hands[id] as Array).size()
	if round is GoFishRound:
		var fish := round as GoFishRound
		for id: int in fish.books:
			total += (fish.books[id] as Array).size() * GoFishRound.BOOK_SIZE
		total += int(fish.get("_retired_books")) * GoFishRound.BOOK_SIZE
	return total


func _test_hand_games() -> void:
	print("Mau Mau")
	var round := MauMauRound.new()
	_check(not round.start_round(), "a hand game needs two players")
	round.add_seat(2)
	round.add_seat(1)
	_check(round.order == [1, 2], "seats are in id order")
	# Player 1: 5 of spades, 7 of clubs, jack of clubs, 2 of diamonds, king of spades. Player 2 holds hearts.
	var p1: Array[int] = [_card(4, 0), _card(6, 3), _card(10, 3), _card(1, 2), _card(12, 0)]
	var p2: Array[int] = [_card(6, 1), _card(7, 1), _card(1, 1), _card(2, 1), _card(3, 1)]
	var rest: Array[int] = [_card(4, 1), _card(0, 2), _card(1, 3), _card(2, 3), _card(3, 3), _card(4, 3), _card(5, 3)]
	_check(round.start_round(_dealt_stock([p1, p2], rest)) and round.current == 1, "a round deals and player 1 starts")
	_check(round.discard == [_card(4, 1)] and round.hands[1].size() == 5 and round.stock.size() == 6, "the starter is turned up after dealing")
	_check(round.can_play(_card(4, 0)) and not round.can_play(_card(6, 3)) and round.can_play(_card(10, 3)), "a card needs the suit or rank, and a jack goes on anything")
	_check(not round.apply(2, {"t": "draw"}) and not round.apply(1, {"t": "play", "card": _card(6, 3)}) and not round.apply(1, {"t": "play", "card": _card(10, 3)}), "wrong turns, unplayable cards and a jack without a suit are refused")
	var snapshot := round.snapshot_for(1)
	_check(snapshot["hand"].size() == 5 and snapshot["counts"][2] == 5 and not snapshot.has("hands") and snapshot["playable"].size() == 2, "a player sees their hand and only counts of the others")
	_check(round.snapshot_for(2)["hand"] == p2 and round.snapshot_for(2)["playable"].is_empty(), "the other player sees their own hand")
	_check(round.apply(1, {"t": "play", "card": _card(10, 3), "suit": 1}) and round.wish_suit == 1 and round.current == 2, "a jack wishes for a suit")
	_check(round.can_play(_card(7, 1)) and not round.can_play(_card(4, 0)), "only the wished suit may follow")
	_check(round.apply(2, {"t": "play", "card": _card(6, 1)}) and round.pending_draw == 2 and round.wish_suit == -1 and round.current == 1, "a 7 makes the next player draw two")
	var plays := round.legal_actions(1).filter(func(action: Dictionary) -> bool: return action["t"] == "play")
	_check(plays.size() == 1 and plays[0]["card"] == _card(6, 3) and not round.can_play(_card(4, 0)), "under a 7 only another 7 may be played")
	_check(round.apply(1, {"t": "play", "card": _card(6, 3)}) and round.pending_draw == 4 and round.current == 2, "sevens stack")
	_check(round.apply(2, {"t": "draw"}) and round.hands[2].size() == 4 + 4 and round.pending_draw == 0 and round.current == 1, "drawing takes the whole penalty and ends the turn")
	_check(round.apply(1, {"t": "draw"}) and round.drawn_card == _card(4, 3) and round.current == 1 and round.snapshot_for(1)["can_pass"], "a drawn card that fits can be played")
	_check(not round.apply(1, {"t": "play", "card": _card(4, 0)}) and not round.apply(1, {"t": "draw"}), "only the drawn card may be played then")
	_check(round.apply(1, {"t": "pass"}) and round.current == 2 and round.drawn_card == -1, "passing keeps the card and hands over the turn")
	# An 8 skips the next player; with two players that is the same player again. Emptying the hand wins.
	round.hands[2] = [_card(7, 2), _card(1, 2)] as Array[int]
	round.discard = [_card(4, 2)] as Array[int]
	round.wish_suit = -1
	_check(round.apply(2, {"t": "play", "card": _card(7, 2)}) and round.current == 2, "an 8 skips the next player")
	_check(round.apply(2, {"t": "play", "card": _card(1, 2)}) and round.phase == HandGameRound.Phase.RESULTS and round.winners == [2] and round.wins[2] == 1, "the first empty hand wins the round")
	_check(not round.apply(1, {"t": "draw"}) and round.start_round() and round.round_number == 2 and round.current == 2, "the next round starts with the next player")
	round.add_seat(3)
	round.start_round()
	var seated_cards := _cards_in_play(round)
	round.remove_seat(round.current)
	_check(round.order.size() == 2 and _cards_in_play(round) == seated_cards and round.current in round.order, "a leaving player's cards go back and the turn moves on")
	round.remove_seat(round.order[0])
	_check(round.phase == HandGameRound.Phase.RESULTS and round.winners.size() == 1, "the last player left wins")

	print("Uno")
	var uno := UnoRound.new()
	uno.add_seat(1)
	uno.add_seat(2)
	uno.start_round()
	_check(_cards_in_play(uno) == 108 and uno.hands[1].size() == UnoRound.HAND_SIZE and UnoRound.value_of(uno.discard[0]) < UnoRound.SKIP, "Uno has 108 cards and starts on a number")
	uno = UnoRound.new()
	uno.add_seat(1)
	uno.add_seat(2)
	var red_five := 5
	var u1: Array[int] = [9, 3 * 13 + 5, 13 + UnoRound.SKIP, UnoRound.WILD, 26, 3 * 13 + 2, 2 * 13 + 7]
	var u2: Array[int] = [UnoRound.REVERSE, 3 * 13 + UnoRound.DRAW_TWO, 0, 3 * 13 + 1, 13 + 3, 2 * 13 + 9, UnoRound.WILD_FOUR]
	var u_rest: Array[int] = [2, 4, 6, 8, 10 + 13, 21, 22, 23, 24, 25, 12 + 13 * 2]
	var u_tail: Array[int] = [red_five]
	u_tail.append_array(u_rest)
	uno.start_round(_dealt_stock([u1, u2], u_tail))
	_check(uno.color == 0 and uno.discard == [red_five], "the pile starts with its colour")
	_check(uno.snapshot_for(1)["playable"] == [9, 3 * 13 + 5, UnoRound.WILD], "a card matches by colour or value, a wild always")
	_check(not uno.apply(1, {"t": "play", "card": UnoRound.WILD}) and not uno.apply(1, {"t": "play", "card": UnoRound.WILD, "color": 7}), "a wild needs a colour")
	_check(uno.apply(1, {"t": "play", "card": 3 * 13 + 5}) and uno.color == 3 and uno.current == 2, "a matching value changes the colour")
	_check(uno.apply(2, {"t": "play", "card": 3 * 13 + UnoRound.DRAW_TWO}) and uno.hands[1].size() == 6 + 2 and uno.current == 2, "Draw Two makes the next player draw and lose the turn")
	uno.discard = [5] as Array[int]
	uno.color = 0
	uno.hands[1] = [UnoRound.REVERSE, 3, 4] as Array[int]
	uno.current = 1
	_check(uno.apply(1, {"t": "play", "card": UnoRound.REVERSE}) and uno.current == 1, "Reverse acts as Skip with two players")
	uno.add_seat(3)
	uno.start_round()
	uno.discard = [5] as Array[int]
	uno.color = 0
	uno.hands[uno.current] = [UnoRound.REVERSE, 3] as Array[int]
	var mover := uno.current
	uno.apply(mover, {"t": "play", "card": UnoRound.REVERSE})
	_check(uno.direction == -1 and uno.current == uno.order[posmod(uno.order.find(mover) - 1, 3)], "Reverse flips the direction with three players")
	uno.current = mover
	uno.hands[mover] = [UnoRound.WILD_FOUR, 3] as Array[int]
	var victim := uno.order[posmod(uno.order.find(mover) + uno.direction, 3)]
	var victim_cards: int = uno.hands[victim].size()
	_check(uno.apply(mover, {"t": "play", "card": UnoRound.WILD_FOUR, "color": 2}) and uno.hands[victim].size() == victim_cards + 4 and uno.color == 2 and uno.current != victim, "Wild Draw Four makes the next player draw four and lose the turn")

	print("Go Fish")
	var fish := GoFishRound.new()
	fish.add_seat(1)
	fish.add_seat(2)
	var f1: Array[int] = [_card(0, 0), _card(0, 1), _card(1, 0), _card(2, 0), _card(3, 0), _card(4, 0), _card(5, 0)]
	var f2: Array[int] = [_card(0, 2), _card(0, 3), _card(6, 0), _card(7, 0), _card(8, 0), _card(9, 0), _card(10, 0)]
	var f_rest: Array[int] = [_card(1, 1), _card(11, 3), _card(12, 3)]
	_check(fish.start_round(_dealt_stock([f1, f2], f_rest)) and fish.hands[1].size() == 7 and fish.stock.size() == 3, "seven cards each for two players")
	_check(not fish.apply(2, {"t": "ask", "target": 1, "rank": 0}) and not fish.apply(1, {"t": "ask", "target": 1, "rank": 0}) and not fish.apply(1, {"t": "ask", "target": 2, "rank": 12}), "wrong turns, asking yourself and asking for a rank you lack are refused")
	_check(fish.apply(1, {"t": "ask", "target": 2, "rank": 0}) and fish.books[1] == [0] and fish.hands[1].size() == 5 and fish.current == 1, "asking successfully makes a book and keeps the turn")
	_check(fish.snapshot_for(2)["last"]["got"] == 2 and fish.snapshot_for(2)["counts"][2] == 5, "the table shows what was asked")
	_check(fish.apply(1, {"t": "ask", "target": 2, "rank": 1}) and fish.last_ask["fished"] and fish.last_ask["lucky"] and fish.current == 1, "fishing the asked rank keeps the turn")
	_check(fish.apply(1, {"t": "ask", "target": 2, "rank": 2}) and fish.last_ask["fished"] and not fish.last_ask["lucky"] and fish.current == 2, "any other fish passes the turn")
	fish.books = {1: [0, 1, 2, 3, 4, 5, 6] as Array[int], 2: [7, 8, 9, 10, 11] as Array[int]}
	fish.hands[1] = [_card(12, 0), _card(12, 1), _card(12, 2)] as Array[int]
	fish.hands[2] = [_card(12, 3)] as Array[int]
	fish.stock = [] as Array[int]
	fish.current = 1
	_check(fish.apply(1, {"t": "ask", "target": 2, "rank": 12}) and fish.phase == HandGameRound.Phase.RESULTS and fish.winners == [1] and fish.wins[1] == 1, "the player with most books wins when all thirteen are made")

	# Computer players: whole rounds of random legal moves always finish, and no card is ever lost.
	for game in [CardGames.MAU_MAU, CardGames.UNO, CardGames.GO_FISH]:
		var finished := 0
		for _attempt in 20:
			var sim: HandGameRound = MauMauRound.new() if game == CardGames.MAU_MAU else (UnoRound.new() if game == CardGames.UNO else GoFishRound.new())
			for id in [1, 2, 3]:
				sim.add_seat(id)
			sim.start_round()
			var moves := 0
			var intact := true
			while sim.phase == HandGameRound.Phase.PLAYING and moves < 3000:
				var action := sim.bot_action(sim.current)
				if action.is_empty() or not sim.apply(sim.current, action):
					intact = false
					break
				moves += 1
				intact = intact and _cards_in_play(sim) == (108 if game == CardGames.UNO else 52)
			if sim.phase == HandGameRound.Phase.RESULTS and intact and not sim.winners.is_empty():
				finished += 1
		_check(finished == 20, "%s: computer players finish 20 rounds with every card accounted for" % CardGames.title(game))


func _test_skip_bo() -> void:
	print("Skip-Bo")
	var round := SkipBoRound.new()
	round.option = 8
	for id in [1, 2]:
		round.add_seat(id)
	_check(round.start_round() and round.stocks[1].size() == 8 and round.stocks[2].size() == 8, "the host's setting sets the stock pile size")
	_check(round.hands[1].size() == 5 and round.hands[2].is_empty() and round.stock.size() == 162 - 16 - 5, "the first player draws five, the others wait for their turn")
	# Player 1: 1, 3, wild, 7, 7 in hand; stock top 2.
	round.hands[1] = [1, 3, 0, 7, 7] as Array[int]
	round.stocks[1] = [9, 2] as Array[int]
	var play := {"t": "play", "card": 1, "src": SkipBoRound.Source.HAND, "slot": 0, "pile": 0}
	_check(round.apply(1, play) and round.builds[0].size() == 1, "a 1 starts a build pile")
	_check(not round.apply(1, {"t": "play", "card": 3, "src": SkipBoRound.Source.HAND, "slot": 0, "pile": 0}), "a 3 does not fit on a pile holding a 1")
	_check(round.apply(1, {"t": "play", "card": 2, "src": SkipBoRound.Source.STOCK, "slot": 0, "pile": 0}) and round.stocks[1] == [9], "the stock top goes onto the pile")
	_check(round.apply(1, {"t": "play", "card": 0, "src": SkipBoRound.Source.HAND, "slot": 0, "pile": 0}) and round.builds[0].size() == 3, "a Skip-Bo stands for the next number")
	_check(round.apply(1, {"t": "play", "card": 3, "src": SkipBoRound.Source.HAND, "slot": 0, "pile": 1}) == false, "a 3 does not start a new pile either")
	_check(not round.apply(2, {"t": "discard", "card": 1, "slot": 0}) and round.current == 1, "only the current player may act")
	_check(round.apply(1, {"t": "discard", "card": 7, "slot": 2}) and round.discards[1][2] == [7] and round.current == 2 and round.hands[2].size() == 5, "discarding ends the turn and the next player draws to five")
	var snapshot := round.snapshot_for(2)
	_check(snapshot["builds"] == [3, 0, 0, 0] and snapshot["stock_tops"][1] == 9 and not snapshot.has("hands") and snapshot["counts"][1] == 2, "a snapshot shows the piles and only counts of the hands")
	# A finished pile is cleared, an emptied hand is refilled, an emptied stock wins.
	round.current = 1
	round.builds[2] = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11] as Array[int]
	round.hands[1] = [12] as Array[int]
	_check(round.apply(1, {"t": "play", "card": 12, "src": SkipBoRound.Source.HAND, "slot": 0, "pile": 2}) and round.builds[2].is_empty() and round.completed.size() == 12 and round.hands[1].size() == 5, "a pile reaching 12 is cleared and an empty hand is refilled")
	round.builds[1] = [1] as Array[int]
	round.stocks[1] = [2] as Array[int]
	_check(round.apply(1, {"t": "play", "card": 2, "src": SkipBoRound.Source.STOCK, "slot": 0, "pile": 1}) and round.phase == HandGameRound.Phase.RESULTS and round.winners == [1], "playing the last stock card wins")
	var crowded := SkipBoRound.new()
	crowded.option = 30
	for id in 8:
		crowded.add_seat(id + 1)
	crowded.start_round()
	_check(crowded.stock_size < 30 and crowded.stock.size() >= SkipBoRound.RESERVED_CARDS - SkipBoRound.HAND_SIZE, "a big table shrinks the stock so the deck is enough")
	var mau := MauMauRound.new()
	mau.option = 8
	for id in [1, 2]:
		mau.add_seat(id)
	mau.start_round()
	_check(mau.hands[1].size() == 8 and mau.hands[2].size() == 8, "Mau Mau deals the host's number of cards")
	var uno := UnoRound.new()
	for id in [1, 2]:
		uno.add_seat(id)
	uno.start_round()
	_check(uno.hands[1].size() == UnoRound.HAND_SIZE, "Uno deals its default without a setting")
	# Computer players finish whole games with every card accounted for.
	var finished := 0
	for _attempt in 10:
		var sim := SkipBoRound.new()
		sim.option = 6
		for id in [1, 2, 3]:
			sim.add_seat(id)
		sim.start_round()
		var moves := 0
		var intact := true
		while sim.phase == HandGameRound.Phase.PLAYING and moves < 5000:
			var action := sim.bot_action(sim.current)
			if action.is_empty() or not sim.apply(sim.current, action):
				intact = false
				break
			moves += 1
			var total := sim.stock.size() + sim.completed.size()
			for id in sim.order:
				total += sim.hands[id].size() + sim.stocks[id].size()
				for pile: Array in sim.discards[id]:
					total += pile.size()
			for pile: Array in sim.builds:
				total += pile.size()
			intact = intact and total == 162
		if sim.phase == HandGameRound.Phase.RESULTS and intact and sim.winners.size() == 1:
			finished += 1
	_check(finished == 10, "Skip-Bo: computer players finish 10 games with every card accounted for")


func _test_hand_game_mode() -> void:
	print("Hand game tables")
	for game_id in CardGames.HAND_GAMES:
		var mode := (load("res://scenes/cardgames/hand_game_mode.tscn") as PackedScene).instantiate() as HandGameMode
		mode.game_id = game_id
		root.add_child(mode)
		await process_frame
		var round := mode.get("_round") as HandGameRound
		_check(round.order.size() == 1 + HandGameMode.SOLO_BOTS, "%s: a solo table seats the player and two cats" % CardGames.title(game_id))
		mode.call("_start_round")
		round.current = HandGameMode.SOLO_ID
		if game_id == CardGames.SKIP_BO:
			round.call("_on_turn_changed") # Skip-Bo draws the hand when the turn starts
		mode.call("_after_change")
		await process_frame
		await process_frame
		if game_id == CardGames.SKIP_BO:
			await _check_skip_bo_table(mode)
			mode.queue_free()
			await process_frame
			continue
		var table := mode.get_node("%HandTable") as HandTable
		var hand_buttons: Array = table.get("_hand_buttons")
		var opponents := table.get("_opponents") as HBoxContainer
		_check(hand_buttons.size() == (round.hands[HandGameMode.SOLO_ID] as Array).size() and opponents.get_child_count() == 2, "%s: the table shows the hand and the two opponents" % CardGames.title(game_id))
		_check(mode.get_node("%SignLabel").text.contains("turn"), "%s: the sign names whose turn it is" % CardGames.title(game_id))
		var actions: Array[Dictionary] = []
		table.action_requested.connect(func(action: Dictionary) -> void: actions.append(action))
		if game_id == CardGames.GO_FISH:
			(hand_buttons[0] as TextureButton).pressed.emit()
			await process_frame
			(opponents.get_child(0) as Button).pressed.emit()
			_check(actions.size() == 1 and actions[0]["t"] == "ask", "Go Fish: pick a card, then a player to ask")
		else:
			(table.get("_stock_button") as TextureButton).pressed.emit()
			_check(actions.size() == 1 and actions[0]["t"] == "draw", "%s: pressing the stock asks to draw" % CardGames.title(game_id))
		mode.queue_free()
		await process_frame


func _check_skip_bo_table(mode: HandGameMode) -> void:
	var tables := mode.find_children("*", "SkipBoTable", true, false)
	_check(tables.size() == 1 and mode.find_children("*", "HandTable", true, false).is_empty(), "Skip-Bo: the mode swaps in its own table")
	var table := tables[0] as SkipBoTable
	var actions: Array[Dictionary] = []
	table.action_requested.connect(func(action: Dictionary) -> void: actions.append(action))
	var hand := _skip_bo_buttons(table, SkipBoTable.HAND_TOP)
	_check(hand.size() == SkipBoRound.HAND_SIZE and mode.get_node("%SignLabel").text.contains("turn"), "Skip-Bo: the table shows the hand and whose turn it is")
	hand[0].pressed.emit()
	var discard_pile := _skip_bo_buttons(table, SkipBoTable.OWN_TOP)[1]
	discard_pile.pressed.emit()
	_check(actions.size() == 1 and actions[0]["t"] == "discard" and actions[0]["slot"] == 0, "Skip-Bo: pick a hand card, then a discard pile to end the turn")


func _skip_bo_buttons(table: SkipBoTable, top: float) -> Array[Button]:
	var found: Array[Button] = []
	for child in table.get_child(0).get_children():
		if child is Button and absf((child as Button).position.y - top) < 9.0:
			found.append(child)
	found.sort_custom(func(a: Button, b: Button) -> bool: return a.position.x < b.position.x)
	return found


func _test_special_card_effects() -> void:
	print("Special card effects")
	var uno := {"color": 2}
	_check(HandTable.special_for(CardGames.UNO, UnoRound.SKIP, uno)["text"] == "SKIP!", "Uno: a skip announces itself")
	_check(bool(HandTable.special_for(CardGames.UNO, UnoRound.REVERSE, uno).get("spin", false)), "Uno: a reverse spins")
	_check(HandTable.special_for(CardGames.UNO, UnoRound.WILD_FOUR, uno)["text"] == "+4!", "Uno: a wild draw four shows +4")
	_check(HandTable.special_for(CardGames.UNO, 5, uno).is_empty(), "Uno: a number card has no effect")
	_check(HandTable.special_for(CardGames.MAU_MAU, MauMauRound.SEVEN, {"pending": 4})["text"] == "+4", "Mau Mau: a stacked seven shows the pending draw")
	_check(HandTable.special_for(CardGames.MAU_MAU, MauMauRound.JACK, {"wish": 1})["text"] == "WISH Hearts", "Mau Mau: a jack names the wished suit")
	_check(HandTable.special_for(CardGames.MAU_MAU, 0, {}).is_empty(), "Mau Mau: an ace has no effect")


func _test_hand_game_actions() -> void:
	print("Hand game actions")
	var mode := HandGameMode.new()
	var clean: Dictionary = mode.call("_clean_action", {"t": "play", "card": 5, "suit": 2, "evil": 1, "rank": "x", "target": [1]})
	_check(clean == {"t": "play", "card": 5, "suit": 2}, "only whitelisted plain values reach the rules")
	_check((mode.call("_clean_action", "nope") as Dictionary).is_empty() and (mode.call("_clean_action", {"card": 1}) as Dictionary).is_empty(), "malformed actions are dropped")
	mode.free()


func _test_soulmate() -> void:
	print("Soulmate co-op")
	var party := (load("res://scenes/menus/party_menu.tscn") as PackedScene).instantiate() as PartyMenu
	party.mode = GameModeMenu.MODE_SOULMATE
	party.mode_title = "Soulmate"
	root.add_child(party)
	await process_frame
	var hosted: Array[int] = []
	party.host_requested.connect(func(size: int) -> void: hosted.append(size))
	_find_button(party, "Host Soulmate").pressed.emit()
	_check(hosted == [2] and not _find_button(party, "Play solo").visible, "Soulmate hosting is fixed to a two-player party with no solo option")
	party.queue_free()
	await process_frame

	var session := NetSession.new()
	session.name = "NetSession"
	root.add_child(session)
	_check(session.host(GameModeMenu.MODE_SOULMATE, 2, "Host", 24737) == OK, "a two-player Soulmate party can be hosted")
	var lobby := (load("res://scenes/menus/lobby_menu.tscn") as PackedScene).instantiate() as LobbyMenu
	lobby.session = session
	lobby.mode_title = "Soulmate"
	root.add_child(lobby)
	await process_frame
	_check(_find_button(lobby, "Start").disabled, "the Soulmate lobby cannot start with one player")
	session.players[2] = {"name": "Guest", "race": "siamese"}
	lobby.refresh()
	_check(not _find_button(lobby, "Start").disabled, "the Soulmate lobby can start with exactly two players")
	lobby.queue_free()
	await process_frame
	session.players[1]["race"] = "tabby"
	var mode := (load("res://scenes/soulmate/soulmate.tscn") as PackedScene).instantiate() as SoulmateMode
	mode.net = session
	root.add_child(mode)
	await process_frame
	_check(SoulmateMode.LEVELS.size() == 3 and mode.get("_cats").size() == 2, "Soulmate builds three levels with two cats")
	var cats: Dictionary = mode.get("_cats")
	var local_cat := cats[NetSession.HOST_ID] as CatController
	_check(local_cat.wall_climb_enabled and local_cat.collision_mask == 3, "Soulmate enables wall movement and cat stacking collisions")
	var enemies: Dictionary = mode.get("_enemy_targets")
	var enemy: Hittable = enemies.values()[0]
	var enemy_health := float(enemy.get("health"))
	(local_cat.get_node("Attack") as CatAttack).land_hit(enemy, 10.0)
	_check(float(enemy.get("health")) == enemy_health - 10.0, "Soulmate turrets can be damaged by the cat attack")
	var completions: Array[Dictionary] = []
	mode.completed.connect(func(stats: Dictionary) -> void: completions.append(stats))
	for stage in SoulmateMode.LEVELS.size():
		var heart: Vector2 = mode.get("_heart_position")
		for cat: CatController in cats.values():
			cat.global_position = heart
		mode.call("_mark_heart_ready", NetSession.HOST_ID, stage)
		_check(mode.get("_stage_index") == stage, "one cat alone cannot complete level %d" % (stage + 1))
		mode.call("_mark_heart_ready", 2, stage)
	_check(completions.size() == 1 and completions[0]["levels"] == 3 and completions[0].has("time_seconds"), "both heart interactions finish the run and record stats")
	mode.queue_free()
	session.leave()
	session.queue_free()
	await process_frame

	var main := (load("res://scenes/main/main.tscn") as PackedScene).instantiate() as Main
	main.set(&"profile_path", SCRATCH_PROFILE)
	root.add_child(main)
	await process_frame
	var main_net := main.get("_net") as NetSession
	_check(main_net.host(GameModeMenu.MODE_SOULMATE, 2, "Host", 24738) == OK, "Main can host a Soulmate party")
	main_net.players[1]["race"] = "tabby"
	main_net.players[2] = {"name": "Guest", "race": "siamese"}
	main.set("_pending_mode", GameModeMenu.MODE_SOULMATE)
	main.call("_on_party_game_starting", {})
	await process_frame
	_check(_current_scene(main) is SoulmateMode, "the party start opens the Soulmate mode")
	var result_stats := {"time_seconds": 123.4, "deaths": 2, "enemies_defeated": 4, "levels": 3}
	(_current_scene(main) as SoulmateMode).completed.emit(result_stats)
	await process_frame
	var results := _current_scene(main) as SoulmateResultsMenu
	_check(results != null and _find_label(results, "All 3 levels completed") and _find_label(results, "Time: 02:03.4") and _find_label(results, "Enemies defeated: 4") and _find_button(results, "Return to hub") != null, "Main shows Soulmate results with time and enemy stats")
	_find_button(results, "Return to hub").pressed.emit()
	await process_frame
	_check(_current_scene(main) is Hub and not main_net.in_party(), "the Soulmate results action returns to the hub and leaves the party")
	main.queue_free()
	await process_frame


func _press_enter() -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.keycode = KEY_ENTER
		event.physical_keycode = KEY_ENTER
		event.pressed = pressed
		Input.parse_input_event(event)


## Waits (bounded) until the transition has finished.
func _finish_transition(transition: ScreenTransition) -> void:
	var deadline := Time.get_ticks_msec() + 3000
	while transition.is_playing() and Time.get_ticks_msec() < deadline:
		await process_frame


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
	_check(not (hub.get_node("Teleporter") as Teleporter).interaction_enabled and not (hub.get_node("ProfileStatue") as ProfileStatue).interaction_enabled, "the open inventory disables the teleporter and the statue")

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
	_check((hub.get_node("Teleporter") as Teleporter).interaction_enabled and (hub.get_node("ProfileStatue") as ProfileStatue).interaction_enabled, "closing the inventory enables them again")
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


func _remove_scratch_profile() -> void:
	for suffix in ["", ".broken", ".tmp"]:
		if FileAccess.file_exists(SCRATCH_PROFILE + suffix):
			DirAccess.remove_absolute(SCRATCH_PROFILE + suffix)


## A cat standing at `x` on a test floor, driven directly (no keyboard), playing `race_id`.
func _spawn_cat(world: Node2D, x: float, race_id: StringName) -> CatController:
	var cat := (load("res://scenes/player/cat.tscn") as PackedScene).instantiate() as CatController
	cat.get_node("LocalInput").free()
	cat.position = Vector2(x, 0)
	world.add_child(cat)
	(cat.get_node("Race") as CatRaceState).apply(RaceCatalog.find(race_id))
	return cat


func _wait_physics(frames: int) -> void:
	for i in frames:
		await physics_frame


func _test_races() -> void:
	print("Races, stats and damage rules")
	var races := RaceCatalog.RACES
	_check(races.size() >= 5, "there are at least five races (%d)" % races.size())
	var ids := {}
	var damage_power: Array[float] = []
	for race in races:
		ids[race.id] = true
		_check(race.stats.is_valid(), "%s spends exactly %d stat points, each %d-%d" % [race.display_name, CatStats.BUDGET, CatStats.MIN_POINTS, CatStats.MAX_POINTS])
		var slots := {}
		var abilities_ok := true
		var power := 0.0
		for ability in race.abilities:
			slots[ability.slot] = true
			abilities_ok = abilities_ok and ability.cooldown >= 2.0 and ability.cooldown <= 10.0 and ability.damage <= 20.0
			match ability.kind:
				CatAbility.Kind.PROJECTILE:
					abilities_ok = abilities_ok and ability.speed > 0.0 and ability.duration > 0.0 and ability.damage > 0.0
				CatAbility.Kind.LUNGE:
					abilities_ok = abilities_ok and ability.speed > 0.0 and ability.duration > 0.0 and ability.damage > 0.0
				CatAbility.Kind.RECOVERY:
					abilities_ok = abilities_ok and ability.speed > 0.0
				CatAbility.Kind.SLAM:
					abilities_ok = abilities_ok and ability.radius > 0.0 and ability.damage > 0.0
				CatAbility.Kind.GUARD:
					abilities_ok = abilities_ok and ability.duration > 0.0 and ability.guard_reduction > 0.0 and ability.guard_reduction < 1.0
			abilities_ok = abilities_ok and (ability.slot != CatAbility.Slot.DOWN or ability.kind == CatAbility.Kind.SLAM or ability.kind == CatAbility.Kind.GUARD)
			power += ability.damage / ability.cooldown
		damage_power.append(power)
		_check(race.abilities.size() == 4 and slots.size() == 4, "%s has one ability in each of the four slots" % race.display_name)
		_check(abilities_ok, "%s abilities have sane cooldowns, damage and per-kind numbers" % race.display_name)
		_check(race.passive != null and race.passive.display_name != "" and race.passive.description != "", "%s has a described passive" % race.display_name)
		_check(race.sheet != null and race.sheet.get_size() == CatAnimator.SHEET.get_size(), "%s has a sprite sheet shaped like the base cat sheet" % race.display_name)
		var fits_menu := race.display_name.length() <= 12 and race.description.length() <= 52 and race.passive.description.length() <= 34
		for ability in race.abilities:
			fits_menu = fits_menu and ability.display_name.length() <= 14 and ability.description.length() <= 32
		_check(fits_menu, "%s texts are short enough for the selection menu" % race.display_name)
	_check(ids.size() == races.size(), "race ids are unique")
	_check(RaceCatalog.find(&"tabby") == RaceCatalog.default_race() and RaceCatalog.find(&"nope") == null, "the catalog finds races by id")
	_check(damage_power.max() / damage_power.min() <= 2.0, "no race's ability damage output is more than twice another's (%.1f - %.1f per second)" % [damage_power.min(), damage_power.max()])

	var worst := 1.0
	for attacker in races:
		for defender in races:
			var ratio := DamageRules.basic_attack_dps(attacker, defender) / DamageRules.basic_attack_dps(defender, attacker)
			worst = maxf(worst, maxf(ratio, 1.0 / ratio))
	_check(worst <= 1.25, "no race matchup is more than 25%% lopsided in basic attack damage per second (worst %.2f)" % worst)
	_check(DamageRules.basic_attack_dps(RaceCatalog.find(&"tabby"), RaceCatalog.find(&"tabby")) > 0.0, "a mirror match deals damage")

	var neutral := CatStats.new()
	_check(is_equal_approx(neutral.damage_multiplier(), 1.0) and is_equal_approx(neutral.cooldown_multiplier(), 1.0) and is_equal_approx(neutral.damage_taken_multiplier(), 1.0) and is_equal_approx(neutral.speed_multiplier(), 1.0), "neutral stats change nothing")
	var strong := CatStats.new()
	strong.strength = 8
	strong.dexterity = 8
	strong.defense = 8
	strong.speed = 8
	_check(strong.damage_multiplier() > 1.0 and strong.cooldown_multiplier() < 1.0 and strong.damage_taken_multiplier() < 1.0 and strong.speed_multiplier() > 1.0, "higher stats hit harder, recover faster, take less and move faster")
	_check(not strong.is_valid(), "a stat block over the point budget is invalid")

	var tabby := RaceCatalog.find(&"tabby")
	var coon := RaceCatalog.find(&"maine_coon")
	var siamese := RaceCatalog.find(&"siamese")
	var bengal := RaceCatalog.find(&"bengal")
	_check(DamageRules.outgoing(10.0, null, true) == 10.0, "without a race damage is unchanged")
	_check(is_equal_approx(DamageRules.outgoing(10.0, siamese, false), 11.2), "strength scales outgoing damage")
	_check(DamageRules.outgoing(10.0, bengal, true) > DamageRules.outgoing(10.0, bengal, false), "the Bengal passive adds damage while rushing")
	_check(DamageRules.outgoing(10.0, tabby, true) == DamageRules.outgoing(10.0, tabby, false), "other races get no rush bonus")
	_check(is_equal_approx(DamageRules.incoming(10.0, coon, 1.0), 8.5), "defense reduces incoming damage")
	_check(is_equal_approx(DamageRules.incoming(10.0, coon, 0.3), 6.8), "Thick Mane reduces damage at low health")
	_check(is_equal_approx(DamageRules.incoming(10.0, null, 1.0, 0.75), 2.5), "a guard blocks its share of damage")
	_check(DamageRules.incoming(0.4, coon, 1.0) == DamageRules.MIN_DAMAGE, "a hit never does less than the minimum damage")
	_check(DamageRules.incoming(10.0, siamese, 1.0) > DamageRules.incoming(10.0, coon, 1.0), "a glass cannon takes more damage than a tank")


func _test_abilities() -> void:
	print("Abilities")
	_check(CatAbilities.slot_for_aim(Vector2.ZERO) == CatAbility.Slot.NEUTRAL, "no direction selects the neutral ability")
	_check(CatAbilities.slot_for_aim(Vector2(1, 0)) == CatAbility.Slot.SIDE and CatAbilities.slot_for_aim(Vector2(-1, 0)) == CatAbility.Slot.SIDE, "left or right selects the side ability")
	_check(CatAbilities.slot_for_aim(Vector2(0, -1)) == CatAbility.Slot.UP and CatAbilities.slot_for_aim(Vector2(0, 1)) == CatAbility.Slot.DOWN, "up and down select the up and down abilities")
	_check(CatAbilities.slot_for_aim(Vector2(1, -1)) == CatAbility.Slot.UP, "up wins over sideways")

	var world := _wildlife_floor(2600.0) # wide: the test cats stand up to x = 1100
	var cat := _spawn_cat(world, 100.0, &"tabby")
	await _wait_physics(30)
	var abilities := cat.get_node("Abilities") as CatAbilities
	var used: Array[int] = []
	abilities.ability_used.connect(func(slot: int, _ability: CatAbility) -> void: used.append(slot))

	# Cooldowns.
	_check(abilities.cooldown_ratio(CatAbility.Slot.NEUTRAL) == 0.0, "abilities start ready")
	cat.aim = Vector2.ZERO
	cat.ability_requested = true
	await physics_frame
	_check(used == [CatAbility.Slot.NEUTRAL], "the ability request uses the slot picked by the aim")
	_check(not cat.ability_requested, "the request is consumed")
	_check(abilities.cooldown_left(CatAbility.Slot.NEUTRAL) > 3.8 and abilities.cooldown_ratio(CatAbility.Slot.NEUTRAL) > 0.9, "using an ability starts its cooldown")
	_check(not abilities.use_slot(CatAbility.Slot.NEUTRAL), "an ability on cooldown cannot be used")
	_check(abilities.use_slot(CatAbility.Slot.SIDE) and abilities.cooldown_left(CatAbility.Slot.NEUTRAL) > 0.0, "each slot has its own cooldown")
	for projectile in world.get_children():
		if projectile is AbilityProjectile:
			projectile.queue_free()
	for i in 270:
		await physics_frame
	_check(abilities.cooldown_ratio(CatAbility.Slot.NEUTRAL) == 0.0 and abilities.use_slot(CatAbility.Slot.NEUTRAL), "an ability is ready again once its cooldown has passed")
	var quick := _spawn_cat(world, 600.0, &"siamese")
	var slow := _spawn_cat(world, 700.0, &"maine_coon")
	var base := (RaceCatalog.find(&"siamese").ability_for(CatAbility.Slot.UP)).cooldown
	(quick.get_node("Abilities") as CatAbilities).use_slot(CatAbility.Slot.UP)
	(slow.get_node("Abilities") as CatAbilities).use_slot(CatAbility.Slot.UP)
	var quick_wait := (quick.get_node("Abilities") as CatAbilities).cooldown_left(CatAbility.Slot.UP)
	var slow_wait := (slow.get_node("Abilities") as CatAbilities).cooldown_left(CatAbility.Slot.UP)
	_check(quick_wait < base and slow_wait > RaceCatalog.find(&"maine_coon").ability_for(CatAbility.Slot.UP).cooldown, "dexterity shortens or lengthens cooldowns (%.2f vs %.2f)" % [quick_wait, slow_wait])
	quick.queue_free()
	slow.queue_free()

	# Projectile (neutral).
	var target := _attack_dummy(world, Vector2(190, 0), 100.0, 5)
	var projectile_cat := _spawn_cat(world, 100.0, &"tabby")
	await _wait_physics(30)
	(projectile_cat.get_node("Abilities") as CatAbilities).use_slot(CatAbility.Slot.NEUTRAL)
	var projectiles := 0
	for node in world.get_children():
		if node is AbilityProjectile:
			projectiles += 1
	_check(projectiles == 1, "the neutral special throws a projectile")
	await _wait_physics(40)
	_check(is_equal_approx(target.health, 100.0 - 12.0), "the projectile hits for the ability's damage (%.1f)" % target.health)
	var remaining := 0
	for node in world.get_children():
		if node is AbilityProjectile:
			remaining += 1
	_check(remaining == 0, "a projectile disappears when it hits")
	projectile_cat.queue_free()

	# Attacks stop at walls: a wall 40 px ahead of the cat, a dummy right behind it.
	var wall := StaticBody2D.new()
	var wall_shape := CollisionShape2D.new()
	var wall_rect := RectangleShape2D.new()
	wall_rect.size = Vector2(8, 60)
	wall_shape.shape = wall_rect
	wall.add_child(wall_shape)
	world.add_child(wall)
	var shooter := _spawn_cat(world, 1500.0, &"tabby")
	await _wait_physics(30)
	wall.position = Vector2(1540, shooter.global_position.y - 20.0)
	var behind_wall := _attack_dummy(world, Vector2(1570, shooter.global_position.y), 100.0, 5)
	await _wait_physics(2)
	(shooter.get_node("Abilities") as CatAbilities).use_slot(CatAbility.Slot.NEUTRAL)
	var shooter_attack := shooter.get_node("Attack") as CatAttack
	var effects: Array[ElementEffect] = []
	for element in [&"water", &"air", &"fire", &"poison", &"ground"]:
		effects.append(ElementEffect.cast(element, shooter_attack, shooter, 1.0, 10.0, 1.0, 1.0, shooter.global_position + Vector2(12, -4)))
	await _wait_physics(120)
	_check(behind_wall.health == 100.0, "projectiles and elemental specials stop at a wall (%.0f)" % behind_wall.health)
	var airborne := 0
	for node in world.get_children():
		if node is AbilityProjectile or (node is ElementEffect and node.kind in [&"water", &"air", &"poison"]):
			airborne += 1
	_check(airborne == 0, "they disappear against the wall instead of passing through (%d left)" % airborne)
	shooter.queue_free()
	wall.queue_free()
	behind_wall.get_parent().queue_free()

	# Lunge (side).
	var lunge_cat := _spawn_cat(world, 100.0, &"tabby")
	var lunge_target := _attack_dummy(world, Vector2(125, 0), 100.0, 5)
	await _wait_physics(30)
	var lunge_start := lunge_cat.global_position.x
	lunge_cat.aim = Vector2(1, 0)
	lunge_cat.ability_requested = true
	await _wait_physics(30)
	_check(lunge_cat.global_position.x > lunge_start + 30.0, "the side special rushes the cat forward (%.0f px)" % (lunge_cat.global_position.x - lunge_start))
	_check(is_equal_approx(lunge_target.health, 100.0 - 14.0), "a lunge hits each target once (%.1f)" % lunge_target.health)
	lunge_cat.queue_free()
	lunge_target.get_parent().queue_free()

	# Recovery (up).
	var jump_cat := _spawn_cat(world, 300.0, &"tabby")
	await _wait_physics(30)
	jump_cat.aim = Vector2(0, -1)
	jump_cat.ability_requested = true
	var peak := 0.0
	for i in 40:
		await physics_frame
		peak = minf(peak, jump_cat.global_position.y)
	_check(peak < -35.0, "the up special launches the cat high (peak %.0f px)" % peak)
	jump_cat.queue_free()

	# Slam (down).
	var slam_cat := _spawn_cat(world, 400.0, &"tabby")
	var near := _attack_dummy(world, Vector2(420, 0), 100.0, 5)
	var far_dummy := _attack_dummy(world, Vector2(470, 0), 100.0, 5)
	await _wait_physics(30)
	slam_cat.aim = Vector2(0, 1)
	slam_cat.ability_requested = true
	await _wait_physics(3)
	_check(is_equal_approx(near.health, 84.0) and far_dummy.health == 100.0, "the down special shockwave hits only what is in its radius (%.0f, %.0f)" % [near.health, far_dummy.health])
	slam_cat.queue_free()
	near.get_parent().queue_free()
	far_dummy.get_parent().queue_free()

	# Guard (down, Maine Coon) and cat-vs-cat damage.
	var guard_cat := _spawn_cat(world, 800.0, &"maine_coon")
	await _wait_physics(30)
	var guard_vitals := guard_cat.get_node("Vitals") as CatVitals
	var guard_hurtbox := guard_cat.get_node("Hurtbox") as CatHurtbox
	(guard_cat.get_node("Abilities") as CatAbilities).use_slot(CatAbility.Slot.DOWN)
	_check(guard_hurtbox.is_guarding(), "the guard ability raises a guard")
	guard_hurtbox.take_hit(10.0, guard_cat.global_position + Vector2(-10, 0))
	_check(is_equal_approx(guard_vitals.health, 100.0 - 10.0 * 0.25 * 0.85), "a guarded hit is reduced by the guard and defense (%.2f)" % guard_vitals.health)
	await _wait_physics(100)
	_check(not guard_hurtbox.is_guarding(), "the guard ends after its duration")
	guard_vitals.health = 100.0
	guard_hurtbox.take_hit(10.0, guard_cat.global_position + Vector2(-10, 0))
	_check(is_equal_approx(guard_vitals.health, 100.0 - 8.5), "an unguarded hit only gets the defense reduction (%.2f)" % guard_vitals.health)
	guard_cat.queue_free()

	# Passives and the speed stat.
	var regen_cat := _spawn_cat(world, 900.0, &"tabby")
	var regen_vitals := regen_cat.get_node("Vitals") as CatVitals
	regen_vitals.health = 50.0
	regen_vitals.tick(3.9, 0.0)
	_check(regen_vitals.health == 50.0, "Second Wind waits for its delay before healing")
	regen_vitals.tick(0.2, 0.0)
	_check(is_equal_approx(regen_vitals.health, 50.4), "Second Wind heals after the delay (%.2f)" % regen_vitals.health)
	regen_vitals.take_damage(5.0)
	regen_vitals.tick(1.0, 0.0)
	_check(is_equal_approx(regen_vitals.health, 45.4), "taking damage restarts the regeneration delay (%.2f)" % regen_vitals.health)
	regen_cat.queue_free()

	var thief := _spawn_cat(world, 1000.0, &"siamese")
	var victim := _attack_dummy(world, Vector2(1010, 0), 100.0, 5)
	var thief_vitals := thief.get_node("Vitals") as CatVitals
	thief_vitals.health = 50.0
	(thief.get_node("Attack") as CatAttack).land_hit(victim, 10.0)
	_check(is_equal_approx(thief_vitals.health, 51.5), "Predator Instinct heals a share of the damage dealt (%.2f)" % thief_vitals.health)
	thief.queue_free()
	victim.get_parent().queue_free()

	var fast := _spawn_cat(world, 1100.0, &"bengal")
	var heavy := _spawn_cat(world, 1100.0, &"maine_coon")
	await _wait_physics(30)
	fast.move_direction = 1.0
	heavy.move_direction = 1.0
	await _wait_physics(40)
	_check(fast.global_position.x > heavy.global_position.x + 3.0, "the speed stat changes how fast a cat walks (%.0f vs %.0f)" % [fast.global_position.x, heavy.global_position.x])
	world.queue_free()
	await process_frame


func _test_run_cards() -> void:
	print("Run cards and elements")
	_check(RunCatalog.ABILITIES.size() >= 10, "there are at least ten ability cards (%d)" % RunCatalog.ABILITIES.size())
	_check(RunCatalog.ELEMENTS.size() == 6 and ElementRules.COOLDOWN[&"poison"] == 1.0 and ElementRules.COOLDOWN[&"fire"] == 10.0, "six elements; poison has a 1 s cooldown and the rest 10 s")
	_check(RunCatalog.slots_for_level(1) == 2 and RunCatalog.slots_for_level(5) == 2 and RunCatalog.slots_for_level(6) == 3 and RunCatalog.slots_for_level(21) == 5 and RunCatalog.slots_for_level(500) == 5, "a profile starts with 2 slots, gains one per 5 levels and stops at 5")
	var build := RunBuild.new(2)
	_check(build.pick(&"sharp_claws") and build.pick(&"keen_eye") and not build.pick(&"focus"), "a full build refuses a new ability card")
	_check(build.pick(&"sharp_claws") and build.level_of(&"sharp_claws") == 2, "an owned card can be taken again to upgrade it")
	for i in 3:
		build.pick(&"sharp_claws")
	_check(build.level_of(&"sharp_claws") == 5 and not build.pick(&"sharp_claws") and not build.offers().has(&"sharp_claws"), "a card stops at level 5 and is no longer offered")
	_check(build.pick(&"fire") and not build.pick(&"water") and build.pick(&"fire") and build.element == &"fire" and build.slots_used() == 2, "exactly one element, which uses no ability slot")
	_check(not build.offers().any(func(id: StringName) -> bool: return RunCatalog.is_element(id) and id != &"fire"), "other elements are no longer offered")
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var fresh := RunBuild.new(2)
	var ok := true
	for i in 30:
		var draft := fresh.draft(3, rng)
		ok = ok and draft.size() == 3 and draft.has(draft[0]) and draft.count(draft[0]) == 1 and draft.count(draft[1]) == 1 \
				and draft.any(func(id: StringName) -> bool: return RunCatalog.is_element(id))
	_check(ok, "a draft has three different cards and offers an element while none is chosen")
	var maxed := RunBuild.new(5)
	for id in RunCatalog.ABILITIES:
		for i in RunCatalog.MAX_LEVEL:
			maxed.pick(id)
	maxed.slot_limit = 12
	_check(maxed.crit_chance() <= 0.3 and maxed.crit_multiplier() <= 2.2 and maxed.damage_multiplier() <= 1.5 and maxed.attack_cooldown_multiplier() >= 0.7 and maxed.damage_taken_multiplier() >= 0.75 and maxed.lifesteal() <= 0.08, "fully upgraded cards stay within sane limits")
	var cooldown := RunBuild.new(5)
	cooldown.pick(&"fire")
	for i in 5:
		cooldown.pick(&"focus")
	_check(is_equal_approx(cooldown.special_cooldown(), 7.0), "five Focus upgrades cut the 10 s special to 7 s")
	var restored := RunBuild.from_snapshot(cooldown.to_snapshot())
	_check(restored != null and restored.element == cooldown.element and restored.levels == cooldown.levels
			and RunBuild.from_snapshot({"slots": 99}) == null, "run builds replicate through validated snapshots")
	var poison := RunBuild.new(5)
	poison.pick(&"poison")
	_check(CastPose.windup_for(&"poison") < 1.0 and is_equal_approx(poison.special_cooldown(), 1.0) and poison.damage_after(10.0, true) > poison.damage_after(10.0, false), "poison fires every second; a crit hits harder")


func _test_wave_rules() -> void:
	print("Wave rules")
	var steady := true
	for wave in range(2, 40):
		steady = steady and WaveRules.enemy_count(wave) > WaveRules.enemy_count(wave - 1) and WaveRules.health_scale(wave) > WaveRules.health_scale(wave - 1) and WaveRules.speed_scale(wave) >= WaveRules.speed_scale(wave - 1)
	_check(steady, "each wave has more and tougher enemies")
	_check(WaveRules.speed_scale(500) == WaveRules.MAX_SPEED_SCALE, "enemy speed is capped")
	_check(WaveRules.enemy_count(1, 3) > WaveRules.enemy_count(1, 1) and WaveRules.health_scale(1, 3) > WaveRules.health_scale(1, 1), "more players mean more and tougher enemies")
	var early := WaveRules.kinds_for_wave(1)
	var fifth := WaveRules.kinds_for_wave(5)
	_check(early.size() == WaveRules.enemy_count(1) and not early.has(&"runner") and not early.has(&"brute"), "wave 1 is only grunts")
	_check(fifth.has(&"brute") and fifth.has(&"runner") and fifth.size() == WaveRules.enemy_count(5), "wave 5 adds runners and a brute")
	_check(WaveRules.run_xp_needed(2) > WaveRules.run_xp_needed(1), "each run level needs more experience")
	_check(float(WaveRules.stats_for(&"grunt", 1)["health"]) <= 20.0 and float(WaveRules.stats_for(&"grunt", 1)["damage"]) <= 5.0, "a first-wave grunt falls to two basic hits and barely hurts")
	_check(WaveRules.enemy_count(1) * (WaveRules.KINDS[&"grunt"]["run_xp"] as int) >= WaveRules.run_xp_needed(1), "clearing wave 1 earns the first card")


func _first_enemy(mode: WaveMode) -> WaveEnemy:
	for node in mode.get_node("Enemies").get_children():
		if node is WaveEnemy:
			return node
	return null


func _test_wave_prep() -> void:
	print("Wave preparation")
	var prep := WavePrep.new()
	_check(not prep.is_active() and not prep.skip() and not prep.tick(1.0), "an idle preparation cannot be skipped or finish")
	prep.begin()
	_check(is_equal_approx(prep.left, 20.0) and prep.is_active(), "preparation lasts 20 seconds")
	_check(not prep.tick(19.0) and prep.is_active() and prep.tick(1.5) and not prep.is_active(), "it counts down and finishes once")
	prep.begin()
	_check(prep.skip() and not prep.is_active() and not prep.tick(1.0), "skipping ends it without a second finish")
	prep.begin(5.0)
	prep.cancel()
	_check(not prep.is_active(), "a preparation can be cancelled")


func _test_enemy_sprites() -> void:
	print("Enemy sprites")
	var sheets_match := true
	var looks: Array[StringName] = []
	for kind: StringName in WaveRules.KINDS:
		looks.append(WaveRules.KINDS[kind]["look"])
	for index in 4:
		looks.append(StringName("spirit_%d" % index))
	looks.append(&"spirit_boss")
	for look in looks:
		var info: Dictionary = EnemySprite.LOOKS.get(look, {})
		if info.is_empty():
			sheets_match = false
			continue
		var cell: Vector2i = info["cell"]
		var sheet: Texture2D = info["sheet"]
		sheets_match = sheets_match and sheet.get_width() == 6 * cell.x and sheet.get_height() == 3 * cell.y
	_check(sheets_match, "every wave enemy and spirit has a sheet of 6 x 3 cells")
	var sprite := EnemySprite.new()
	root.add_child(sprite)
	sprite.setup(&"slime")
	var strikes: Array[int] = [0]
	sprite.strike.connect(func() -> void: strikes[0] += 1)
	sprite.set_moving(true)
	_check(sprite.animation == &"walk", "a moving enemy plays its walk animation")
	sprite.attack()
	sprite.set_moving(false)
	_check(sprite.is_attacking() and sprite.animation == &"attack", "an attack is not interrupted by walking or idling")
	await create_timer(0.8).timeout
	_check(strikes[0] == 1 and not sprite.is_attacking() and sprite.animation == &"idle", "an attack strikes once and returns to idle")
	sprite.attack()
	sprite.cancel_attack()
	await create_timer(0.8).timeout
	_check(strikes[0] == 1, "a cancelled attack never strikes")
	sprite.queue_free()


func _test_forest_map() -> void:
	print("Forest map")
	var forest := (load("res://scenes/world/forest_map.tscn") as PackedScene).instantiate() as ForestMap
	root.add_child(forest)
	await _wait_physics(3)
	var walk_in := forest.walk_in_position(0, 1000.0)
	_check(absf(walk_in.x - 1000.0) >= 200.0 and walk_in.y > ForestMap.SKY_Y, "walk-in enemies start on the ground beyond the screen edge")
	var near_end := forest.walk_in_position(1, float(ForestMap.SIZE.x) - 100.0)
	_check(near_end.x < ForestMap.SIZE.x - ForestMap.EDGE_MARGIN + 1.0 and near_end.x > 1800.0, "walk-in enemies switch sides at the end of the map")
	_check(ForestMap.is_sky_drop(2) and not ForestMap.is_sky_drop(0) and not ForestMap.is_sky_drop(1), "every third enemy falls out of the sky")
	var drop := forest.sky_drop_position(2, 1000.0)
	var landing := SurfaceProbe.find(forest, drop.x, drop.y, 300.0)
	_check(drop.y == ForestMap.SKY_Y and not is_nan(landing) and landing <= ForestMap.LEDGE_MAX_Y, "sky drops land on a ledge or hill")
	forest.queue_free()
	await process_frame


## A GroundNav over a drawn grid: '#' is solid.
func _nav_of(rows: Array[String], clearance: int = 1, max_jump: int = 2) -> GroundNav:
	return GroundNav.new(Vector2i(rows[0].length(), rows.size()), clearance, max_jump, func(cell: Vector2i) -> bool:
		return rows[cell.y][cell.x] == "#")


func _nav_node(nav: GroundNav, cell_x: int, feet_row: int) -> int:
	return nav.node_at(Vector2(cell_x * 16 + 8, (feet_row + 1) * 16))


func _test_ground_nav() -> void:
	print("Ground navigation")
	var low_wall := _nav_of([
		"..............", "..............", "..............", "..............", "..............",
		"......#.......", "......#.......", "##############"])
	var from := _nav_node(low_wall, 2, 6)
	var to := _nav_node(low_wall, 10, 6)
	var path := low_wall.find_path(from, to)
	var jumps := 0
	for index in range(1, path.size()):
		jumps += 1 if low_wall.edge_kind(path[index - 1], path[index]) == GroundNav.Edge.JUMP else 0
	_check(path.size() > 0 and path[path.size() - 1] == to and jumps == 1, "a path jumps over a wall two tiles high")
	var high_wall := _nav_of([
		"..............", "..............", "..............", "......#.......", "......#.......",
		"......#.......", "......#.......", "##############"])
	var blocked := high_wall.find_path(_nav_node(high_wall, 2, 6), _nav_node(high_wall, 10, 6))
	_check(blocked.size() > 0 and blocked[blocked.size() - 1] != _nav_node(high_wall, 10, 6) and high_wall.node_position(blocked[blocked.size() - 1]).x < 6 * 16, "with a wall too high the path stops in front of it")
	var gap := _nav_of([
		"..............", "..............", "..............", "..............", "..............",
		"..............", "..............", "######.#######", "##############"])
	var gap_path := gap.find_path(_nav_node(gap, 2, 6), _nav_node(gap, 10, 6))
	_check(gap_path.size() > 0 and gap_path[gap_path.size() - 1] == _nav_node(gap, 10, 6), "a path crosses a one tile gap")
	var pit := _nav_of([
		"..............", "..............", "..............", "..............", "######..######",
		"######..######", "######..######", "######..######", "######..######", "##############"])
	var pit_path := pit.find_path(_nav_node(pit, 2, 3), _nav_node(pit, 10, 3))
	_check(pit_path.size() > 0 and pit.node_position(pit_path[pit_path.size() - 1]).y <= 4 * 16, "a path never drops into a pit it cannot climb out of")
	var steering := PathSteering.new(low_wall, 900.0)
	steering.update(0.016, Vector2(5 * 16 + 8, 7 * 16), true, false, Vector2(10 * 16 + 8, 7 * 16))
	_check(steering.move_dir == 1.0 and steering.jump_speed > 0.0, "the steering jumps at the foot of a ledge and keeps heading for it")
	var tall := GroundNav.jump_speed(3, 900.0)
	_check(tall > GroundNav.jump_speed(2, 900.0) and tall * tall / (2.0 * 900.0) > 3.0 * 16.0, "a higher ledge needs a harder jump that clears it")
	var forest := (load("res://scenes/world/forest_map.tscn") as PackedScene).instantiate() as ForestMap
	root.add_child(forest)
	for clearance in [1, 2]:
		var forest_nav := forest.nav_for(clearance, 3)
		var west := forest_nav.node_at(Vector2(216.0, 224.0))
		var east := forest_nav.node_at(Vector2(2200.0, 224.0))
		var there := forest_nav.find_path(west, east)
		var back := forest_nav.find_path(east, west)
		_check(there[there.size() - 1] == east and back[back.size() - 1] == west, "%d tile tall enemies can walk the whole forest map both ways" % clearance)
	forest.queue_free()


func _test_enemy_pathing() -> void:
	print("Enemy pathing")
	var forest := (load("res://scenes/world/forest_map.tscn") as PackedScene).instantiate() as ForestMap
	root.add_child(forest)
	var cat := (load("res://scenes/player/cat.tscn") as PackedScene).instantiate() as CatController
	cat.get_node("LocalInput").free()
	forest.add_child(cat)
	cat.global_position = Vector2(1000.0, 200.0)
	var enemy := WaveEnemy.new()
	enemy.kind = &"runner"
	enemy.position = Vector2(300.0, 224.0)
	forest.add_child(enemy)
	var frames := 0
	var embedded := false
	var space := forest.get_world_2d().direct_space_state
	while frames < 1500 and absf(enemy.global_position.x - cat.global_position.x) > 24.0:
		await physics_frame
		frames += 1
		var query := PhysicsPointQueryParameters2D.new()
		query.position = enemy.global_position + Vector2(0.0, -3.0)
		query.collision_mask = 1
		embedded = embedded or not space.intersect_point(query, 1).is_empty()
	_check(absf(enemy.global_position.x - cat.global_position.x) <= 24.0, "an enemy finds its way over hills and ledges to the cat (%d frames)" % frames)
	_check(not embedded, "an enemy never ends up inside the ground")
	var spirit_world := (load("res://scenes/world/world.tscn") as PackedScene).instantiate() as World
	root.add_child(spirit_world)
	await _wait_physics(3)
	for id: Variant in spirit_world._enemies.keys():
		(spirit_world._enemies[id] as SpiritEnemy).queue_free()
	spirit_world._enemies.clear()
	spirit_world._player.global_position = Vector2(1000.0, 200.0)
	spirit_world._spawn_spirit(900, 0, false, 14.0, spirit_world.on_ground(Vector2(300.0, 60.0)))
	spirit_world._spawn_spirit(901, 1, false, 14.0, spirit_world.on_ground(Vector2(300.0, 60.0)))
	var walker := spirit_world._enemies[900] as SpiritEnemy
	var flyer := spirit_world._enemies[901] as SpiritEnemy
	var spirit_embedded := false
	frames = 0
	while frames < 3000 and (absf(walker.global_position.x - 1000.0) > 40.0 or absf(flyer.global_position.x - 1000.0) > 40.0):
		await physics_frame
		frames += 1
		for spirit in [walker, flyer]:
			var spirit_query := PhysicsPointQueryParameters2D.new()
			spirit_query.position = (spirit as SpiritEnemy).global_position + Vector2(0.0, -3.0)
			spirit_query.collision_mask = 1
			spirit_embedded = spirit_embedded or not spirit_world.get_world_2d().direct_space_state.intersect_point(spirit_query, 1).is_empty()
	_check(absf(walker.global_position.x - 1000.0) <= 40.0, "a ground spirit walks around obstacles to the cat (%d frames, at %s, cat %s)" % [frames, walker.global_position, spirit_world._player.global_position])
	_check(absf(flyer.global_position.x - 1000.0) <= 40.0 and not spirit_embedded, "a floating spirit flies over the terrain, not through it")
	spirit_world.queue_free()
	forest.queue_free()
	await process_frame


func _test_wave_mode() -> void:
	print("Wave mode")
	var mode := (load("res://scenes/wave/wave_mode.tscn") as PackedScene).instantiate() as WaveMode
	mode.race = RaceCatalog.find(&"tabby")
	mode.profile_path = SCRATCH_PROFILE
	root.add_child(mode)
	await _wait_physics(5)
	_check(mode.build.slot_limit == 2 and mode.phase == WaveMode.Phase.BREAK, "a new run starts with two ability slots and a short break")
	var frames := 0
	while mode.phase == WaveMode.Phase.BREAK and frames < 400:
		await physics_frame
		frames += 1
	_check(mode.wave == 1, "the first wave starts by itself")
	frames = 0
	while _first_enemy(mode) == null and frames < 400:
		await physics_frame
		frames += 1
	_check(_first_enemy(mode) != null, "enemies spawn into the forest")
	var enemy := _first_enemy(mode)
	var health_before := mode._vitals.health
	enemy.global_position = mode.cat.global_position + Vector2(9.0, 0.0)
	await _wait_physics(120)
	_check(mode._vitals.health < health_before, "an enemy next to the cat attacks and hurts it")
	enemy = _first_enemy(mode)
	enemy.health.apply_status({"burn_dps": 4.0, "burn_s": 2.0, "slow": 0.5, "slow_s": 2.0})
	_check(enemy.health.is_burning() and is_equal_approx(enemy.health.speed_factor(), 0.5), "an enemy can burn and be slowed")
	enemy.health.take_hit(5.0, Vector2.ZERO)
	_check(enemy.health.health < enemy.health.max_health, "an enemy loses health when hit")
	var bar := enemy.get_child(enemy.get_child_count() - 1) as EntityBar
	bar._refresh()
	_check(bar != null and bar.visible and is_equal_approx(bar._ratio, enemy.health.health / enemy.health.max_health), "an enemy shows its health bar")
	_check(bar._statuses == [&"burn", &"slow"], "the bar shows the enemy's burn and slow icons")
	var cat_bar := mode.get_node("Cat/HealthBar") as EntityBar
	var cat_wetness := mode.get_node("Cat/Wetness") as CatWetness
	cat_wetness.enter_water()
	cat_bar._refresh()
	_check(cat_bar.visible and cat_bar._statuses == [&"wet"], "the cat shows a health bar and a wet icon")
	cat_wetness.exit_water()
	enemy.health.take_hit(1000.0, Vector2.ZERO)
	bar._refresh()
	_check(not bar.visible, "a defeated enemy's bar disappears")

	mode._add_run_xp(WaveRules.run_xp_needed(1))
	await process_frame
	_check(mode.run_level == 2 and mode._picker.visible and paused, "a run level opens the card picker and pauses the game")
	mode._picker._choose(&"nine_lives")
	await process_frame
	_check(not paused and not mode._picker.visible and mode.build.level_of(&"nine_lives") == 1, "choosing a card resumes the game")
	_check(is_equal_approx(mode._vitals.max_health, 108.0), "the card is applied to the cat (max health %.0f)" % mode._vitals.max_health)

	mode.build.pick(&"lightning")
	mode.caster.refresh_form()
	var target_enemy := _first_enemy(mode)
	target_enemy.global_position = mode.cat.global_position + Vector2(40.0, 0.0)
	var before := target_enemy.health.health
	_check(mode.caster.use_special() and mode.caster.cooldown_left() > 9.0, "the element special starts its cooldown")
	await _wait_physics(int(CastPose.windup_for(&"lightning") * 60.0) + 6) # the zap leaves after the cast pose
	_check(not is_instance_valid(target_enemy) or target_enemy.health.health < before or not target_enemy.health.alive, "lightning damages a nearby enemy")
	_check(not mode.caster.use_special(), "the special cannot be used during its cooldown")
	mode._clear_wave()
	_check(mode.phase == WaveMode.Phase.BREAK and is_equal_approx(mode._prep.left, WavePrep.SECONDS), "a cleared wave gives 20 seconds of preparation")
	var skip_event := InputEventAction.new()
	skip_event.action = &"interact"
	skip_event.pressed = true
	var wave_before := mode.wave
	mode._unhandled_input(skip_event)
	_check(mode.wave == wave_before + 1 and mode.phase == WaveMode.Phase.SPAWNING, "interact skips the preparation and starts the next wave")
	mode._vitals.take_damage(10000.0)
	await process_frame
	_check(mode.phase == WaveMode.Phase.OVER, "the run ends when the cat falls")
	mode.queue_free()
	await process_frame
	_remove_scratch_profile()


func _test_cat_damage() -> void:
	print("Cat vs cat")
	var world := _wildlife_floor()
	var attacker := _spawn_cat(world, 100.0, &"tabby")
	var defender := _spawn_cat(world, 116.0, &"maine_coon")
	await _wait_physics(30)
	var attack := attacker.get_node("Attack") as CatAttack
	var vitals := defender.get_node("Vitals") as CatVitals
	var hurtbox := defender.get_node("Hurtbox") as CatHurtbox
	var kills := [0]
	attack.hit_landed.connect(func(_target: Hittable, killed: bool) -> void: kills[0] += int(killed))
	var deaths := [0]
	vitals.died.connect(func() -> void: deaths[0] += 1)

	attacker.attack_requested = true
	await _wait_physics(16)
	_check(is_equal_approx(vitals.health, 100.0 - 10.0 * 0.85), "a basic attack hurts another cat through its defense (%.2f)" % vitals.health)
	_check(defender.is_knocked_back() or defender.velocity.x > 0.0, "a hit throws the cat back")
	_check(is_equal_approx((attacker.get_node("Vitals") as CatVitals).health, 100.0), "a cat does not hurt itself")
	_check(defender.is_in_group("cats") and hurtbox.is_in_group(Hittable.GROUP), "a cat is attackable")

	hurtbox.make_invulnerable(1.0)
	var before := vitals.health
	_check(not hurtbox.can_be_hit() and not hurtbox.take_hit(50.0, Vector2.ZERO) and vitals.health == before, "an invulnerable cat cannot be hurt")
	await _wait_physics(70)
	_check(hurtbox.can_be_hit(), "invulnerability wears off")

	vitals.health = 5.0
	var xp_before := (attacker.get_node("Vitals") as CatVitals).xp
	_check(attack.land_hit(hurtbox, 50.0), "a lethal hit reports the kill")
	_check(vitals.is_dead() and deaths[0] == 1 and kills[0] == 1, "the victim dies once and the attacker is credited")
	_check((attacker.get_node("Vitals") as CatVitals).xp == xp_before + 30, "killing a cat gives experience")
	_check(not hurtbox.can_be_hit() and not hurtbox.take_hit(10.0, Vector2.ZERO), "a dead cat cannot be hit again")
	vitals.revive()
	_check(not vitals.is_dead() and vitals.health == vitals.max_health, "reviving restores full health")

	var plain := CatVitals.new()
	plain.controller = attacker
	plain.hunger_enabled = false
	world.add_child(plain)
	plain.tick(600.0, 1.0)
	_check(plain.hunger == plain.max_hunger, "hunger can be switched off for modes without survival")
	world.queue_free()
	await process_frame


func _test_bot() -> void:
	print("Training bot")
	seed(12345)
	var world := _wildlife_floor()
	var player := _spawn_cat(world, 160.0, &"tabby")
	var bot_cat := _spawn_cat(world, 100.0, &"siamese")
	var bot := CatBotInput.new()
	bot.controller = bot_cat
	bot_cat.add_child(bot)
	bot.target = player
	await _wait_physics(30)
	var start_gap := absf(player.global_position.x - bot_cat.global_position.x)
	await _wait_physics(60)
	_check(absf(player.global_position.x - bot_cat.global_position.x) < start_gap - 10.0, "the bot walks toward its target")
	await _wait_physics(300)
	_check((player.get_node("Vitals") as CatVitals).health < 100.0, "the bot attacks a target in reach")
	bot.target = null
	await _wait_physics(5)
	_check(is_zero_approx(bot_cat.move_direction), "the bot idles without a target")
	world.queue_free()
	await process_frame


func _test_name_tag() -> void:
	print("Name tag")
	var cat := (load("res://scenes/player/cat.tscn") as PackedScene).instantiate() as CatController
	root.add_child(cat)
	await process_frame
	var tag := cat.get_node("NameTag") as CatNameTag
	_check(not tag.visible, "a cat shows no name until it is given one")
	tag.show_name("Mimi")
	_check(tag.visible and tag.text == "Mimi", "the name is shown on the cat")
	tag.show_name("")
	_check(not tag.visible, "an empty name hides the tag")
	tag.show_name("Mimi", Color(0.62, 0.78, 0.96))
	(cat.get_node("Visual") as Node2D).scale.x = -1.0
	await process_frame
	_check(is_equal_approx(tag.get_global_rect().get_center().x, cat.global_position.x) and tag.get_global_rect().end.y < cat.global_position.y - 20.0, "the name stays centred above the cat when it turns around")
	cat.queue_free()
	await process_frame


func _test_profile() -> void:
	print("Profile")
	_remove_scratch_profile()
	var fresh := PlayerProfile.new()
	_check(fresh.display_name == "Cat" and fresh.level == 1 and fresh.kills == 0 and fresh.pvp_wins == 0 and fresh.infinite_levels_completed == 0, "a new profile starts with defaults")
	var repaired := PlayerProfile.from_dict({"version": 1, "name": 5, "level": -3, "kills": "many", "pvp_wins": 7.9, "xp": 12, "extra": true})
	_check(repaired.display_name == "Cat" and repaired.level == 1 and repaired.kills == 0 and repaired.pvp_wins == 7 and repaired.xp == 12, "loading repairs missing, negative and wrongly typed fields")
	_check(PlayerProfile.from_dict("garbage").display_name == "Cat" and PlayerProfile.from_dict(null).level == 1, "loading something that is not a dictionary gives a fresh profile")
	_check(PlayerProfile.clean_name("   ") == "Cat" and PlayerProfile.clean_name("  Whiskers the Great  ") == "Whiskers the", "names are trimmed, shortened and never empty")

	var profile := PlayerProfile.new()
	for i in 3:
		profile.record_kill()
	profile.record_death()
	profile.record_kill()
	profile.record_kill()
	_check(profile.kills == 5 and profile.best_kill_streak == 3 and profile.current_kill_streak == 2, "kills build a streak that a death resets (best %d)" % profile.best_kill_streak)
	for won in [true, true, false, true]:
		profile.record_pvp_result(won)
	_check(profile.pvp_wins == 3 and profile.best_pvp_win_streak == 2 and profile.current_pvp_win_streak == 1, "PvP wins build a win streak that a loss resets")
	profile.record_infinite_completed()
	profile.record_infinite_completed()
	profile.record_death()
	profile.record_infinite_completed()
	_check(profile.infinite_levels_completed == 3 and profile.best_infinite_streak == 2 and profile.current_infinite_streak == 1, "Infinite completions build a streak that a death resets")
	profile.record_progress(4, 77)
	profile.set_display_name("Mimi")
	profile.inventory.add_item("mouse_meat", 2)
	profile.inventory.add_item("helmet_common")
	profile.inventory.equip("helmet_common")
	profile.inventory.add_item("helmet_common")
	var equipped_stats := profile.inventory.equipped_stats()
	_check(profile.inventory.gear_levels["helmet_common"] == 2 and is_equal_approx(equipped_stats["defense"], 1.15), "duplicate gear upgrades its saved level and equipment stats")
	_check(profile.inventory.consume("mouse_meat") and profile.inventory.item_count("mouse_meat") == 1, "food items can be consumed from inventory")
	var invalid_inventory := PlayerInventory.from_dict({"items": {"missing_item": 400, "bird_meat": -2}, "equipment": {"helmet": "wrong_slot"}, "gear_levels": {"helmet_common": 99}})
	_check(invalid_inventory.items.is_empty() and invalid_inventory.equipment.is_empty() and invalid_inventory.gear_levels["helmet_common"] == PlayerInventory.GEAR_LEVEL_LIMIT, "inventory loading rejects unknown items and clamps saved gear levels")

	var round_trip := PlayerProfile.from_dict(JSON.parse_string(JSON.stringify(profile.to_dict())))
	_check(round_trip.to_dict() == profile.to_dict() and profile.to_dict()["version"] == PlayerProfile.VERSION, "a profile survives a JSON round trip with its version")

	var climber := PlayerProfile.new()
	climber.level = 6
	var siamese := RaceCatalog.find(&"siamese")
	_check(LevelRewards.claimable_levels(climber) == [3, 5, 6] and LevelRewards.skill_slots(climber) == RunCatalog.BASE_SLOTS, "reached reward levels wait to be claimed and give nothing yet")
	_check(not climber.claim_level(8) and not climber.claim_level(4) and climber.claim_level(5) and not climber.claim_level(5), "only reached, unclaimed reward levels can be claimed, once")
	_check(climber.claim_level(6) and LevelRewards.skill_slots(climber) == RunCatalog.BASE_SLOTS + 1, "claiming a skill-slot level adds a slot")
	climber.class_id = &"bengal"
	_check(LevelRewards.is_race_unlocked(climber, siamese) and climber.chosen_race() == RaceCatalog.default_race(), "a claimed class unlocks; a locked remembered class falls back to the default")
	climber.class_id = &"siamese"
	var reloaded := PlayerProfile.from_dict(JSON.parse_string(JSON.stringify(climber.to_dict())))
	_check(reloaded.chosen_race() == siamese and reloaded.claimed_levels == [5, 6], "the chosen class and claimed levels are saved")
	_check(PlayerProfile.from_dict({"class": "dragon", "claimed_levels": ["x", -1, 5, 5]}).to_dict()["class"] == "tabby" and PlayerProfile.from_dict({"claimed_levels": [5, 5]}).claimed_levels == [5], "loading drops unknown classes and bad or duplicate claims")

	_check(ProfileStore.load_profile(SCRATCH_PROFILE).display_name == "Cat", "a missing profile file gives a fresh profile")
	_check(ProfileStore.save_profile(profile, SCRATCH_PROFILE) and not FileAccess.file_exists(SCRATCH_PROFILE + ".tmp"), "saving writes the file and leaves no temporary file")
	var loaded := ProfileStore.load_profile(SCRATCH_PROFILE)
	_check(loaded.to_dict() == profile.to_dict(), "a saved profile loads back unchanged")
	var broken := FileAccess.open(SCRATCH_PROFILE, FileAccess.WRITE)
	broken.store_string("{ this is not json")
	broken.close()
	_check(ProfileStore.load_profile(SCRATCH_PROFILE).level == 1 and FileAccess.file_exists(SCRATCH_PROFILE + ".broken"), "a broken file gives a fresh profile and is kept as .broken")
	_remove_scratch_profile()


func _test_profile_recorder() -> void:
	print("Profile recorder")
	_remove_scratch_profile()
	var world := _wildlife_floor()
	var cat := _spawn_cat(world, 100.0, &"tabby")
	var vitals := cat.get_node("Vitals") as CatVitals
	var attack := cat.get_node("Attack") as CatAttack
	var profile := PlayerProfile.new()
	profile.record_progress(3, 40)
	var recorder := ProfileRecorder.new()
	recorder.store_path = SCRATCH_PROFILE
	world.add_child(recorder)
	recorder.bind(profile, vitals, attack)
	_check(vitals.level == 3 and vitals.xp == 40, "the saved level and experience are restored into the cat")

	var victim := _attack_dummy(world, Vector2(110, 0), 10.0, 10)
	attack.land_hit(victim, 10.0)
	_check(profile.kills == 1 and profile.best_kill_streak == 1 and profile.xp == 50, "a kill is recorded with the experience gained")
	_check(ProfileStore.load_profile(SCRATCH_PROFILE).kills == 1, "a kill is saved right away")
	var survivor := _attack_dummy(world, Vector2(110, 0), 100.0, 10)
	attack.land_hit(survivor, 10.0)
	_check(profile.kills == 1, "a hit that does not kill is not a kill")
	vitals.take_damage(1000.0)
	_check(profile.current_kill_streak == 0 and ProfileStore.load_profile(SCRATCH_PROFILE).best_kill_streak == 1, "dying ends the kill streak but keeps the best one")
	vitals.add_xp(500)
	_check(profile.level > 3, "levelling up updates the profile (level %d)" % profile.level)
	world.queue_free()
	await process_frame
	_check(ProfileStore.load_profile(SCRATCH_PROFILE).level == profile.level, "leaving the mode saves the profile")
	_remove_scratch_profile()


func _test_menus() -> void:
	print("Race, map and profile menus")
	var menu := (load("res://scenes/menus/race_select_menu.tscn") as PackedScene).instantiate() as RaceSelectMenu
	root.add_child(menu)
	await process_frame
	var list := menu.get_node("%RaceList")
	_check(list is HBoxContainer and list.get_child_count() == RaceCatalog.RACES.size(), "the portrait roster lists every race")
	var chosen: Array[CatRace] = []
	menu.race_selected.connect(func(race: CatRace) -> void: chosen.append(race))
	var abilities_box := menu.get_node("%Abilities")
	var showcase := menu.get_node("%Portrait") as AnimatedSprite2D
	var roster_previews_ok := true
	for i in RaceCatalog.RACES.size():
		var sprite := list.get_child(i).find_child("CatSprite", true, false) as AnimatedSprite2D
		roster_previews_ok = roster_previews_ok and sprite.is_playing() \
				and (sprite.sprite_frames.get_frame_texture(&"idle", 0) as AtlasTexture).atlas == RaceCatalog.RACES[i].sheet
	_check(roster_previews_ok, "each roster cat plays its race's gameplay animation")
	var first_sprite := list.get_child(0).find_child("CatSprite", true, false) as AnimatedSprite2D
	await create_timer(1.4).timeout
	_check(first_sprite.animation == &"walk" and first_sprite.position.x > 38.0, "a roster cat walks across its platform")
	var fits := true
	for race in RaceCatalog.RACES:
		menu.select_race(race)
		await process_frame
		var shows_all := (menu.get_node("%NameLabel") as Label).text == race.display_name \
				and (menu.get_node("%ArchetypeLabel") as Label).text == race.archetype \
				and (menu.get_node("%PassiveName") as Label).text == race.passive.display_name \
				and (menu.get_node("%PassiveDescription") as Label).text == race.passive.description \
				and abilities_box.get_child_count() == 4 \
				and showcase.is_playing() \
				and (showcase.sprite_frames.get_frame_texture(&"idle", 0) as AtlasTexture).atlas == race.sheet \
				and (list.get_child(RaceCatalog.RACES.find(race)) as Button).button_pressed
		_check(shows_all, "%s shows its name, role, four abilities and passive" % race.display_name)
		var bars := (menu.get_node("%Stats") as GridContainer).get_children().filter(func(node: Node) -> bool: return node is PixelBar)
		var points := [race.stats.strength, race.stats.dexterity, race.stats.defense, race.stats.speed]
		var bars_ok := bars.size() == 4
		for i in bars.size():
			bars_ok = bars_ok and (bars[i] as PixelBar).text == str(points[i])
		_check(bars_ok, "%s shows its four stats" % race.display_name)
		var needed := (menu.get_node("Margin/Column") as Control).get_combined_minimum_size()
		fits = fits and needed.x <= 464.0 and needed.y <= 258.0
	_check(fits, "the selection screen fits in 480x270 for every race")
	var bengal := RaceCatalog.find(&"bengal")
	(list.get_child(RaceCatalog.RACES.find(bengal)) as Button).grab_focus()
	_check(menu.selected == bengal and chosen.is_empty(), "keyboard focus previews a race without confirming")
	var siamese := RaceCatalog.find(&"siamese")
	(list.get_child(RaceCatalog.RACES.find(siamese)) as Button).pressed.emit()
	_check(menu.selected == siamese and chosen.is_empty(), "pressing a portrait previews the race without confirming")
	(menu.get_node("%ChooseButton") as Button).pressed.emit()
	_check(chosen == [siamese], "Choose confirms the shown race")
	var backs := [0]
	menu.back_requested.connect(func() -> void: backs[0] += 1)
	(menu.get_node("%BackButton") as Button).pressed.emit()
	_check(backs[0] == 1, "Back leaves the selection")
	var ability := RaceCatalog.find(&"maine_coon").ability_for(CatAbility.Slot.DOWN)
	_check(RaceSelectMenu.ability_info(ability) == "75% BLOCK  9.0s", "guard abilities show their block and cooldown (%s)" % RaceSelectMenu.ability_info(ability))
	_check(RaceSelectMenu.ability_info(RaceCatalog.find(&"tabby").ability_for(CatAbility.Slot.NEUTRAL)) == "12 DMG  4.0s", "damage abilities show their damage and cooldown")
	menu.queue_free()

	var maps := (load("res://scenes/menus/map_select_menu.tscn") as PackedScene).instantiate() as MapSelectMenu
	root.add_child(maps)
	await process_frame
	_check(maps.get_node("%Cards").get_child_count() == ArenaCatalog.ARENAS.size() and ArenaCatalog.ARENAS.size() >= 3, "the map menu has a card per map")
	var picked: Array[ArenaInfo] = []
	maps.map_selected.connect(func(arena: ArenaInfo) -> void: picked.append(arena))
	(maps.get_node("%Cards").get_child(1) as Button).pressed.emit()
	_check(picked == [ArenaCatalog.ARENAS[1]], "choosing a card selects that map")
	_check((maps.get_node("Center/Column") as Control).get_combined_minimum_size().x <= 464.0, "the map cards fit the screen width")
	maps.queue_free()

	var profile := PlayerProfile.new()
	profile.record_kill()
	profile.record_pvp_result(true)
	profile.record_progress(2, 30)
	var profile_menu := (load("res://scenes/menus/profile_menu.tscn") as PackedScene).instantiate() as ProfileMenu
	profile_menu.profile = profile
	root.add_child(profile_menu)
	await process_frame
	var rows := ProfileMenu.stat_rows(profile)
	var labels := (profile_menu.get_node("%Stats") as GridContainer).get_children()
	_check(labels.size() == rows.size() * 2 and (labels[1] as Label).text == "2" and (labels[3] as Label).text == "30/150", "the profile screen shows the level and experience")
	var shown := rows.map(func(row: Array) -> String: return row[0])
	_check(shown.has("KILLS") and shown.has("PVP WON") and shown.has("INFINITE LEVELS") and shown.has("BEST KILL STREAK") and shown.has("BEST PVP STREAK") and shown.has("BEST INFINITE STREAK"), "it shows kills, PvP wins, Infinite levels and all three best streaks")
	var renames: Array[String] = []
	profile_menu.name_changed.connect(func(new_name: String) -> void: renames.append(new_name))
	var edit := profile_menu.get_node("%NameEdit") as LineEdit
	_check(edit.text == "Cat" and edit.max_length == PlayerProfile.MAX_NAME_LENGTH, "the name box shows the current, length-limited name")
	edit.text = "  Mimi  "
	edit.text_submitted.emit(edit.text)
	_check(renames == ["Mimi"] and edit.text == "Mimi", "submitting a name sends the cleaned name")
	profile_menu.queue_free()
	await process_frame


func _test_arenas() -> void:
	print("PvP arenas")
	_check(ArenaCatalog.ARENAS.size() >= 3, "there are at least three PvP maps")
	var ids := {}
	for info in ArenaCatalog.ARENAS:
		ids[info.id] = true
		_check(info.display_name != "" and info.description != "" and info.scene != null and info.preview != null, "%s has a name, description, scene and preview" % info.display_name)
		var arena := info.scene.instantiate() as PvpArena
		root.add_child(arena)
		await physics_frame
		await physics_frame
		var spawns := arena.spawn_points()
		var space := arena.get_world_2d().direct_space_state
		var all_on_ground := spawns.size() >= 2
		var inside := true
		for point in spawns:
			inside = inside and arena.blast_zone.has_point(point) and Rect2(0, 0, 480, 270).has_point(point)
			var query := PhysicsRayQueryParameters2D.create(point + Vector2(0, -4), point + Vector2(0, 4), 1)
			all_on_ground = all_on_ground and not space.intersect_ray(query).is_empty()
		_check(spawns.size() >= 2 and inside, "%s has spawn points inside the screen and the blast zone" % info.display_name)
		_check(all_on_ground, "%s spawn points rest on solid ground or a platform" % info.display_name)
		var below := PhysicsRayQueryParameters2D.create(Vector2(240, 330), Vector2(240, 335), 1)
		_check(arena.blast_zone.size.y > 270.0 and arena.blast_zone.end.y > 270.0 and space.intersect_ray(below).is_empty(), "%s has a blast zone around the screen" % info.display_name)
		var platforms := arena.get_node("Platforms")
		var one_way := platforms.get_child_count() > 0
		for collider in platforms.get_children():
			one_way = one_way and (collider as CollisionShape2D).one_way_collision
		_check(one_way, "%s platforms can be jumped through from below" % info.display_name)
		arena.queue_free()
		await process_frame
	_check(ids.size() == ArenaCatalog.ARENAS.size(), "map ids are unique")
	_check(ArenaCatalog.find(&"snowy_peaks") != null and ArenaCatalog.find(&"nope") == null, "the catalog finds maps by id")


func _test_pvp_match() -> void:
	print("PvP match")
	var stats := MatchStats.new([0, 1, 2, 3])
	stats.record_hit(1, 0, 30.0, 1000)
	stats.record_hit(1, 2, 20.0, 500)
	stats.record_hit(1, 3, 10.0, 0)
	stats.record_death(1, 0, 10500)
	_check(stats.totals[0]["kills"] == 1 and stats.totals[2]["assists"] == 1 and stats.totals[3]["assists"] == 0, "assists use the last 10 seconds, including the boundary")
	_check(stats.totals[1]["damage_received"] == 60.0 and stats.totals[0]["damage_dealt"] == 30.0 and stats.totals[1]["deaths"] == 1, "match damage and deaths are recorded per fighter")
	stats.record_death(1, 0, 10501)
	_check(stats.totals[2]["assists"] == 1, "assist contributions clear on death")
	stats.record_hit(1, 2, 5.0, 11000)
	stats.record_death(1, MatchStats.NO_ATTACKER, 11001)
	_check(stats.totals[2]["assists"] == 1, "environmental deaths do not award kills or assists")
	var rules := MatchRules.new([0, 1])
	_check(rules.lives_of(0) == 3 and rules.lives_of(1) == 3 and not rules.is_over() and rules.winner() == MatchRules.NO_WINNER, "every fighter starts with three lives")
	_check(rules.lose_life(0) == 2 and rules.lives_of(1) == 3, "losing a life only affects that fighter")
	rules.lose_life(0)
	_check(not rules.is_out(0) and rules.lose_life(0) == 0 and rules.is_out(0), "a fighter is out at zero lives")
	_check(rules.lose_life(0) == 0 and rules.lives_of(0) == 0, "lives never go below zero")
	_check(rules.is_over() and rules.winner() == 1, "the last fighter with lives wins")
	var draw := MatchRules.new([0, 1], 1)
	draw.lose_life(0)
	draw.lose_life(1)
	_check(draw.is_over() and draw.winner() == MatchRules.NO_WINNER, "nobody left is a draw")
	var run := MatchStats.new([0, 1])
	run.record_kill(1)
	run.record_damage_dealt(1, 12.5)
	run.record_hit(0, MatchStats.NO_ATTACKER, 7.0, 0)
	_check(run.totals[1]["kills"] == 1 and run.totals[1]["damage_dealt"] == 12.5 and run.totals[0]["damage_received"] == 7.0, "run stats count enemy kills and damage without an attacker fighter")
	run.apply_received({0: {"kills": 4, "bogus": 1}, 9: {"kills": 5}, 1: "bad"})
	_check(run.totals[0]["kills"] == 4 and run.totals[1]["kills"] == 1 and not run.totals.has(9), "received run totals only update known fighters and stats")
	for count in range(1, SessionConfig.MAX_PLAYERS + 1):
		var layout := ResultsMenu.layout_for(count)
		var width: float = layout["card_width"] * count + layout["gap"] * (count - 1)
		_check(width <= ResultsMenu.SCREEN_WIDTH - 2.0 * ResultsMenu.SIDE_MARGIN and layout["card_width"] >= 50.0, "results cards for %d players fit side by side" % count)

	_remove_scratch_profile()
	var profile := PlayerProfile.new()
	var pvp := (load("res://scenes/pvp/pvp_match.tscn") as PackedScene).instantiate() as PvpMatch
	pvp.arena_info = ArenaCatalog.ARENAS[0]
	pvp.local_race = RaceCatalog.find(&"tabby")
	pvp.bot_race = RaceCatalog.find(&"siamese")
	pvp.profile = profile
	pvp.profile_path = SCRATCH_PROFILE
	root.add_child(pvp)
	await process_frame
	var local := pvp.fighter_by_id(PvpMatch.LOCAL_ID)
	var bot := pvp.fighter_by_id(PvpMatch.BOT_ID)
	_check(pvp.fighters.size() == 2 and local.is_local and not bot.is_local, "the match has the local cat and a bot")
	_check((local.cat.get_node("Race") as CatRaceState).race == pvp.local_race and (bot.cat.get_node("Race") as CatRaceState).race == pvp.bot_race, "each fighter plays its race")
	var local_tag := local.cat.get_node("NameTag") as CatNameTag
	var bot_tag := bot.cat.get_node("NameTag") as CatNameTag
	_check(local_tag.visible and local_tag.text == profile.display_name and bot_tag.visible and bot_tag.text == "Bot", "each fighter has its name above it")
	_check(not local.in_play and local.cat.process_mode == Node.PROCESS_MODE_DISABLED and not local.hurtbox.can_be_hit(), "cats start hanging from their balloons, out of play")
	var carriers := pvp.get_children().filter(func(node: Node) -> bool: return node is RespawnCarrier)
	_check(carriers.size() == 2, "each cat has a balloon carrier")
	for node in pvp.get_children():
		if node is CatBotInput:
			node.target = null
	(bot.cat.get_children().filter(func(node: Node) -> bool: return node is CatBotInput)[0] as CatBotInput).target = null
	var frames := 0
	while not (local.in_play and bot.in_play) and frames < 600:
		await physics_frame
		frames += 1
	_check(local.in_play and bot.in_play, "the balloons release both cats (%d frames)" % frames)
	_check(local.hurtbox.is_invulnerable() and local.hurtbox.alive and local.cat.process_mode != Node.PROCESS_MODE_DISABLED, "a released cat is playable and briefly protected")
	var carriers_left := pvp.get_children().filter(func(node: Node) -> bool: return node is RespawnCarrier and not node.is_queued_for_deletion())
	await _wait_physics(150)
	carriers_left = pvp.get_children().filter(func(node: Node) -> bool: return node is RespawnCarrier)
	_check(carriers_left.is_empty(), "the balloons float away after the release")
	_check(local.cat.is_on_floor() and bot.cat.is_on_floor(), "the cats landed on the stage")
	_check(not local.hurtbox.is_invulnerable(), "the spawn protection ends")

	# Losing a life by health.
	bot.vitals.take_damage(1000.0)
	_check(pvp.rules.lives_of(PvpMatch.BOT_ID) == 2 and not bot.in_play and not bot.cat.visible, "a cat that runs out of health loses a life and leaves the stage")
	_check(not bot_tag.is_visible_in_tree(), "its name leaves the stage with it")
	await _wait_physics(int(PvpMatch.RESPAWN_DELAY * 60.0) + 10)
	var respawning := pvp.get_children().filter(func(node: Node) -> bool: return node is RespawnCarrier)
	_check(respawning.size() == 1 and bot.cat.visible, "it comes back on a balloon after a short delay")
	frames = 0
	while not bot.in_play and frames < 600:
		await physics_frame
		frames += 1
	_check(bot.in_play and bot.vitals.health == bot.vitals.max_health and bot.hurtbox.is_invulnerable(), "the respawned cat has full health and spawn protection")

	# Losing a life by leaving the arena.
	await _wait_physics(150)
	local.cat.global_position = Vector2(-500.0, 100.0)
	await _wait_physics(2)
	_check(pvp.rules.lives_of(PvpMatch.LOCAL_ID) == 2 and not local.in_play, "leaving the blast zone costs a life")
	_check(profile.current_kill_streak == 0, "the local cat's death is reported to the profile")

	# Finish the match: the bot loses its remaining lives.
	var finished := [false]
	var winner_was_local := [false]
	pvp.match_finished.connect(func(local_won: bool) -> void:
		finished[0] = true
		winner_was_local[0] = local_won)
	var exits := [0]
	pvp.exit_requested.connect(func() -> void: exits[0] += 1)
	var received_results := [false]
	pvp.results_ready.connect(func(_stats: MatchStats, _winner: int) -> void: received_results[0] = true)
	frames = 0
	while not pvp.finished and frames < 2000:
		if bot.in_play:
			bot.hurtbox.make_invulnerable(0.0)
			(local.cat.get_node("Attack") as CatAttack).land_hit(bot.hurtbox, 1000.0)
		await physics_frame
		frames += 1
	_check(pvp.finished and finished[0] and winner_was_local[0], "the match ends when one cat has no lives left (%d frames)" % frames)
	_check(pvp.rules.winner() == PvpMatch.LOCAL_ID and pvp.rules.lives_of(PvpMatch.BOT_ID) == 0, "the last cat with lives wins")
	_check(_find_label(pvp, "VICTORY!"), "the result is announced")
	_check(profile.pvp_wins == 1 and profile.best_pvp_win_streak == 1 and ProfileStore.load_profile(SCRATCH_PROFILE).pvp_wins == 1, "a won match is recorded in the saved profile")
	await process_frame
	_check(received_results[0] and exits[0] == 0, "the match emits results rather than automatically returning to the hub")
	_check(pvp.stats.totals[PvpMatch.LOCAL_ID]["kills"] == 2 and is_equal_approx(pvp.stats.totals[PvpMatch.LOCAL_ID]["damage_dealt"], 200.0), "lethal hits count actual health lost, including the final hit")
	pvp.queue_free()
	await process_frame
	_remove_scratch_profile()


func _test_multiplayer() -> void:
	print("Multiplayer")
	# Hit validation: the host caps what a client can claim.
	var tabby := RaceCatalog.find(&"tabby")
	var cap := NetHitRules.max_damage(tabby)
	_check(cap >= DamageRules.BASIC_ATTACK_DAMAGE and cap < 100.0, "a race's damage cap is above a basic hit but far below a kill (%.1f)" % cap)
	_check(NetHitRules.is_plausible(tabby, 10.0, 30.0, 1000), "an ordinary hit is accepted")
	_check(not NetHitRules.is_plausible(tabby, 500.0, 30.0, 1000), "a hit above the cap is refused")
	_check(not NetHitRules.is_plausible(tabby, 10.0, NetHitRules.MAX_REACH + 1.0, 1000), "a hit from across the map is refused")
	_check(not NetHitRules.is_plausible(tabby, 10.0, 30.0, 5), "a hit repeated within milliseconds is refused")
	_check(not NetHitRules.is_plausible(tabby, NAN, 30.0, 1000) and not NetHitRules.is_plausible(tabby, -5.0, 30.0, 1000), "nonsense damage is refused")

	var rules := MatchRules.new([1, 2, 3])
	rules.eliminate(2)
	_check(rules.is_out(2) and not rules.is_over() and rules.lives_of(1) == 3, "a player who left is out of the match")
	rules.eliminate(3)
	_check(rules.is_over() and rules.winner() == 1, "the last player in the party wins")

	# LAN announcements: only well-formed ones from a compatible build are listed.
	var good := JSON.stringify({"game": "catgame", "version": SessionConfig.PROTOCOL_VERSION, "name": "Mimi's party", "mode": "pvp", "players": 2, "max": 4, "port": 24500})
	var parsed := LanListener.parse_announcement(good, "192.168.1.5")
	_check(parsed.get("address") == "192.168.1.5" and parsed.get("max") == 4 and parsed.get("mode") == &"pvp", "a party announcement is understood")
	_check(LanListener.parse_announcement("not json", "1.2.3.4").is_empty(), "garbage is ignored")
	_check(LanListener.parse_announcement(good.replace("catgame", "other"), "1.2.3.4").is_empty(), "other programs' packets are ignored")
	_check(LanListener.parse_announcement(good.replace("\"version\":%d" % SessionConfig.PROTOCOL_VERSION, "\"version\":99"), "1.2.3.4").is_empty(), "a different protocol version is ignored")
	_check(LanListener.parse_announcement(good.replace("\"max\":4", "\"max\":99"), "1.2.3.4").is_empty(), "an oversized party is ignored")
	_check(LanListener.parse_announcement(good.replace("24500", "70000"), "1.2.3.4").is_empty(), "an invalid port is ignored")

	var listener := LanListener.new()
	root.add_child(listener)
	var beacon := LanBeacon.new()
	root.add_child(beacon)
	if listener.start() == OK:
		beacon.start(JSON.parse_string(good))
		var waited := 0
		while listener.parties().is_empty() and waited < 240:
			await process_frame
			waited += 1
		if listener.parties().is_empty():
			print("  skip discovery round trip (no broadcast route on this machine)")
		else:
			_check(listener.parties()[0]["name"] == "Mimi's party" and listener.parties()[0]["address"] != "", "a broadcast party is found with its host's address")
	listener.queue_free()
	beacon.queue_free()
	await process_frame

	# Lobby rules of the host.
	var session := NetSession.new()
	session.name = "NetSession"
	root.add_child(session)
	_check(session.host(&"pvp", 20, "  A very long player name here  ", 24621) == OK, "a party can be hosted")
	_check(session.max_players == SessionConfig.MAX_PLAYERS and session.is_host() and session.local_id() == NetSession.HOST_ID, "the lobby size is capped at the maximum")
	_check(str(session.players[NetSession.HOST_ID]["name"]).length() <= NetSession.MAX_NAME_LENGTH, "player names are limited")
	_check(not session.begin_picking(), "a party cannot start alone")
	session.players[2] = {"name": "Guest", "race": ""}
	session.set_friendly_fire(true)
	_check(session.friendly_fire, "the host toggles friendly fire in the lobby")
	_check(session.begin_picking() and session.phase == NetSession.Phase.PICKING, "the host can start picking with two players")
	session.set_friendly_fire(false)
	_check(session.friendly_fire, "friendly fire is locked once picking starts")
	_check(not session.start_game(), "the game cannot start before everyone picked")
	session.choose_race(&"nonexistent")
	_check(not session.all_picked(), "an unknown race is not accepted")
	session.choose_race(&"tabby")
	session.players[2]["race"] = "siamese"
	_check(session.all_picked() and session.race_of(2) == RaceCatalog.find(&"siamese"), "everyone picked")
	var starts := [0]
	session.game_starting.connect(func(_config: Dictionary) -> void: starts[0] += 1)
	_check(session.start_game({"arena": "forest_glade"}) and starts[0] == 1 and session.phase == NetSession.Phase.PLAYING, "the host starts the game")
	_check(not session.begin_picking(), "a started game cannot be restarted")
	session.leave()
	_check(not session.is_active() and session.players.is_empty(), "leaving ends the session")
	session.queue_free()

	# Screens.
	var party_menu := (load("res://scenes/menus/party_menu.tscn") as PackedScene).instantiate() as PartyMenu
	party_menu.mode = GameModeMenu.MODE_PVP
	party_menu.mode_title = "PvP"
	root.add_child(party_menu)
	await process_frame
	var requested := []
	party_menu.host_requested.connect(func(size: int) -> void: requested.append(size))
	party_menu.solo_requested.connect(func() -> void: requested.append("solo"))
	var panel := party_menu.get_child(1).get_child(0) as Control
	_check(panel.get_combined_minimum_size().x <= 480.0 and panel.get_combined_minimum_size().y <= 270.0, "the party menu fits the internal viewport (%s)" % panel.get_combined_minimum_size())
	var host_button := _find_button(party_menu, "Host a party")
	host_button.pressed.emit()
	_find_button(party_menu, "Play solo").pressed.emit()
	_check(requested == [PartyMenu.DEFAULT_LOBBY_SIZE, "solo"], "the party menu forwards hosting (with the player limit) and solo play")
	party_menu.queue_free()

	var lobby_session := NetSession.new()
	lobby_session.name = "LobbyTestSession"
	root.add_child(lobby_session)
	lobby_session.host(GameModeMenu.MODE_INFINITE, 8, "Host", 24622)
	for id in range(2, 9):
		lobby_session.players[id] = {"name": "Player%d" % id, "race": "bengal"}
	var lobby := (load("res://scenes/menus/lobby_menu.tscn") as PackedScene).instantiate() as LobbyMenu
	lobby.session = lobby_session
	lobby.mode_title = "Infinite"
	root.add_child(lobby)
	await process_frame
	var lobby_panel := lobby.get_child(1).get_child(0) as Control
	_check(lobby_panel.get_combined_minimum_size().y <= 270.0, "a full lobby fits the internal viewport (%s)" % lobby_panel.get_combined_minimum_size())
	_check(_find_label(lobby, "Host (you) *") and _find_label(lobby, "Player8") and _find_label(lobby, "Bengal"), "the lobby lists every player and their cat")
	_check(_find_button(lobby, "Start").visible and not _find_button(lobby, "Start").disabled, "the host can start a lobby with enough players")
	lobby.queue_free()
	lobby_session.leave()
	lobby_session.queue_free()
	await process_frame

	# A client's view of another player's cat: hits are forwarded, not applied.
	var world := _wildlife_floor()
	var attacker := _spawn_cat(world, 100.0, &"tabby")
	var victim := _spawn_cat(world, 116.0, &"tabby")
	await _wait_physics(30)
	var victim_hurtbox := victim.get_node("Hurtbox") as CatHurtbox
	var forwarded := []
	victim_hurtbox.forward_hits = true
	victim_hurtbox.hit_forwarded.connect(func(damage: float, _position: Vector2, _attacker: Node) -> void: forwarded.append(damage))
	(attacker.get_node("Attack") as CatAttack).land_hit(victim_hurtbox, 10.0)
	_check(forwarded == [10.0] and (victim.get_node("Vitals") as CatVitals).health == 100.0, "a hit on another player's cat is sent to the host, not applied locally")
	victim_hurtbox.forward_hits = false
	var resolved := []
	victim_hurtbox.hit_resolved.connect(func(damage: float, impulse: Vector2, killed: bool) -> void: resolved.append([damage, impulse, killed]))
	(attacker.get_node("Attack") as CatAttack).land_hit(victim_hurtbox, 10.0)
	_check(resolved.size() == 1 and resolved[0][0] == 10.0 and resolved[0][1].x > 0.0 and not resolved[0][2], "the host's resolved hit carries damage and knockback for the other players")
	(victim.get_node("Vitals") as CatVitals).mirror_health(40.0)
	_check((victim.get_node("Vitals") as CatVitals).health == 40.0 and not (victim.get_node("Vitals") as CatVitals).is_dead(), "a client mirrors the host's health without dying on its own")
	(victim.get_node("Vitals") as CatVitals).mirror_health(0.0)
	_check(not (victim.get_node("Vitals") as CatVitals).is_dead(), "only the host decides a death")
	world.queue_free()
	await process_frame


func _find_button(node: Node, text: String) -> Button:
	for child in node.find_children("*", "Button", true, false):
		if (child as Button).text == text:
			return child as Button
	return null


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
