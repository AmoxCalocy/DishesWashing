extends "res://Tools/verify_sponge_cleaning.gd"
## Step 30: actual pumping, wetting and first-surface wiping; no injected progress.
## godot --headless --path . --script Tools/verify_oil_cleaning.gd
## godot --path . --script Tools/verify_oil_cleaning.gd -- --capture

const SoapApplication = preload("res://Scripts/Tools/soap_application.gd")

func apply_soap(name: String) -> void:
	var bottle = (game.get_node("WorldCleaningTools") as WorldTools).soap_bottle
	var app := game.get_node("SoapApplication") as SoapApplication
	var dish := game.get_node("PlayableDishes/" + name) as DishBody
	var before: Dictionary = amounts()
	await aim(bottle)
	tap(&"game_interact")
	check(carry.held_soap() == bottle, "Oil cleaning must first pick up the original exclusive bottle through E.")
	await aim(dish)
	click()
	check(app.active, "Oil qualification must start a real original pump stroke.")
	var deadline: int = Time.get_ticks_msec() + 2500
	while app.active and Time.get_ticks_msec() < deadline:
		await ticks(1)
	check(not app.active and carry.get_dish_state(dish).detergent_applied, "Qualification must come from the actual dispensing window on this dish.")
	unchanged(before)
	camera.look_at(bottle.home_point())
	await ticks()
	tap(&"game_interact")
	await ticks()
	check(carry.held_soap() == null and carry.held_count() == 0, "The original bottle must return before taking any dish or sponge.")

func prepare_oil(name: String, close: bool, right: bool = false, wet: bool = true, dosed: bool = true) -> DishBody:
	await load_game()
	if dosed:
		await apply_soap(name)
	return await prepare_wiping(name, close, right, wet, false)

func oil_region(dish: DishBody) -> StainRegionConfig:
	for region: StainRegionConfig in dish.stain_config.stain_regions:
		if region.stain_type == StainRegionConfig.Kind.OIL:
			return region
	return null

func invariants() -> Array:
	var values: Array = [faucet().state.sponge_is_wet, faucet().state.faucet_is_on]
	for slot: KitchenSlot in registry.slots.values():
		values.append(slot.state.occupant_id)
	for dish: DishBody in game.get_node("PlayableDishes").get_children():
		var state: DishState = carry.get_dish_state(dish)
		values.append([dish.get_instance_id(), dish.get_rid(), state, state.detergent_applied])
		for region: StainRegionConfig in dish.stain_config.stain_regions:
			var progress: StainRegionState = state.stain_regions[region.region_id]
			# Step 31 adds legitimate foam while this fixture still guards oil/dirt isolation.
			values.append([region.initial_amount, region.foam_weight, region.stain_type, region.surface_position, region.surface_normal, region.surface_radius, progress.initial_amount, progress.stain_type])
	return values

func capture_oil(name: String) -> void:
	if DisplayServer.get_name() == "headless" or not OS.get_cmdline_user_args().has("--capture"):
		return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png("res://Temp/step30-" + name + ".png") == OK, "An actual oil-cleaning preview must save.")

func dirt_pixels(dish: DishBody, region: StainRegionConfig) -> PackedColorArray:
	# Step 31's persistent foam can cover dirt. Isolate the original fading layer
	# for this comparison; production state and attached foam are left intact.
	var foam: MeshInstance3D = dish.stains.foam_patches[region.region_id]
	var shown: bool = foam.visible
	foam.hide()
	var pixels: PackedColorArray = await local_pixels(dish, region)
	foam.visible = shown
	return pixels

func verify_oil_regions() -> void:
	for name in ["TrayPlate01", "TrayMug01"]:
		var dish: DishBody = await prepare_oil(name, true)
		var state: DishState = carry.get_dish_state(dish)
		var fixed: Array = invariants()
		var flipped: bool = false
		for region: StainRegionConfig in dish.stain_config.stain_regions:
			if region.surface_id == &"back" and not flipped:
				drag(MOUSE_BUTTON_MIDDLE, Vector2(PI / 0.01, 0))
				await ticks()
				flipped = true
			var oil: bool = region.stain_type == StainRegionConfig.Kind.OIL
			await point_at_region(dish, region)
			motion(Vector2(50, 50))
			await ticks()
			var before: Dictionary = amounts()
			var full_pixels: PackedColorArray = await dirt_pixels(dish, region)
			if oil:
				await capture_oil(str(region.region_id) + "-before")
			await start_wiping(dish, region)
			await wait_wiped_amount(dish, region, region.initial_amount * 0.5)
			await stop_wiping()
			check_visual(dish, region)
			var half_pixels: PackedColorArray = await dirt_pixels(dish, region)
			if oil:
				await capture_oil(str(region.region_id) + "-half")
			await start_wiping(dish, region)
			await wait_wiped_amount(dish, region, 0.0)
			await ticks(5)
			await stop_wiping()
			unchanged(before, dish, region.region_id)
			check(invariants() == fixed, "Oil wiping must preserve original identities, eligibility, wetness, supply, occupancy and shared configuration.")
			check_visual(dish, region)
			var clean_pixels: PackedColorArray = await dirt_pixels(dish, region)
			if oil and not full_pixels.is_empty():
				var full: float = rgb_difference(full_pixels, clean_pixels)
				var half: float = rgb_difference(half_pixels, clean_pixels)
				check(full > 0.01 and half > 0.001 and half < full * 0.8, "Actual oil wiping must progressively fade original native pixels on this surface.")
				print("OIL_PIXELS: ", region.region_id, " full=", full, " half=", half)
			if oil:
				await capture_oil(str(region.region_id) + "-clean")
			print("OIL_DISH_REGION_CLEAN: ", region.region_id)
		check(state.get_cleanliness() == 1.0 and state.meets_cleanliness_requirement() and state.detergent_applied, "One real dose must permit every surface to reach actual 100% without exhausting eligibility.")

func verify_oil_qualifications() -> void:
	for close: bool in [false, true]:
		for right: bool in [false, true]:
			for wet: bool in [false, true]:
				var dish: DishBody = await prepare_oil("TrayPlate01", close, right, wet, not wet)
				var region: StainRegionConfig = oil_region(dish)
				var before: Dictionary = amounts()
				await start_wiping(dish, region)
				await ticks(20)
				unchanged(before)
				check(feedback.count("油渍需要洗洁精" if wet else "海绵需要先在水流中润湿") == 1, "Dry-but-dosed and wet-but-undosed attempts must each explain their missing prerequisite once.")
				await stop_wiping()
				if not wet:
					await start_wiping(dish, dish.stain_config.stain_regions[0])
					await ticks(10)
					unchanged(before)
					await stop_wiping()
		var dish: DishBody = await prepare_oil("TrayPlate01", true, close)
		var region: StainRegionConfig = oil_region(dish)
		var before: Dictionary = amounts()
		await start_wiping(dish, region, false)
		await ticks(12)
		unchanged(before)
		check(not carry.contact_active and feedback.has("按住左键并移动海绵擦洗"), "An eligible wet immersive sponge must still require fresh active cursor movement.")
		await capture_oil("stationary-" + str(close))
		await start_wiping(dish, region)
		await ticks(8)
		stroke.enabled = false
		await ticks(3)
		before = amounts()
		await ticks(10)
		unchanged(before)
		check(carry.sponge_scrub_delta == 0.0, "Stopping effective movement must immediately stop all oil-cleaning credit.")
		await stop_wiping()
	# A second original plate shares its layout but never shares eligibility.
	var dish: DishBody = await prepare_oil("TrayPlate01", false)
	var other := game.get_node("PlayableDishes/TrayPlate02") as DishBody
	var before: Dictionary = amounts()
	await start_wiping(other, oil_region(other))
	await ticks(15)
	unchanged(before)
	check(not carry.get_dish_state(other).detergent_applied and feedback.has("油渍需要洗洁精"), "A real dose on one plate must never qualify the other identical plate.")
	await stop_wiping()
	# Missing/mismatched authoritative state and region data cannot borrow qualification.
	var state: DishState = carry.get_dish_state(dish)
	var region: StainRegionConfig = oil_region(dish)
	state.instance_id = &"wrong_instance"
	await start_wiping(dish, region)
	await ticks(8)
	unchanged(before)
	await stop_wiping()
	state.instance_id = dish.instance_id
	var progress: StainRegionState = state.stain_regions[region.region_id]
	progress.stain_type = StainRegionConfig.Kind.FOOD_RESIDUE
	await start_wiping(dish, region)
	await ticks(8)
	unchanged(before)
	await stop_wiping()
	progress.stain_type = StainRegionConfig.Kind.OIL
	state.stain_regions.erase(region.region_id)
	await start_wiping(dish, region)
	await ticks(8)
	check(progress.remaining_amount == progress.initial_amount and not state.stain_regions.has(region.region_id), "A missing region cannot be created or cleaned by oil contact.")
	await stop_wiping()
	state.stain_regions[region.region_id] = progress
	print("OIL_QUALIFICATIONS_OK")

func verify_oil_time() -> void:
	var original_rate: int = Engine.physics_ticks_per_second
	for rate: int in [30, 120]:
		Engine.physics_ticks_per_second = rate
		for close: bool in [false, true]:
			for right: bool in [false, true]:
				var dish: DishBody = await prepare_oil("TrayPlate01", close, right)
				var region: StainRegionConfig = oil_region(dish)
				var before: Dictionary = amounts()
				var fixed: Array = invariants()
				var hand: HandItem = carry.hands[1 if right else 0]
				await start_wiping(dish, region)
				var progress: StainRegionState = carry.get_dish_state(dish).stain_regions[region.region_id]
				var start: float = progress.remaining_amount
				var frame: int = Engine.get_physics_frames()
				await ticks(rate / 2)
				var seconds: float = float(Engine.get_physics_frames() - frame) / float(rate)
				var removed: float = start - progress.remaining_amount
				check(absf(removed - 0.5 * seconds) <= 0.5 / 30.0 + 1e-6, "Oil wiping must retain time-based progress with a 60 Hz mouse at 30/120 Hz physics in either mode and hand.")
				check(carry.hands[1 if right else 0] == hand and invariants() == fixed, "Oil wiping must retain original stable hands and all independent state.")
				check(not feedback.has("按住左键并移动海绵擦洗"), "Normal mouse packet gaps must not generate stationary warnings.")
				await stop_wiping()
				unchanged(before, dish, region.region_id)
				print("OIL_TIME_OK: hz=", rate, " close=", close, " right=", right, " seconds=", seconds, " removed=", removed)
	Engine.physics_ticks_per_second = original_rate

func measure_wipe_rate(dish: DishBody, region: StainRegionConfig, expected: float) -> float:
	var before: Dictionary = amounts()
	var fixed: Array = invariants()
	await start_wiping(dish, region)
	var progress: StainRegionState = carry.get_dish_state(dish).stain_regions[region.region_id]
	var start: float = progress.remaining_amount
	var frame: int = Engine.get_physics_frames()
	await ticks(Engine.physics_ticks_per_second / 2)
	var seconds: float = float(Engine.get_physics_frames() - frame) / float(Engine.physics_ticks_per_second)
	var removed: float = start - progress.remaining_amount
	check(absf(removed - expected * seconds) <= expected / 30.0 + 1e-6, "Actual wiping must follow the residue/oil balance at either physics rate: " + str(region.region_id))
	await stop_wiping()
	unchanged(before, dish, region.region_id)
	check(invariants() == fixed, "A detergent speed bonus must preserve all eligibility, initial amounts, configuration, tool state and occupancy.")
	return removed / seconds

func verify_dosed_residue_time() -> void:
	var original_rate: int = Engine.physics_ticks_per_second
	for rate in [30, 120]:
		Engine.physics_ticks_per_second = rate
		for close: bool in [false, true]:
			for right: bool in [false, true]:
				var dish: DishBody = await prepare_oil("TrayPlate01", close, right)
				var residue_rate: float = await measure_wipe_rate(dish, dish.stain_config.stain_regions[0], 0.75)
				var oil_rate: float = await measure_wipe_rate(dish, oil_region(dish), 0.5)
				check(residue_rate > oil_rate, "Dosed wet-sponge residue must be easier to remove than oil at equal dirt amounts.")
				if not close and not right:
					var other := game.get_node("PlayableDishes/TrayPlate02") as DishBody
					var plain_rate: float = await measure_wipe_rate(other, other.stain_config.stain_regions[0], 0.5)
					check(not carry.get_dish_state(other).detergent_applied and residue_rate > plain_rate, "Dosing one original plate must not give another plate the residue speed bonus.")
				print("DOSED_RESIDUE_TIME_OK: hz=", rate, " close=", close, " right=", right, " residue=", residue_rate, " oil=", oil_rate)
	Engine.physics_ticks_per_second = original_rate

func verify_oil_spray() -> void:
	for close: bool in [false, true]:
		await load_game()
		await apply_soap("TrayPlate01")
		await open_supply()
		await aim(water().sprayer)
		tap(&"game_interact")
		await ticks()
		var dish := game.get_node("PlayableDishes/TrayPlate01") as DishBody
		if close:
			await aim(dish)
			tap(&"game_interact")
			await pose_at(Vector3(0, 0.03, 0.9), 0, -15)
			tap(&"game_toggle_close")
			await wait_transition()
		var before: Dictionary = amounts()
		await start_spray(dish, oil_region(dish))
		await ticks(20)
		check_held_flow()
		unchanged(before)
		await capture_oil("spray-refused-" + str(close))
		await stop_spray()
		var region: StainRegionConfig = dish.stain_config.stain_regions[0]
		await start_spray(dish, region)
		var progress: StainRegionState = carry.get_dish_state(dish).stain_regions[region.region_id]
		var start: float = progress.remaining_amount
		var frame: int = Engine.get_physics_frames()
		await ticks(Engine.physics_ticks_per_second / 2)
		var seconds: float = float(Engine.get_physics_frames() - frame) / float(Engine.physics_ticks_per_second)
		check(is_equal_approx(start - progress.remaining_amount, 0.3 * seconds) and progress.foam_amount == 0.0, "Actual detergent eligibility must neither accelerate residue spraying nor generate foam from water.")
		await stop_spray()
		unchanged(before, dish, region.region_id)
	print("OIL_SPRAY_UNCHANGED_OK")

func verify_oil_world_mug() -> void:
	for right: bool in [false, true]:
		var dish: DishBody = await prepare_oil("TrayMug01", false, right)
		for region: StainRegionConfig in dish.stain_config.stain_regions:
			# The registered cup bottom is hidden by its real rim from this walkway.
			# Walk left to expose its right inner wall; immersion covers all interiors.
			if region.region_id != &"inside_wall_oil_01":
				continue
			await stand(Vector3(dish.global_position.x - 0.6, 0.03, 0.55))
			var before: Dictionary = amounts()
			await start_wiping(dish, region)
			await ticks(15)
			check(carry.contact_active and carry.contact_region == region and carry.get_dish_state(dish).stain_regions[region.region_id].remaining_amount < region.initial_amount, "Ordinary wiping must reach actual visible inner-wall oil with either stable hand.")
			if not right:
				await capture_oil("world-" + str(region.region_id))
			await stop_wiping()
			unchanged(before, dish, region.region_id)
		print("OIL_WORLD_MUG_OK: right=", right)

func verify_oil_interruptions() -> void:
	for close: bool in [false, true]:
		var dish: DishBody = await prepare_oil("TrayPlate01", close)
		var region: StainRegionConfig = oil_region(dish)
		await start_wiping(dish, region)
		if close:
			stroke.enabled = false
		var barrier: StaticBody3D = blocker(Vector3(0, 0, -0.2), Vector3(0.6, 0.6, 0.01))
		await ticks(4)
		var before: Dictionary = amounts()
		await ticks(8)
		unchanged(before)
		check(not carry.contact_active, "A real foreground must stop eligible oil wiping.")
		barrier.free()
		await stop_wiping()
		if not close:
			await stand(Vector3(0, 0.03, 2.8))
			await point_at_region(dish, region)
			button(MOUSE_BUTTON_LEFT, true)
			await ticks(10)
			unchanged(before)
			check(not carry.contact_active, "An eligible but distant dish must not receive oil cleaning.")
			await stop_wiping()
			await stand(Vector3(0, 0.03, 0.8))
		for focus_loss: bool in [false, true]:
			await start_wiping(dish, region)
			open_pause(focus_loss)
			before = amounts()
			await frozen_interval()
			unchanged(before)
			await capture_oil("paused-" + str(close) + "-" + str(focus_loss))
			resume(true)
			await ticks(8)
			unchanged(before)
			check(not carry.is_using_tool() and carry.get_dish_state(dish).detergent_applied and faucet().state.sponge_is_wet, "Explicit resume must preserve wetness, eligibility and oil progress without replaying the old wipe.")
			await stop_wiping()
		if close:
			await start_wiping(dish, region)
			button(MOUSE_BUTTON_MIDDLE, true)
			before = amounts()
			await ticks(8)
			unchanged(before)
			button(MOUSE_BUTTON_MIDDLE, false)
			await stop_wiping()
			tap(&"game_toggle_close")
			await wait_transition()
			unchanged(before)
			await pose_at(Vector3(0, 0.03, 1.3), 180, 0)
			tap(&"game_drop")
			await ticks(220)
			unchanged(before)
			check(dish.location == DishBody.Location.WORLD, "The partially oil-cleaned original dish must survive actual G release.")
			await aim(dish)
			tap(&"game_interact")
			await ticks()
			unchanged(before)
			check(carry.selected_dish == dish and carry.get_dish_state(dish).detergent_applied, "Repick must retain the same dish, oil progress and eligibility.")
	await load_game()
	for state: DishState in carry.dish_states.values():
		check(state.get_cleanliness() == 0.0 and not state.detergent_applied, "A new gameplay instance must start with all original dirt and no eligibility.")
	check(not faucet().state.sponge_is_wet, "A new gameplay instance must start with a dry sponge.")
	var viewer := (load("res://Scenes/kitchen-demo.tscn") as PackedScene).instantiate()
	root.add_child(viewer)
	check(viewer.get_node_or_null("DishWashing") == null, "F6 must remain independent of oil-cleaning gameplay.")
	viewer.free()
	print("OIL_INTERRUPTION_RETENTION_OK")

func verify() -> void:
	await verify_oil_regions()
	await verify_oil_qualifications()
	await verify_oil_time()
	await verify_dosed_residue_time()
	await verify_oil_spray()
	await verify_oil_world_mug()
	await verify_oil_interruptions()
	game.free()
	if failures == 0:
		print("OIL_CLEANING_OK")
	quit(0 if failures == 0 else 1)
