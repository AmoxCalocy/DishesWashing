extends "res://Tools/verify_attached_foam.gd"
## Step 32: actual pumping/wetting/lathering, then original held-water rinsing.
## godot --headless --path . --script Tools/verify_foam_rinsing.gd
## godot --path . --script Tools/verify_foam_rinsing.gd -- --capture

const EXPECTED_RINSE_PER_SECOND: float = 2.0

func capture_rinsing(name: String) -> void:
	if DisplayServer.get_name() == "headless" or not OS.get_cmdline_user_args().has("--capture"):
		return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png("res://Temp/step32-" + name + ".png") == OK, "A native foam-rinsing preview must save.")

func change_to_sprayer(close: bool) -> void:
	if close:
		tap(&"game_toggle_close")
		await wait_transition()
	await pose_at(Vector3(0, 0.03, 0.8), 0, -15)
	camera.look_at(sponge().home_pose.origin)
	await ticks()
	tap(&"game_interact")
	await ticks()
	check(carry.held_tool() == null, "Return the original sponge before taking the sprayer, preserving the other hand.")
	await aim(water().sprayer)
	tap(&"game_interact")
	await ticks()
	if not faucet().state.faucet_is_on:
		await open_supply()
	if close:
		await pose_at(Vector3(0, 0.03, 0.9), 0, -15)
		tap(&"game_toggle_close")
		await wait_transition()
	check(carry.held_tool() == water().sprayer, "Rinsing must use the same original physical sprayer.")

func prepare_rinsing(close: bool, right: bool = false, name: String = "TrayPlate01") -> DishBody:
	var dish: DishBody = await prepare_oil(name, close, right)
	var region: StainRegionConfig = oil_region(dish)
	await start_wiping(dish, region)
	await wait_foam(dish, region, RegionState.FOAM_CAPACITY)
	await stop_wiping()
	var before: Dictionary = foam_amounts()
	await change_to_sprayer(close)
	foam_unchanged(before)
	check(carry.hands[1 if right else 0].node == water().sprayer, "Changing tools must preserve the intended left/right hand for rinsing.")
	return dish

func wait_foam(dish: DishBody, region: StainRegionConfig, limit: float) -> void:
	var progress: StainRegionState = carry.get_dish_state(dish).stain_regions[region.region_id]
	var budget: int = Engine.physics_ticks_per_second * 3
	while progress.foam_amount < limit and budget > 0:
		await ticks(1)
		budget -= 1
		# At 120 Hz, a real 60 Hz mouse has intervening non-scrub frames.
		# Those frames grant zero progress; they do not invalidate the stroke.
		if carry.sponge_scrub_delta > 0.0:
			check(carry.contact_dish == dish and carry.contact_region == region, "Every credited lather frame must still use the requested real first-hit region.")
	check(progress.foam_amount >= limit, "Real 60 Hz wiping must reach the requested foam amount at either physics rate.")

func wait_rinsed(dish: DishBody, region: StainRegionConfig, limit: float) -> void:
	var progress: StainRegionState = carry.get_dish_state(dish).stain_regions[region.region_id]
	var rate: float = float(game.get_node("DishWashing").get("spray_foam_per_second"))
	var budget: int = ceili(RegionState.FOAM_CAPACITY / rate * Engine.physics_ticks_per_second) + 120
	while progress.foam_amount > limit and budget > 0:
		await ticks(1)
		budget -= 1
		if not water().flowing or carry.contact_dish != dish or carry.contact_region != region:
			check(false, "Rinsing lost its actual held water or original first-hit region.")
			return
	check(progress.foam_amount <= limit, "Actual held water must reach the requested foam amount, including exact zero.")

func verify_rinse_surfaces() -> void:
	for name in ["TrayPlate01", "TrayMug01"]:
		var dish: DishBody = await prepare_oil(name, true)
		var state: DishState = carry.get_dish_state(dish)
		var flipped: bool = false
		# Keep the native dirt as contrast for sparse white foam. A separate
		# clean-region fixture checks unchanged dirt/cleanliness after rinsing.
		for region: StainRegionConfig in dish.stain_config.stain_regions:
			if region.surface_id == &"back" and not flipped:
				drag(MOUSE_BUTTON_MIDDLE, Vector2(PI / 0.01, 0))
				await ticks()
				flipped = true
			await start_wiping(dish, region)
			await wait_foam(dish, region, RegionState.FOAM_CAPACITY)
			await stop_wiping()
		if flipped:
			drag(MOUSE_BUTTON_MIDDLE, Vector2(PI / 0.01, 0))
			await ticks()
		await change_to_sprayer(true)
		check(state.get_foam_fraction() == 1.0, "Real wiping must fill every original foam region to its fixed cap.")
		var fixed: Array = invariants()
		flipped = false
		for region: StainRegionConfig in dish.stain_config.stain_regions:
			if region.surface_id == &"back" and not flipped:
				drag(MOUSE_BUTTON_MIDDLE, Vector2(PI / 0.01, 0))
				await ticks()
				flipped = true
			var before: Dictionary = foam_amounts()
			var dirt: Dictionary = amounts()
			var cleanliness: float = state.get_cleanliness()
			var qualified: bool = state.meets_cleanliness_requirement()
			await point_at_region(dish, region)
			motion(Vector2(50, 50))
			await ticks()
			var patch: MeshInstance3D = dish.stains.foam_patches[region.region_id]
			var identity: int = patch.get_instance_id()
			var full: float = await native_foam_difference(dish, region)
			var preview: bool = region.region_id in [&"front_oil_01", &"back_oil_01", &"inside_bottom_oil", &"inside_wall_oil_01"]
			if preview:
				await capture_rinsing(str(region.region_id) + "-full")
			await start_spray(dish, region)
			await wait_rinsed(dish, region, 0.5)
			await stop_spray()
			check_foam(dish, region)
			var half: float = await native_foam_difference(dish, region)
			if preview:
				await capture_rinsing(str(region.region_id) + "-half")
			await start_spray(dish, region)
			await wait_rinsed(dish, region, 0.0)
			await ticks(4)
			await stop_spray()
			check_foam(dish, region)
			foam_unchanged(before, dish, region.region_id)
			unchanged(dirt, dish if region.stain_type == StainRegionConfig.Kind.FOOD_RESIDUE else null, region.region_id)
			if region.stain_type == StainRegionConfig.Kind.OIL:
				check(state.get_cleanliness() == cleanliness and state.meets_cleanliness_requirement() == qualified, "Rinsing oil-region foam must preserve actual cleanliness and its rack gate.")
			check(invariants() == fixed, "Rinsing must preserve initial amounts, eligibility, identity, shared configuration, weights and occupancy.")
			check(patch.get_instance_id() == identity and not patch.visible and patch.layers == ImmersionFocus.FOREGROUND_LAYER, "Zero foam must hide the same original attached mesh without replacing it or changing its sharp layer.")
			if DisplayServer.get_name() != "headless":
				# Compare the actual draw at fixed dirt against hiding that same
				# mesh. No state or geometry is injected for the pixel comparison.
				check(full > 0.001 and half > 0.0003 and half < full * 0.8, "Real rinsing must visibly fade foam at half amount on this native surface.")
				print("RINSE_PIXELS: ", region.region_id, " full=", full, " half=", half)
			if preview:
				await capture_rinsing(str(region.region_id) + "-zero")
			print("RINSE_SURFACE_OK: ", region.region_id)
		check(state.get_foam_fraction() == 0.0 and state.get_foam_percent() == 0, "Rinsing all original regions must produce exact zero weighted residue.")

func verify_clean_region_rinsing() -> void:
	var dish: DishBody = await prepare_oil("TrayPlate01", false)
	var region: StainRegionConfig = oil_region(dish)
	await start_wiping(dish, region)
	await wait_wiped_amount(dish, region, 0.0)
	await stop_wiping()
	var state: DishState = carry.get_dish_state(dish)
	var dirt: Dictionary = amounts()
	var cleanliness: float = state.get_cleanliness()
	var qualified: bool = state.meets_cleanliness_requirement()
	await change_to_sprayer(false)
	await start_spray(dish, region)
	await wait_rinsed(dish, region, 0.0)
	await stop_spray()
	unchanged(dirt)
	check(state.get_cleanliness() == cleanliness and state.meets_cleanliness_requirement() == qualified and state.detergent_applied, "Rinsing an actually clean, foamy region must leave all dirt, cleanliness, gate and eligibility unchanged.")
	check_foam(dish, region)
	print("RINSE_CLEAN_REGION_OK")

func verify_rinse_time() -> void:
	var original_rate: int = Engine.physics_ticks_per_second
	for hz: int in [30, 120]:
		Engine.physics_ticks_per_second = hz
		for close: bool in [false, true]:
			for right: bool in [false, true]:
				var dish: DishBody = await prepare_rinsing(close, right)
				var region: StainRegionConfig = oil_region(dish)
				var dirt: Dictionary = amounts()
				var before: Dictionary = foam_amounts()
				var fixed: Array = invariants()
				await start_spray(dish, region)
				var progress: StainRegionState = carry.get_dish_state(dish).stain_regions[region.region_id]
				var start: float = progress.foam_amount
				var frame: int = Engine.get_physics_frames()
				while Engine.get_physics_frames() - frame < maxi(1, hz / 10):
					await ticks(1)
				var seconds: float = float(Engine.get_physics_frames() - frame) / float(hz)
				check(is_equal_approx(start - progress.foam_amount, EXPECTED_RINSE_PER_SECOND * seconds), "Foam rinsing must remove 2 units per actual second at 30/120 Hz in both modes/hands.")
				await stop_spray()
				foam_unchanged(before, dish, region.region_id)
				unchanged(dirt)
				check(invariants() == fixed, "Rinsing oil-region foam must not remove oil or consume detergent eligibility.")
				check_foam(dish, region)
				before = foam_amounts()
				await ticks(8)
				foam_unchanged(before)
				print("RINSE_TIME_OK: hz=", hz, " close=", close, " right=", right, " seconds=", seconds)
	Engine.physics_ticks_per_second = original_rate
	# Foam rinsing and the existing 0.3 residue cleaning may happen together.
	var dish: DishBody = await prepare_oil("TrayPlate01", false)
	var region: StainRegionConfig = dish.stain_config.stain_regions[0]
	await start_wiping(dish, region)
	await wait_foam(dish, region, RegionState.FOAM_CAPACITY)
	await stop_wiping()
	await change_to_sprayer(false)
	await start_spray(dish, region)
	var progress: StainRegionState = carry.get_dish_state(dish).stain_regions[region.region_id]
	var dirt_start: float = progress.remaining_amount
	var foam_start: float = progress.foam_amount
	var frame: int = Engine.get_physics_frames()
	await ticks(12)
	var seconds: float = float(Engine.get_physics_frames() - frame) / float(Engine.physics_ticks_per_second)
	check(is_equal_approx(dirt_start - progress.remaining_amount, 0.3 * seconds) and is_equal_approx(foam_start - progress.foam_amount, EXPECTED_RINSE_PER_SECOND * seconds), "Faster foam rinsing must preserve the existing independent 0.3 residue-removal rate on a still-dirty region.")
	await stop_spray()

func verify_rinse_refusals() -> void:
	for close: bool in [false, true]:
		var dish: DishBody = await prepare_rinsing(close)
		var region: StainRegionConfig = oil_region(dish)
		var state: DishState = carry.get_dish_state(dish)
		var progress: StainRegionState = state.stain_regions[region.region_id]
		var before: Dictionary = foam_amounts()
		# Supply is shut via its real switch outside immersion.
		if close:
			tap(&"game_toggle_close")
			await wait_transition()
		await aim_switch()
		tap(&"game_interact")
		await ticks()
		if close:
			tap(&"game_toggle_close")
			await wait_transition()
		await point_at_region(dish, region)
		button(MOUSE_BUTTON_LEFT, true)
		await ticks(10)
		check(not water().flowing, "A closed real faucet must reject foam rinsing.")
		foam_unchanged(before)
		await stop_spray()
		if close:
			tap(&"game_toggle_close")
			await wait_transition()
		await open_supply()
		if close:
			tap(&"game_toggle_close")
			await wait_transition()
		# Keep the original contact deliberately stale; nozzle water still rechecks.
		await start_spray(dish, region)
		carry.set_physics_process(false)
		var barrier: StaticBody3D = blocker(camera.to_local(water().stream_start.lerp(water().stream_end, 0.5)), Vector3.ONE * 0.018)
		await ticks(3)
		before = foam_amounts()
		await ticks(8)
		check(not water().flowing and carry.contact_active, "A blocked real nozzle path must refuse rinsing despite stale active contact.")
		foam_unchanged(before)
		barrier.free()
		carry.set_physics_process(true)
		await stop_spray()
		barrier = blocker(Vector3(0, 0, -0.2), Vector3(0.6, 0.6, 0.01))
		await ticks()
		before = foam_amounts()
		await point_at_region(dish, region)
		button(MOUSE_BUTTON_LEFT, true)
		await ticks(8)
		check(not carry.contact_active and not water().flowing, "A central real foreground must block both contact and rinsing.")
		foam_unchanged(before)
		await stop_spray()
		barrier.free()
		if close:
			motion(Vector2(1, 1))
		else:
			camera.look_at(Vector3(0, 2, -2))
		await ticks()
		button(MOUSE_BUTTON_LEFT, true)
		await ticks(8)
		foam_unchanged(before)
		check(not carry.contact_active, "Off-surface use cannot rinse any neighbouring region.")
		await stop_spray()
		# Malformed/missing authority may never borrow another region's foam.
		for fault: String in ["dish_id", "dish_type", "region_id", "region_type", "missing_region", "missing_state"]:
			if fault == "dish_id":
				state.instance_id = &"wrong_instance"
			elif fault == "dish_type":
				state.dish_type = &"wrong_type"
			elif fault == "region_id":
				progress.region_id = &"wrong_region"
			elif fault == "region_type":
				progress.stain_type = StainRegionConfig.Kind.FOOD_RESIDUE
			elif fault == "missing_region":
				state.stain_regions.erase(region.region_id)
			else:
				carry.dish_states.erase(dish.instance_id)
			var retained: float = progress.foam_amount
			await start_spray(dish, region)
			await ticks(6)
			check(progress.foam_amount == retained, "Missing or mismatched authority must not rinse: " + fault)
			await stop_spray()
			state.instance_id = dish.instance_id
			state.dish_type = dish.dish_type
			progress.region_id = region.region_id
			progress.stain_type = region.stain_type
			state.stain_regions[region.region_id] = progress
			carry.dish_states[dish.instance_id] = state
		foam_unchanged(before)
		# Neither detergent eligibility nor sponge wetness authorizes water.
		# With valid water, these two qualifications are not required for rinsing.
		state.detergent_applied = false
		faucet().state.sponge_is_wet = false
		await start_spray(dish, region)
		await ticks(4)
		await stop_spray()
		check(progress.foam_amount < before[dish.instance_id][region.region_id] and not state.detergent_applied and not faucet().state.sponge_is_wet, "Rinsing must not require or grant detergent/wet-sponge eligibility.")
		print("RINSE_REFUSALS_OK: close=", close)
	# A real foamy dish under docked water must not gain passive rinsing.
	var dish: DishBody = await prepare_rinsing(false)
	var region: StainRegionConfig = oil_region(dish)
	await stand(Vector3(0, 0.03, 2.1))
	await point_at_region(dish, region)
	var before: Dictionary = foam_amounts()
	button(MOUSE_BUTTON_LEFT, true)
	await ticks(8)
	check(not water().flowing, "Sprayer home-distance limits must still refuse rinsing.")
	foam_unchanged(before)
	await stop_spray()
	await pose_at(Vector3(0, 0.03, 0.8), 0, -15)
	tap(&"game_interact")
	await ticks()
	check(water().is_docked(), "Passive-water coverage must return the actual sprayer.")
	dish.global_position = water().stream_start + Vector3.DOWN * 0.15
	await ticks(5)
	check(water().flow_mode == FaucetWater.FlowMode.DOCKED, "Passive negative fixture must retain real docked flow.")
	await ticks(12)
	foam_unchanged(before)

func verify_world_rinse_isolation() -> void:
	for right: bool in [false, true]:
		var dish: DishBody = await prepare_oil("TrayMug01", false, right)
		# This front inner wall is reachable by both original physical tools.
		# The side-wall oil and hidden bottom remain covered in immersion.
		var region: StainRegionConfig = dish.stain_config.stain_regions[2]
		await stand(Vector3(dish.global_position.x, 0.03, 0.8))
		await start_wiping(dish, region)
		await wait_foam(dish, region, RegionState.FOAM_CAPACITY)
		await stop_wiping()
		await change_to_sprayer(false)
		await stand(Vector3(dish.global_position.x, 0.03, 0.8))
		var dirt: Dictionary = amounts()
		var before: Dictionary = foam_amounts()
		await start_spray(dish, region)
		await wait_rinsed(dish, region, 0.0)
		await stop_spray()
		foam_unchanged(before, dish, region.region_id)
		unchanged(dirt, dish, region.region_id)
		check_foam(dish, region)
		check(registry.find_occupied_slot(dish.instance_id) != null and dish != carry.held_dish, "Ordinary cup rinsing must preserve the placed recipient and its original occupancy.")
		if not right:
			await capture_rinsing("world-mug-zero")
		print("RINSE_WORLD_MUG_OK: right=", right)
	await load_game()
	await apply_soap("TrayPlate01")
	await apply_soap("TrayPlate02")
	var first: DishBody = await prepare_wiping("TrayPlate01", false, false, true, false)
	var second := game.get_node("PlayableDishes/TrayPlate02") as DishBody
	for dish: DishBody in [first, second]:
		await start_wiping(dish, oil_region(dish))
		await wait_foam(dish, oil_region(dish), RegionState.FOAM_CAPACITY)
		await stop_wiping()
	await change_to_sprayer(false)
	var before: Dictionary = foam_amounts()
	var dirt: Dictionary = amounts()
	await start_spray(first, oil_region(first))
	await wait_rinsed(first, oil_region(first), 0.0)
	await stop_spray()
	foam_unchanged(before, first, oil_region(first).region_id)
	unchanged(dirt)
	check(carry.get_dish_state(second).stain_regions[oil_region(second).region_id].foam_amount == RegionState.FOAM_CAPACITY, "An independently lathered identical plate must retain all its foam while its neighbour is rinsed.")
	# The centre is actual clean ceramic outside every configured footprint.
	camera.look_at(first.to_global(Vector3(0, -0.002, 0)))
	await ticks()
	button(MOUSE_BUTTON_LEFT, true)
	await ticks(3)
	check_held_flow()
	check(carry.contact_region == null, "Bare ceramic must not borrow a neighbouring foam region.")
	before = foam_amounts()
	await ticks(8)
	foam_unchanged(before)
	await stop_spray()
	print("RINSE_INSTANCE_ISOLATION_OK")

func verify_rinse_interruptions() -> void:
	for close: bool in [false, true]:
		var dish: DishBody = await prepare_rinsing(close)
		var region: StainRegionConfig = oil_region(dish)
		var patch: MeshInstance3D = dish.stains.foam_patches[region.region_id]
		var identity: int = patch.get_instance_id()
		for focus_loss: bool in [false, true]:
			await start_spray(dish, region)
			open_pause(focus_loss)
			var before: Dictionary = foam_amounts()
			await frozen_interval()
			foam_unchanged(before)
			await capture_rinsing("paused-" + str(close) + "-" + str(focus_loss))
			resume(true)
			await ticks(8)
			foam_unchanged(before)
			check(not carry.is_using_tool() and not water().flowing, "Explicit resume must not replay old rinsing input.")
			await stop_spray()
		if close:
			for rotation: StringName in [&"game_return", &"game_interact"]:
				await start_spray(dish, region)
				action(rotation, true)
				var before: Dictionary = foam_amounts()
				await ticks(3)
				action(rotation, false)
				await ticks(5)
				foam_unchanged(before)
				check(not water().flowing, "Q/E rotation must cancel old rinsing until a new press.")
				await stop_spray()
			await start_spray(dish, region)
			button(MOUSE_BUTTON_MIDDLE, true)
			var before: Dictionary = foam_amounts()
			await ticks(4)
			button(MOUSE_BUTTON_MIDDLE, false)
			await ticks(4)
			foam_unchanged(before)
			await stop_spray()
			await start_spray(dish, region)
			wheel(true)
			before = foam_amounts()
			await ticks(6)
			foam_unchanged(before)
			await stop_spray()
			await start_spray(dish, region)
			tap(&"game_toggle_close")
			before = foam_amounts()
			await wait_transition()
			foam_unchanged(before)
			check(patch.layers == 1, "F exit must restore the original foam render layer.")
			await pose_at(Vector3(0, 0.03, 1.3), 180, 0)
			tap(&"game_drop")
			await ticks(220)
			foam_unchanged(before)
			await aim(dish)
			tap(&"game_interact")
			await ticks()
			foam_unchanged(before)
			check(carry.selected_dish == dish, "Repick must retain the partially rinsed original dish and state.")
		check(patch.get_instance_id() == identity and patch.visible, "Partial rinsing and lifecycle changes must preserve the original attached foam mesh.")
	await load_game()
	for state: DishState in carry.dish_states.values():
		check(state.get_foam_fraction() == 0.0 and not state.detergent_applied, "New gameplay must reset foam/eligibility without borrowing the previous rinsing state.")
	var viewer := (load("res://Scenes/kitchen-demo.tscn") as PackedScene).instantiate()
	root.add_child(viewer)
	check(viewer.get_node_or_null("DishWashing") == null and viewer.find_children("Stains", "Node3D", true, false).is_empty(), "Independent F6 must remain free of gameplay foam/rinsing.")
	viewer.free()
	print("RINSE_INTERRUPTION_OK")

func verify() -> void:
	await verify_rinse_surfaces()
	await verify_clean_region_rinsing()
	await verify_rinse_time()
	await verify_rinse_refusals()
	await verify_world_rinse_isolation()
	await verify_rinse_interruptions()
	game.free()
	if failures == 0:
		print("FOAM_RINSING_OK")
	quit(0 if failures == 0 else 1)
