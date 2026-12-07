extends "res://Tools/verify_stain_regions.gd"

const FadingHUD = preload("res://Tools/hud_progress_probe.gd")
## Step 25: known authoritative amounts, never simulated washing input.
## godot --headless --path . --script Tools/verify_stain_fading.gd
## godot --path . --script Tools/verify_stain_fading.gd -- --capture

func fraction(dish: DishBody, id: StringName) -> float:
	return float((dish.stains.patches[id].material_override as ShaderMaterial).get_shader_parameter("remaining_fraction"))

func set_remaining(state: DishState, ratio: float) -> void:
	for region: StainRegionState in state.stain_regions.values():
		region.remaining_amount = region.initial_amount * ratio

func capture_fading(name: String) -> void:
	if DisplayServer.get_name() == "headless" or not OS.get_cmdline_user_args().has("--capture"):
		return
	await ticks(2)
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png("res://Temp/step25-" + name + ".png") == OK, "A fading preview must save.")

func verify_state_binding() -> void:
	await load_game()
	check(carry.dish_states.size() == 3, "The initial three originals need three authoritative states.")
	var first := game.get_node("PlayableDishes/TrayPlate01") as DishBody
	var second := game.get_node("PlayableDishes/TrayPlate02") as DishBody
	var previous: DishState = carry.get_dish_state(first)
	check(previous != carry.get_dish_state(second), "Shared plate configuration must not share mutable state.")
	for dish: DishBody in game.get_node("PlayableDishes").get_children():
		var state: DishState = carry.get_dish_state(dish)
		check(state != null and state.stain_regions.size() == dish.stain_config.stain_regions.size(), "Production state must use its own original surface layout.")
		check(state.get_cleanliness() == 0.0 and not state.detergent_applied and not state.is_held and state.current_slot_id == dish.initial_slot_id, "Initial dirty state must match actual registered position, without detergent or held flags.")
		for region: StainRegionConfig in dish.stain_config.stain_regions:
			var progress: StainRegionState = state.stain_regions[region.region_id]
			check(progress.initial_amount == region.initial_amount and progress.remaining_amount == region.initial_amount and progress.foam_amount == 0.0, "Each region starts from its immutable configuration.")
			progress.remaining_amount = progress.initial_amount * 0.5
			await ticks(1)
			check(is_equal_approx(fraction(dish, region.region_id), 0.5), "Half remaining must fade the same region to half opacity.")
			for other: StainRegionConfig in dish.stain_config.stain_regions:
				if other != region:
					check(fraction(dish, other.region_id) == 1.0, "Changing one region must not fade its neighbours.")
			if dish == first:
				check(fraction(second, region.region_id) == 1.0 and carry.get_dish_state(second).get_cleanliness() == 0.0, "Cleaning one plate must not change the other plate's appearance or progress.")
			progress.remaining_amount = 0.0
			await ticks(1)
			check(fraction(dish, region.region_id) == 0.0, "No remaining dirt must make that entire region transparent.")
			progress.remaining_amount = -1.0
			await ticks(1)
			check(fraction(dish, region.region_id) == 0.0 and progress.remaining_amount == -1.0, "Visual reads clamp negative amounts without rewriting state.")
			progress.remaining_amount = progress.initial_amount * 2.0
			await ticks(1)
			check(fraction(dish, region.region_id) == 1.0 and progress.remaining_amount == progress.initial_amount * 2.0, "Visual reads clamp excess amounts without rewriting state.")
			progress.remaining_amount = progress.initial_amount
			await ticks(1)
			check(region.initial_amount == progress.initial_amount, "Visual updates must never alter shared initial amounts.")
	# Zero initial dirt has no visible stain and must not divide by zero.
	var zero: StainRegionState = previous.stain_regions.values()[0]
	zero.initial_amount = 0.0
	zero.remaining_amount = 10.0
	await ticks(1)
	check(fraction(first, zero.region_id) == 0.0, "A zero-initial state has no stain to render.")
	await load_game()
	var fresh := game.get_node("PlayableDishes/TrayPlate01") as DishBody
	check(carry.get_dish_state(fresh) != previous and carry.get_dish_state(fresh).get_cleanliness() == 0.0, "A new gameplay instance must recreate independent initial dirt.")

func verify_hud_and_rack_gate() -> void:
	await load_game()
	var dish := game.get_node("PlayableDishes/TrayPlate01") as DishBody
	await aim(dish)
	var card: Node = FadingHUD.status_card(game, dish)
	check(card != null and card.dish_name.text == "餐盘 1（目标）" and card.clean_bar.value == 0.0 and card.clean_value.text == "0% · 未达标", "An ordinary target must display its own initial cleanliness.")
	set_remaining(carry.get_dish_state(dish), 0.5)
	await ticks()
	check(card.clean_bar.value == 50.0 and card.clean_value.text.begins_with("50%"), "A stationary ordinary target must update as its authoritative amounts change.")
	await capture_fading("world-half")
	set_remaining(carry.get_dish_state(dish), 1.0)
	tap(&"game_interact")
	await ticks()
	card = FadingHUD.status_card(game, dish)
	var state: DishState = carry.get_dish_state(dish)
	var slot: KitchenSlot = registry.slots[&"Rack_Slot_01"]
	await stand(Vector3(slot.get_pose().origin.x, 0.03, 0.9))
	camera.look_at(slot.get_pose().origin)
	await ticks()
	check(targeting.query_placement_slot() == slot, "Threshold checks must aim at a real reachable rack slot.")
	for remaining: float in [0.051, 0.05, 0.049]:
		set_remaining(state, remaining)
		for region: StainRegionState in state.stain_regions.values():
			region.foam_amount = 0.8
		await ticks()
		var expected: bool = remaining <= 0.05
		check(state.get_cleanliness_percent() == 95 and state.meets_cleanliness_requirement() == expected, "94.9/95/95.1 all display 95, with only the actual threshold authorizing cleanliness.")
		check(card.is_visible_in_tree() and card.clean_value.text == "95% · " + ("已达标" if expected else "未达标") and is_equal_approx(card.clean_bar.value, state.get_cleanliness() * 100.0) and is_equal_approx(card.foam_bar.value, 80.0), "The actual bar fill and threshold feedback stay independent of rounded text and foam.")
		check(carry.check_placement(slot).is_valid == expected, "Rack rules must read the exact same production state as HUD and stains.")
		if not expected:
			tap(&"game_drop")
			check(carry.selected_dish == dish and slot.is_empty(), "Actual G must reject a rounded 95% dish below the real threshold.")
			await capture_fading("rounded95-rejected")
	var original: DishState = state
	carry.dish_states.erase(dish.instance_id)
	await ticks()
	check(card.clean_value.text == "未知" and card.foam_value.text == "未知" and not card.clean_bar.visible and not card.foam_bar.visible and not carry.check_placement(slot).is_valid and fraction(dish, dish.stain_config.stain_regions[0].region_id) == 1.0, "Missing state must hide misleading bar fills, show unknown and refuse rack placement.")
	carry.dish_states[dish.instance_id] = carry.dish_states[&"tray_mug_01"]
	await ticks()
	check(card.clean_value.text == "未知" and not card.clean_bar.visible and not carry.check_placement(slot).is_valid, "A wrong dish's state must never supply appearance, percentage or authorization.")
	carry.dish_states[dish.instance_id] = original
	await ticks()
	await capture_fading("qualified")
	tap(&"game_drop")
	check(carry.selected_dish == null and slot.state.occupant_id == dish.instance_id and state.current_slot_id == slot.config.slot_id and not state.is_held, "A genuinely qualified dish with foam can enter its rack using the same state.")
	await ticks()
	await aim(dish)
	card = FadingHUD.status_card(game, dish)
	check(card != null and card.clean_value.text == "95% · 已达标", "Placed clean dishes must retain live target feedback.")
	camera.rotation.x = 0.0
	camera.rotation.y += PI
	await ticks()
	check(not game.get_node("GameHUD/Cleanliness").visible, "Looking away with empty hands must remove stale cleanliness feedback.")
	await load_game()
	dish = game.get_node("PlayableDishes/TrayPlate01") as DishBody
	await aim(dish)
	tap(&"game_interact")
	var other := game.get_node("PlayableDishes/TrayMug01") as DishBody
	await aim(other)
	tap(&"game_interact")
	set_remaining(carry.get_dish_state(dish), 0.8)
	set_remaining(carry.get_dish_state(other), 0.3)
	await ticks()
	card = FadingHUD.status_card(game, dish)
	check(card != null and card.dish_name.text == "餐盘 1（当前）" and is_equal_approx(card.clean_bar.value, 20.0), "Two held dishes must report the selected hand's own state.")
	tap(&"game_tool_sponge")
	await ticks()
	card = FadingHUD.status_card(game, other)
	check(card != null and card.dish_name.text == "马克杯（当前）" and is_equal_approx(card.clean_bar.value, 70.0), "Key 2 must switch displayed cleanliness without swapping hands or states.")

func pixel_distance(a: PackedColorArray, b: PackedColorArray) -> float:
	var difference: float = 0.0
	for index in a.size():
		difference += absf(a[index].r - b[index].r) + absf(a[index].g - b[index].g) + absf(a[index].b - b[index].b)
	return difference / float(a.size())

func verify_native_fading() -> void:
	if DisplayServer.get_name() == "headless":
		print("STAIN_FADING_GRAPHICS_SKIPPED: headless")
		return
	for name in ["TrayPlate01", "TrayMug01"]:
		if not await pair(name, ToolState.Tool.SPONGE, false):
			continue
		var dish: DishBody = carry.held_dish
		var state: DishState = carry.get_dish_state(dish)
		set_remaining(state, 1.0)
		await pose_at(Vector3(0, 0.03, 0.9), 0, -15)
		tap(&"game_toggle_close")
		await wait_transition()
		var flipped: bool = false
		for region: StainRegionConfig in dish.stain_config.stain_regions:
			if region.surface_id == &"back" and not flipped:
				drag(MOUSE_BUTTON_MIDDLE, Vector2(PI / 0.01, 0))
				await ticks()
				flipped = true
			var sample: Dictionary = region_sample(dish, region)
			var cursor: Vector2 = camera.unproject_position(dish.to_global(sample.point))
			await use_at(cursor)
			check(carry.contact_active and carry.contact_region == region, "Partial fading must retain the same real region contact.")
			button(MOUSE_BUTTON_LEFT, false)
			motion(Vector2(50, 50))
			await ticks()
			var images: Array[PackedColorArray] = []
			for ratio: float in [1.0, 0.5, 0.0]:
				state.stain_regions[region.region_id].remaining_amount = region.initial_amount * ratio
				await ticks(2)
				await RenderingServer.frame_post_draw
				images.append(sample_pixels(cursor))
				check(fraction(dish, region.region_id) == ratio and dish.stains.patches[region.region_id].layers == ImmersionFocus.FOREGROUND_LAYER, "Both stain kinds must fade on their original sharp foreground meshes.")
				if region.region_id in [&"front_food_01", &"back_oil_01", &"inside_wall_oil_02"]:
					await capture_fading("%s-%s-%s" % [dish.dish_type, region.region_id, ratio])
			var patch: MeshInstance3D = dish.stains.patches[region.region_id]
			patch.hide()
			await RenderingServer.frame_post_draw
			var clean: PackedColorArray = sample_pixels(cursor)
			patch.show()
			var full_difference: float = pixel_distance(images[0], clean)
			var half_difference: float = pixel_distance(images[1], clean)
			var zero_difference: float = pixel_distance(images[2], clean)
			print("FADING_PIXELS: ", region.region_id, " full=", full_difference, " half=", half_difference, " zero=", zero_difference)
			check(full_difference > 0.01 and half_difference > 0.001 and half_difference < full_difference * 0.85 and zero_difference < 0.001, "Native pixels must visibly fade at half and fully match clean ceramic at zero.")
			state.stain_regions[region.region_id].remaining_amount = region.initial_amount

func verify_fading_lifecycle() -> void:
	if not await pair("TrayMug01", ToolState.Tool.SPRAYER, true):
		return
	var dish: DishBody = carry.held_dish
	var state: DishState = carry.get_dish_state(dish)
	var id: int = dish.get_instance_id()
	await pose_at(Vector3(0, 0.03, 0.9), 0, -15)
	tap(&"game_toggle_close")
	await wait_transition()
	drag(MOUSE_BUTTON_MIDDLE, Vector2(30, -20))
	await ticks()
	var card: Node = FadingHUD.status_card(game, dish)
	check(card != null and is_equal_approx(card.clean_bar.value, 63.0), "Immersion and rotation must retain the production progress display.")
	router.set_interface_open(true)
	await ticks(5)
	check(not game.get_node("GameHUD/Cleanliness").visible and state.get_cleanliness_percent() == 63, "Pause must hide HUD progress without changing state.")
	for region: StainRegionConfig in dish.stain_config.stain_regions:
		check(is_equal_approx(fraction(dish, region.region_id), 0.37), "Paused visuals must freeze with their authoritative amounts.")
	await capture_fading("paused")
	router.set_interface_open(false)
	await ticks()
	tap(&"game_toggle_close")
	await wait_transition()
	await pose_at(Vector3(0, 0.03, 1.3), 180, 0)
	tap(&"game_drop")
	await ticks(220)
	check(dish.location == DishBody.Location.WORLD and carry.get_dish_state(dish) == state and state.current_slot_id.is_empty() and not state.is_held, "G must preserve the same state while updating free physical location.")
	await aim(dish)
	tap(&"game_interact")
	await ticks()
	check(carry.selected_dish == dish and state.is_held and dish.get_instance_id() == id, "Repick must keep the same original node and state.")
	for region: StainRegionState in state.stain_regions.values():
		check(region.remaining_amount == region.initial_amount * 0.37 and region.foam_amount == 0.42, "F/rotation/pause/G/repick must preserve dirt and independent foam.")
	var viewer := (load("res://Scenes/kitchen-demo.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(viewer)
	check(viewer.find_children("Stains", "Node3D", true, false).is_empty() and viewer.find_child("Cleanliness", true, false) == null, "The independent F6 viewer must retain its original display.")
	viewer.free()

func verify() -> void:
	await verify_state_binding()
	await verify_hud_and_rack_gate()
	await verify_native_fading()
	await verify_fading_lifecycle()
	game.free()
	if failures == 0:
		print("STAIN_FADING_OK")
	quit(0 if failures == 0 else 1)
