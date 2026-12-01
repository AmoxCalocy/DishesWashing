extends "res://Tools/verify_sponge_wetting.gd"
## Step 23: godot --headless --path . --script Tools/verify_held_sprayer.gd
## Graphics: godot --path . --script Tools/verify_held_sprayer.gd -- --capture

const WorldTools = preload("res://Scripts/Tools/world_cleaning_tools.gd")

func open_supply() -> void:
	await aim_switch()
	tap(&"game_interact")
	await ticks()
	check(faucet().state.faucet_is_on, "The actual faucet switch must supply held-water tests.")

func capture_spray(name: String) -> void:
	if DisplayServer.get_name() == "headless" or not OS.get_cmdline_user_args().has("--capture"):
		return
	await ticks()
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png("res://Temp/step23-" + name + ".png") == OK, "A held spray preview must save.")

func check_held_flow() -> void:
	var source: FaucetWater = water()
	var tools: WorldTools = game.get_node("WorldCleaningTools") as WorldTools
	check(source.flow_mode == FaucetWater.FlowMode.HELD and source.flowing and source.stream.visible and source.impact.visible, "An open, actively used, valid held sprayer must draw its water and impact.")
	check(source.stream_start.distance_to(source.nozzle.global_position) < 0.00001 and source.stream_end.distance_to(carry.contact_point) < 0.00001, "The single stream must join the original actual nozzle to the same current contact point.")
	check(source.nozzle.global_basis.y.normalized().dot((source.stream_end - source.stream_start).normalized()) > 0.999, "The original nozzle must aim down the actual water segment.")
	check(source.target_area.collision_layer == 0, "Held water must not be a docked sponge-wetting target.")
	check(tools.hose_clear and tools.hose_length <= WorldTools.MAX_HOSE_LENGTH + 0.0001, "Allowed spraying poses must retain a clear finite hose route.")
	check_sprayer_hose(source.sprayer)
	# Independently probe the rendered segments against dish triangles.
	for index in range(1, tools.hose_points.size()):
		var query := PhysicsRayQueryParameters3D.create(tools.hose_points[index - 1], tools.hose_points[index], MeshSurfaceCollision.DISH_LAYER)
		query.hit_back_faces = true
		check(camera.get_world_3d().direct_space_state.intersect_ray(query).is_empty(), "A visible allowed hose segment must not pass through a real dish triangle.")

func check_spray_pixels(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var visible: PackedColorArray = water_pixels(root.get_texture().get_image())
	water().visible = false
	await RenderingServer.frame_post_draw
	var hidden: PackedColorArray = water_pixels(root.get_texture().get_image())
	water().visible = true
	var difference: float = pixel_difference(visible, hidden)
	check(difference > 0.003, "Held water must be visible in native rendered pixels rather than hidden behind the sprayer.")
	print("HELD_WATER_PIXELS: ", name, " difference=", difference)

func verify_cases() -> void:
	for name in ["TrayPlate02", "TrayMug01"]:
		for first in [false, true]:
			await load_game()
			await open_supply()
			var dish := game.get_node("PlayableDishes/" + name) as DishBody
			var sprayer: CleaningTool = water().sprayer
			if not first:
				await aim(game.get_node("PlayableDishes/TrayPlate01") as Node3D)
				tap(&"game_interact")
				await ticks()
			await aim(sprayer)
			tap(&"game_interact")
			await ticks()
			if not first:
				await pose_at(Vector3(0, 0.03, 1.2), 180, 0)
				tap(&"game_drop")
				await ticks(8)
			await stand(Vector3(0, 0.03, 0.8))
			await aim(dish)
			button(MOUSE_BUTTON_LEFT, true)
			await ticks(5)
			print("SPRAY_CASE: world ", name, " first=", first, " contact=", carry.contact_active, " mode=", water().flow_mode, " hose=", (game.get_node("WorldCleaningTools") as WorldTools).hose_clear)
			check_held_flow()
			if first:
				await check_spray_pixels("world-" + dish.dish_type)
			await capture_spray("world-%s-%s" % [dish.dish_type, first])
			tap(&"game_interact")
			await ticks()
			check(carry.held_dish == dish and carry.held_tool() == sprayer and not water().flowing, "E during use must preserve the two originals and stop old spray.")
			button(MOUSE_BUTTON_LEFT, false)
			await pose_at(Vector3(0, 0.03, 0.9), 0, -15)
			tap(&"game_toggle_close")
			await wait_transition()
			check(router.hand_mode == GameInput.HandMode.CLOSE_UP, "Held spray must preserve normal F entry.")
			var cursor: Vector2 = camera.unproject_position(dish.global_position) + Vector2(12, -8)
			motion(cursor)
			button(MOUSE_BUTTON_LEFT, true)
			motion(cursor + Vector2(0.1, 0), Vector2(0.1, 0))
			await ticks(5)
			print("SPRAY_CASE: close ", name, " first=", first, " contact=", carry.contact_active, " mode=", water().flow_mode, " hose=", (game.get_node("WorldCleaningTools") as WorldTools).hose_clear)
			check_held_flow()
			if not first:
				await check_spray_pixels("close-" + dish.dish_type)
			check(water().stream.layers == ImmersionFocus.FOREGROUND_LAYER and water().impact.layers == ImmersionFocus.FOREGROUND_LAYER, "Immersive held water and impact must join the original sharp held composition.")
			await capture_spray("close-%s-%s" % [dish.dish_type, first])
			button(MOUSE_BUTTON_LEFT, false)
			await ticks()
			check(not water().flowing, "Left release must stop held water.")
			drag(MOUSE_BUTTON_MIDDLE, Vector2(PI / 0.01, 0))
			await ticks()
			cursor = camera.unproject_position(dish.global_position) + Vector2(12, -8)
			motion(cursor)
			button(MOUSE_BUTTON_LEFT, true)
			await ticks(5)
			check_held_flow()
			await capture_spray("close-back-%s-%s" % [dish.dish_type, first])
			button(MOUSE_BUTTON_LEFT, false)
			print("HELD_SPRAYER_CASE_OK: ", name, " first=", first)

func verify() -> void:
	await verify_cases()
	await verify_ordinary_two_hands()
	await verify_supply_and_range()
	await verify_occlusion_and_interruptions()
	await verify_pause_spray()
	game.free()
	if failures == 0:
		print("HELD_SPRAYER_OK")
	quit(0 if failures == 0 else 1)

func prepare_world_spray() -> DishBody:
	await load_game()
	await open_supply()
	await aim(water().sprayer)
	tap(&"game_interact")
	await ticks()
	var dish := game.get_node("PlayableDishes/TrayPlate01") as DishBody
	await aim(dish)
	return dish

func verify_ordinary_two_hands() -> void:
	await load_game()
	await open_supply()
	var held := game.get_node("PlayableDishes/TrayPlate01") as DishBody
	var placed := game.get_node("PlayableDishes/TrayMug01") as DishBody
	await aim(held)
	tap(&"game_interact")
	await ticks()
	await aim(water().sprayer)
	tap(&"game_interact")
	await ticks()
	await aim(placed)
	button(MOUSE_BUTTON_LEFT, true)
	await ticks(5)
	check_held_flow()
	check(carry.hands[0].node == held and carry.hands[1].node == water().sprayer and carry.contact_dish == placed and registry.find_occupied_slot(placed.instance_id) != null, "Ordinary spray with a held dish must operate the separate placed recipient and preserve both hand assignments and target occupancy.")
	await capture_spray("world-two-hands")
	button(MOUSE_BUTTON_LEFT, false)

func verify_supply_and_range() -> void:
	var dish: DishBody = await prepare_world_spray()
	await aim_switch()
	tap(&"game_interact")
	await aim(dish)
	var feedback: Array[String] = []
	carry.message_requested.connect(func(message: String) -> void: feedback.append(message))
	button(MOUSE_BUTTON_LEFT, true)
	await ticks(15)
	check(not water().flowing and feedback.count("请先开启水龙头") == 1, "Closed supply must never spray and must explain the reason once per held attempt.")
	button(MOUSE_BUTTON_LEFT, false)
	await open_supply()
	await aim(dish)
	button(MOUSE_BUTTON_LEFT, true)
	await ticks(5)
	check_held_flow()
	button(MOUSE_BUTTON_LEFT, false)
	await stand(Vector3(0, 0.03, 2.0))
	await aim(dish)
	var player_pose: Transform3D = player.global_transform
	button(MOUSE_BUTTON_LEFT, true)
	await ticks(8)
	check(not water().flowing and faucet().state.faucet_is_on and feedback.has("请靠近水槽使用喷头"), "Out-of-range use must stop water, explain the range and preserve supply.")
	check(player.global_transform.is_equal_approx(player_pose), "Supply/range checks must not reposition the player.")
	button(MOUSE_BUTTON_LEFT, false)
	await stand(Vector3(0, 0.03, 5.0))
	await ticks(5)
	var tools := game.get_node("WorldCleaningTools") as WorldTools
	check(tools.hose_length <= WorldTools.MAX_HOSE_LENGTH + 0.0001, "Walking far away must not stretch the actual visual hose indefinitely.")
	check_sprayer_hose(water().sprayer)
	await capture_spray("out-of-range")
	var stopped_amount: float = carry.get_dish_state(dish).get_cleanliness()
	await ticks(5)
	check(carry.get_dish_state(dish).get_cleanliness() == stopped_amount, "Out-of-range inactive water must never advance washing.")

func verify_occlusion_and_interruptions() -> void:
	var dish: DishBody = await prepare_world_spray()
	button(MOUSE_BUTTON_LEFT, true)
	await ticks(5)
	check_held_flow()
	# Keep the old contact intention/point deliberately stale while inserting a
	# real solid into only the nozzle path. Water must perform its own requery.
	carry.set_physics_process(false)
	var barrier := StaticBody3D.new()
	barrier.collision_layer = MeshSurfaceCollision.ENVIRONMENT_LAYER
	barrier.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.018, 0.018, 0.018)
	shape.shape = box
	barrier.add_child(shape)
	game.add_child(barrier)
	barrier.global_position = water().stream_start.lerp(water().stream_end, 0.5)
	await ticks(4)
	check(not water().flowing and carry.contact_active, "A solid in the actual nozzle path must block water despite a stale valid contact flag.")
	barrier.free()
	carry.set_physics_process(true)
	await ticks(5)
	check_held_flow()
	camera.look_at(Vector3(0, 2, -2))
	await ticks()
	check(not water().flowing, "A held left button must stop spraying immediately when the current surface is lost.")
	await aim(dish)
	await ticks(5)
	check_held_flow()
	button(MOUSE_BUTTON_LEFT, false)
	tap(&"game_interact")
	await ticks()
	await pose_at(Vector3(0, 0.03, 0.9), 0, -15)
	tap(&"game_toggle_close")
	check(not water().flowing, "F transition must stop old held water.")
	await wait_transition()
	var cursor: Vector2 = camera.unproject_position(dish.global_position) + Vector2(12, -8)
	motion(cursor)
	button(MOUSE_BUTTON_LEFT, true)
	await ticks(4)
	check_held_flow()
	button(MOUSE_BUTTON_RIGHT, true)
	button(MOUSE_BUTTON_RIGHT, false)
	await ticks(2)
	check_held_flow()
	button(MOUSE_BUTTON_MIDDLE, true)
	check(not water().flowing, "Middle rotation must stop held water synchronously.")
	button(MOUSE_BUTTON_MIDDLE, false)
	button(MOUSE_BUTTON_LEFT, false)
	for rotation: StringName in [&"game_return", &"game_interact"]:
		motion(cursor)
		button(MOUSE_BUTTON_LEFT, true)
		await ticks(4)
		check_held_flow()
		action(rotation, true)
		check(not water().flowing, "Immersive Q/E rotation must stop old held spray.")
		action(rotation, false)
		button(MOUSE_BUTTON_LEFT, false)
	tap(&"game_toggle_close")
	await wait_transition()
	check(water().stream.layers == 1 and water().impact.layers == 1, "Exiting F must restore water's original render layers.")
	await pose_at(Vector3(0, 0.03, 0.8), 0, -15)
	tap(&"game_interact")
	await ticks()
	check(water().is_docked() and water().flow_mode == FaucetWater.FlowMode.DOCKED and faucet().state.faucet_is_on, "Returning the same head must restore the one fixed stream according to the same switch.")
	await capture_spray("returned-docked")

func verify_pause_spray() -> void:
	for close in [false, true]:
		for focus_loss in [false, true]:
			var dish: DishBody = await prepare_world_spray()
			if close:
				tap(&"game_interact")
				await ticks()
				await pose_at(Vector3(0, 0.03, 0.9), 0, -15)
				tap(&"game_toggle_close")
				await wait_transition()
				motion(camera.unproject_position(dish.global_position) + Vector2(12, -8))
			button(MOUSE_BUTTON_LEFT, true)
			await ticks(5)
			check_held_flow()
			var phase: float = water().flow_time
			var pose: Transform3D = water().stream.global_transform
			await open_pause(focus_loss)
			await ticks(10)
			check(water().flow_mode == FaucetWater.FlowMode.HELD and water().flow_time == phase and water().stream.global_transform.is_equal_approx(pose), "Pause must freeze the held stream and animation in place while retaining its supply.")
			check_sprayer_hose(water().sprayer)
			await capture_spray("paused-%s-%s" % [close, focus_loss])
			await resume(true)
			await ticks()
			check(not water().flowing and faucet().state.faucet_is_on, "Resume must retain supply but never replay the old held use.")
			button(MOUSE_BUTTON_LEFT, false)
