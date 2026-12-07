extends "res://Tools/verify_held_sprayer.gd"
## Step 26: actual input, supply, first-surface contact and authoritative dirt.
## godot --headless --path . --script Tools/verify_spray_cleaning.gd
## godot --path . --script Tools/verify_spray_cleaning.gd -- --capture

const SprayHUD = preload("res://Tools/hud_progress_probe.gd")

func surface_sample(dish: DishBody, region: StainRegionConfig) -> Vector3:
	var faces: PackedVector3Array = dish.stains.surface_faces[region.region_id]
	var closest: float = INF
	var sample: Vector3
	for index in range(0, faces.size(), 3):
		var point: Vector3 = (faces[index] + faces[index + 1] + faces[index + 2]) / 3.0
		if point.distance_squared_to(region.surface_position) < closest:
			closest = point.distance_squared_to(region.surface_position)
			sample = point
	return dish.to_global(sample)

func amounts() -> Dictionary:
	var result: Dictionary = {}
	for id: StringName in carry.dish_states:
		var regions: Dictionary = {}
		for region: StainRegionState in carry.dish_states[id].stain_regions.values():
			regions[region.region_id] = region.remaining_amount
		result[id] = regions
	return result

func unchanged(before: Dictionary, dish: DishBody = null, region_id: StringName = &"") -> void:
	for id: StringName in before:
		for key: StringName in before[id]:
			if dish != null and id == dish.instance_id and key == region_id:
				continue
			check(carry.dish_states[id].stain_regions[key].remaining_amount == before[id][key], "Only the actually sprayed residue region may change: %s/%s" % [id, key])

func prepare_cleaning(name: String, close: bool, right: bool = false) -> DishBody:
	await load_game()
	await open_supply()
	var dish := game.get_node("PlayableDishes/" + name) as DishBody
	if right:
		await aim(dish if close else game.get_node("PlayableDishes/TrayPlate02") as Node3D)
		tap(&"game_interact")
		await ticks()
	await aim(water().sprayer)
	tap(&"game_interact")
	await ticks()
	if close:
		if not right:
			await aim(dish)
			tap(&"game_interact")
			await ticks()
		await pose_at(Vector3(0, 0.03, 0.9), 0, -15)
		tap(&"game_toggle_close")
		await wait_transition()
	else:
		await stand(Vector3(0, 0.03, 0.8))
	check(carry.held_tool() == water().sprayer and carry.hands[1 if right else 0].node == water().sprayer, "Cleaning must use the original sprayer in the intended stable hand.")
	return dish

func point_at_region(dish: DishBody, region: StainRegionConfig) -> Vector2:
	button(MOUSE_BUTTON_LEFT, false)
	var point: Vector3 = surface_sample(dish, region)
	var cursor: Vector2
	if router.hand_mode == GameInput.HandMode.CLOSE_UP:
		cursor = camera.unproject_position(point)
		motion(cursor)
	else:
		camera.look_at(point)
		cursor = root.get_visible_rect().size * 0.5
	await ticks()
	return cursor

func start_spray(dish: DishBody, region: StainRegionConfig) -> void:
	var cursor: Vector2 = await point_at_region(dish, region)
	button(MOUSE_BUTTON_LEFT, true)
	if router.hand_mode == GameInput.HandMode.CLOSE_UP:
		motion(cursor + Vector2(0.01, 0), Vector2(0.01, 0))
	await ticks(1)
	check_held_flow()
	check(carry.contact_dish == dish and carry.contact_region == region, "Actual water must land on this exact first-hit stain region: " + str(region.region_id))

func stop_spray() -> void:
	button(MOUSE_BUTTON_LEFT, false)
	if router.hand_mode == GameInput.HandMode.CLOSE_UP:
		motion(Vector2(50, 50))
	await ticks()

func capture_cleaning(name: String) -> void:
	if DisplayServer.get_name() == "headless" or not OS.get_cmdline_user_args().has("--capture"):
		return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png("res://Temp/step26-" + name + ".png") == OK, "A real cleaning preview must save.")

func check_visual(dish: DishBody, region: StainRegionConfig) -> void:
	var progress: StainRegionState = carry.get_dish_state(dish).stain_regions[region.region_id]
	var ratio: float = float((dish.stains.patches[region.region_id].material_override as ShaderMaterial).get_shader_parameter("remaining_fraction"))
	check(is_equal_approx(ratio, progress.remaining_amount / progress.initial_amount), "The same physics frame's dirt amount must drive original patch opacity.")
	var card: Node = SprayHUD.status_card(game, dish)
	check(card != null and is_equal_approx(card.clean_bar.value, carry.get_dish_state(dish).get_cleanliness() * 100.0), "HUD must display the same authoritative cleanliness after actual washing.")

func wait_amount(dish: DishBody, region: StainRegionConfig, limit: float) -> void:
	var progress: StainRegionState = carry.get_dish_state(dish).stain_regions[region.region_id]
	var budget: int = ceili(region.initial_amount / float(game.get_node("DishWashing").get("spray_residue_per_second")) * Engine.physics_ticks_per_second) + 120
	while progress.remaining_amount > limit and budget > 0:
		await ticks(1)
		budget -= 1
		if water().flow_mode != FaucetWater.FlowMode.HELD or carry.contact_region != region:
			check(false, "Valid cleaning contact was lost: " + str(region.region_id))
			return
	check(progress.remaining_amount <= limit, "Valid continuous water must reach the requested remaining amount.")

func local_pixels(dish: DishBody, region: StainRegionConfig) -> PackedColorArray:
	var result := PackedColorArray()
	if DisplayServer.get_name() == "headless":
		return result
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	var point: Vector2 = camera.unproject_position(surface_sample(dish, region)) * Vector2(image.get_size()) / root.get_visible_rect().size
	for x in range(-1, 2):
		for y in range(-1, 2):
			result.append(image.get_pixel(clampi(roundi(point.x) + x, 0, image.get_width() - 1), clampi(roundi(point.y) + y, 0, image.get_height() - 1)))
	return result

func rgb_difference(a: PackedColorArray, b: PackedColorArray) -> float:
	var total: float = 0.0
	for index in a.size():
		total += absf(a[index].r - b[index].r) + absf(a[index].g - b[index].g) + absf(a[index].b - b[index].b)
	return total / float(a.size())

func verify_regions() -> void:
	for name in ["TrayPlate01", "TrayMug01"]:
		var dish: DishBody = await prepare_cleaning(name, true)
		var state: DishState = carry.get_dish_state(dish)
		var flipped: bool = false
		for region: StainRegionConfig in dish.stain_config.stain_regions:
			if region.surface_id == &"back" and not flipped:
				drag(MOUSE_BUTTON_MIDDLE, Vector2(PI / 0.01, 0))
				await ticks()
				flipped = true
			await point_at_region(dish, region)
			motion(Vector2(50, 50))
			await ticks()
			var before: Dictionary = amounts()
			var initial_pixels: PackedColorArray = await local_pixels(dish, region)
			var preview: bool = region.region_id in [&"front_food_01", &"back_food_01", &"inside_bottom_food"]
			if preview:
				await capture_cleaning(str(region.region_id) + "-before")
			await start_spray(dish, region)
			if region.stain_type == StainRegionConfig.Kind.OIL:
				await ticks(30)
				await stop_spray()
				unchanged(before)
				print("SPRAY_OIL_UNCHANGED: ", region.region_id)
				continue
			await wait_amount(dish, region, region.initial_amount * 0.5)
			await stop_spray()
			check_visual(dish, region)
			var half_pixels: PackedColorArray = await local_pixels(dish, region)
			if preview:
				await capture_cleaning(str(region.region_id) + "-half")
			await start_spray(dish, region)
			await wait_amount(dish, region, 0.0)
			await ticks(5)
			await stop_spray()
			unchanged(before, dish, region.region_id)
			check_visual(dish, region)
			check(state.stain_regions[region.region_id].remaining_amount == 0.0 and region.initial_amount == state.stain_regions[region.region_id].initial_amount, "Actual washing must reach zero without altering the immutable initial amount.")
			var clean_pixels: PackedColorArray = await local_pixels(dish, region)
			if not initial_pixels.is_empty():
				var full: float = rgb_difference(initial_pixels, clean_pixels)
				var half: float = rgb_difference(half_pixels, clean_pixels)
				check(full > 0.01 and half > 0.001 and half < full * 0.8, "Real spraying must visibly fade this native region, without injected progress.")
				print("SPRAY_CLEANING_PIXELS: ", region.region_id, " full=", full, " half=", half)
			if preview:
				await capture_cleaning(str(region.region_id) + "-clean")
			print("SPRAY_RESIDUE_CLEAN: ", region.region_id)
		for progress: StainRegionState in state.stain_regions.values():
			check(progress.remaining_amount == (progress.initial_amount if progress.stain_type == StainRegionConfig.Kind.OIL else 0.0) and progress.foam_amount == 0.0, "Only residue clears; oil, foam and detergent remain independent.")
		check(not state.detergent_applied and not state.meets_cleanliness_requirement(), "Residue-only washing must not bypass the remaining oil or grant detergent/rack eligibility.")

func verify_modes_hands_and_time() -> void:
	var original_rate: int = Engine.physics_ticks_per_second
	for rate: int in [30, 120]:
		Engine.physics_ticks_per_second = rate
		for close: bool in [false, true]:
			for right: bool in [false, true]:
				var dish: DishBody = await prepare_cleaning("TrayPlate01", close, right)
				var region: StainRegionConfig = dish.stain_config.stain_regions[0]
				var before: Dictionary = amounts()
				var hand: HandItem = carry.hands[1 if right else 0]
				var source: KitchenSlot = registry.find_occupied_slot(dish.instance_id)
				if rate == 30 and not close and not right:
					await point_at_region(dish, region)
					await capture_cleaning("world-before")
				await start_spray(dish, region)
				var progress: StainRegionState = carry.get_dish_state(dish).stain_regions[region.region_id]
				var start: float = progress.remaining_amount
				var frame: int = Engine.get_physics_frames()
				await ticks(rate / 2)
				var seconds: float = float(Engine.get_physics_frames() - frame) / float(rate)
				var removed: float = start - progress.remaining_amount
				check(is_equal_approx(removed, 0.3 * seconds), "Spray must remove 0.3 residue units per actual second at 30/120 Hz, in either mode and hand.")
				check(carry.hands[1 if right else 0] == hand and (source == null or source.state.occupant_id == dish.instance_id), "Washing must not pick up its target, change slot occupancy or exchange hands.")
				if rate == 30 and not close and not right:
					await wait_amount(dish, region, 0.0)
				await stop_spray()
				if rate == 30 and not close and not right:
					await capture_cleaning("world-clean")
				unchanged(before, dish, region.region_id)
				var stopped: Dictionary = amounts()
				await ticks(8)
				unchanged(stopped)
				print("SPRAY_TIME_OK: hz=", rate, " close=", close, " right=", right, " seconds=", seconds, " removed=", removed)
	Engine.physics_ticks_per_second = original_rate

func verify_ordinary_mug() -> void:
	for right: bool in [false, true]:
		var dish: DishBody = await prepare_cleaning("TrayMug01", false, right)
		await stand(Vector3(dish.global_position.x, 0.03, 0.8))
		var region: StainRegionConfig = dish.stain_config.stain_regions[2]
		var before: Dictionary = amounts()
		await point_at_region(dish, region)
		if not right:
			await capture_cleaning("world-mug-before")
		await start_spray(dish, region)
		await wait_amount(dish, region, 0.0)
		await stop_spray()
		unchanged(before, dish, region.region_id)
		check_visual(dish, region)
		check(registry.find_occupied_slot(dish.instance_id) != null and (carry.held_dish == null or carry.held_dish != dish), "Ordinary cup washing must preserve the placed target and any other held dish.")
		if not right:
			await capture_cleaning("world-mug-clean")
		print("SPRAY_WORLD_MUG_OK: right=", right)

func verify_invalid_supply_and_contact() -> void:
	var dish: DishBody = await prepare_cleaning("TrayPlate01", false)
	var region: StainRegionConfig = dish.stain_config.stain_regions[0]
	await start_spray(dish, region)
	await ticks(5)
	await aim_switch()
	tap(&"game_interact")
	await ticks()
	check(not faucet().state.faucet_is_on, "Negative coverage must close the actual faucet switch.")
	await point_at_region(dish, region)
	var before: Dictionary = amounts()
	button(MOUSE_BUTTON_LEFT, true)
	await ticks(12)
	check(not water().flowing, "Closed supply must stop actual water.")
	unchanged(before)
	await stop_spray()
	await open_supply()
	await start_spray(dish, region)
	camera.look_at(Vector3(0, 2, -2))
	await ticks()
	before = amounts()
	await ticks(10)
	check(not water().flowing and not carry.contact_active, "Looking off-surface must stop held contact and water.")
	unchanged(before)
	# The held intention can re-enter a valid ordinary surface.
	camera.look_at(surface_sample(dish, region))
	await ticks(4)
	check_held_flow()
	check(carry.get_dish_state(dish).stain_regions[region.region_id].remaining_amount < before[dish.instance_id][region.region_id], "Re-entering the same valid world surface may resume the held intention.")
	# Freeze only the carry solver: stale contact must not bypass a fresh nozzle trace.
	carry.set_physics_process(false)
	var barrier: StaticBody3D = blocker(camera.to_local(water().stream_start.lerp(water().stream_end, 0.5)), Vector3.ONE * 0.018)
	await ticks(3)
	before = amounts()
	await ticks(10)
	check(not water().flowing and carry.contact_active, "A blocked nozzle trace must defeat even a retained active contact point.")
	unchanged(before)
	barrier.free()
	carry.set_physics_process(true)
	await stop_spray()
	await stand(Vector3(0, 0.03, 2.1))
	await point_at_region(dish, region)
	before = amounts()
	button(MOUSE_BUTTON_LEFT, true)
	await ticks(10)
	check(not water().flowing, "Outside the sprayer work range there can be no washing.")
	unchanged(before)
	await stop_spray()
	await stand(Vector3(0, 0.03, 0.8))
	camera.look_at(dish.to_global(Vector3(0, -0.002, 0)))
	await ticks()
	button(MOUSE_BUTTON_LEFT, true)
	await ticks(2)
	check_held_flow()
	check(carry.contact_region == null, "Clean ceramic must not select a neighbouring stain.")
	before = amounts()
	await ticks(10)
	unchanged(before)
	await stop_spray()
	var state: DishState = carry.get_dish_state(dish)
	carry.dish_states.erase(dish.instance_id)
	await start_spray(dish, region)
	var amount: float = state.stain_regions[region.region_id].remaining_amount
	await ticks(8)
	check(state.stain_regions[region.region_id].remaining_amount == amount, "Missing state must not receive cleaning or create replacement progress.")
	await stop_spray()
	carry.dish_states[dish.instance_id] = carry.dish_states[&"tray_mug_01"]
	await start_spray(dish, region)
	var other_before: Dictionary = amounts()
	await ticks(8)
	unchanged(other_before)
	await stop_spray()
	carry.dish_states[dish.instance_id] = state

func verify_pause_and_retention() -> void:
	for focus_loss: bool in [false, true]:
		var dish: DishBody = await prepare_cleaning("TrayMug01", true, focus_loss)
		var region: StainRegionConfig = dish.stain_config.stain_regions[0]
		await start_spray(dish, region)
		await ticks(12)
		await open_pause(focus_loss)
		var before: Dictionary = amounts()
		await ticks(12)
		unchanged(before)
		await capture_cleaning("paused-" + str(focus_loss))
		await resume(true)
		await ticks(6)
		unchanged(before)
		check(not water().flowing, "Explicit resume must not replay old washing input.")
		await stop_spray()
		await start_spray(dish, region)
		await ticks(3)
		button(MOUSE_BUTTON_MIDDLE, true)
		before = amounts()
		await ticks(6)
		unchanged(before)
		button(MOUSE_BUTTON_MIDDLE, false)
		await stop_spray()
		tap(&"game_toggle_close")
		before = amounts()
		await wait_transition()
		unchanged(before)
		await pose_at(Vector3(0, 0.03, 1.3), 180, 0)
		tap(&"game_drop")
		await ticks(220)
		unchanged(before)
		check(dish.location == DishBody.Location.WORLD, "The partially washed original dish must survive G gravity release.")
		await aim(dish)
		tap(&"game_interact")
		await ticks()
		unchanged(before)
		check(carry.selected_dish == dish, "Repick must retain the partially washed original dish and progress.")
	await load_game()
	await open_supply()
	var dish := game.get_node("PlayableDishes/TrayPlate01") as DishBody
	dish.global_position = water().stream_start + Vector3.DOWN * 0.15
	await ticks(5)
	check(water().flow_mode == FaucetWater.FlowMode.DOCKED and water().impact.visible, "Docked negative coverage must retain real fixed water.")
	var before: Dictionary = amounts()
	await ticks(20)
	unchanged(before)
	var viewer := (load("res://Scenes/kitchen-demo.tscn") as PackedScene).instantiate()
	root.add_child(viewer)
	check(viewer.get_node_or_null("DishWashing") == null, "F6 must not instantiate gameplay washing.")
	viewer.free()

func verify() -> void:
	await verify_regions()
	await verify_modes_hands_and_time()
	await verify_ordinary_mug()
	await verify_invalid_supply_and_contact()
	await verify_pause_and_retention()
	game.free()
	if failures == 0:
		print("SPRAY_CLEANING_OK")
	quit(0 if failures == 0 else 1)
