extends "res://Tools/verify_spray_cleaning.gd"
## Step 27: real wetting + input + original first surfaces; no injected dirt.
## godot --headless --path . --script Tools/verify_sponge_cleaning.gd
## godot --path . --script Tools/verify_sponge_cleaning.gd -- --capture

class StrokeDriver extends Node:
	var viewport: Viewport
	var center: Vector2
	var enabled: bool = false
	var interval: float = 0.0
	var packets: int = 0
	func _ready() -> void:
		process_physics_priority = -1
	func _physics_process(delta: float) -> void:
		if not enabled:
			return
		interval += delta
		# A 60 Hz mouse, independent of the tested 30/120 Hz physics rate.
		while interval + 1e-9 >= 1.0 / 60.0:
			interval -= 1.0 / 60.0
			packets += 1
			var sign_value: float = 1.0 if packets % 2 == 0 else -1.0
			var event := InputEventMouseMotion.new()
			event.position = center + Vector2(sign_value * 0.8, 0)
			event.relative = Vector2(sign_value * 1.6, 0)
			viewport.push_input(event, true)

var stroke: StrokeDriver
var feedback: Array[String] = []

func prepare_wiping(name: String, close: bool, right: bool = false, wet: bool = true, reload: bool = true) -> DishBody:
	if reload:
		await load_game()
	stroke = null
	feedback.clear()
	carry.message_requested.connect(func(message: String) -> void: feedback.append(message))
	var dish := game.get_node("PlayableDishes/" + name) as DishBody
	if right:
		await aim(dish if close else game.get_node("PlayableDishes/TrayPlate02") as Node3D)
		tap(&"game_interact")
		await ticks()
	await aim(sponge())
	tap(&"game_interact")
	await ticks()
	if wet:
		await open_supply()
		await aim_water()
		button(MOUSE_BUTTON_LEFT, true)
		await ticks(8)
		button(MOUSE_BUTTON_LEFT, false)
		await ticks()
		check(faucet().state.sponge_is_wet, "Cleaning must first wet the same original sponge through actual input and visible stream contact.")
		await aim_switch()
		tap(&"game_interact")
		await ticks()
		check(not faucet().state.faucet_is_on, "A persistent wet sponge must clean independently of current supply.")
	if close:
		if not right:
			await aim(dish)
			tap(&"game_interact")
			await ticks()
		await pose_at(Vector3(0, 0.03, 0.9), 0, -15)
		tap(&"game_toggle_close")
		await wait_transition()
	else:
		await stand(Vector3(dish.global_position.x if dish.dish_type == &"mug" else 0.0, 0.03, 0.8))
	check(carry.held_tool() == sponge() and carry.hands[1 if right else 0].node == sponge() and faucet().state.sponge_is_wet == wet, "Wetness, physical identity and stable hand assignment must match the fixture.")
	return dish

func start_wiping(dish: DishBody, region: StainRegionConfig, moving: bool = true) -> void:
	if is_instance_valid(stroke):
		stroke.enabled = false
	var cursor: Vector2 = await point_at_region(dish, region)
	button(MOUSE_BUTTON_LEFT, true)
	if router.hand_mode == GameInput.HandMode.CLOSE_UP and moving:
		if not is_instance_valid(stroke):
			stroke = StrokeDriver.new()
			stroke.viewport = root
			game.add_child(stroke)
		stroke.center = cursor
		stroke.interval = 0.0
		stroke.enabled = true
	await ticks(3)
	check(carry.is_using_tool() and carry.contact_dish == dish, "An actual held left press must target this original dish surface.")
	check(dish.get_stain_region(carry.contact_point, carry.contact_normal) == region, "The shared original first surface must identify the requested region.")

func stop_wiping() -> void:
	if is_instance_valid(stroke):
		stroke.enabled = false
	await stop_spray()

func wait_wiped_amount(dish: DishBody, region: StainRegionConfig, limit: float) -> void:
	var progress: StainRegionState = carry.get_dish_state(dish).stain_regions[region.region_id]
	var budget: int = ceili(region.initial_amount * 2.0 * Engine.physics_ticks_per_second) + 120
	while progress.remaining_amount > limit and budget > 0:
		await ticks(1)
		budget -= 1
		if carry.contact_dish != dish or not carry.is_using_tool():
			check(false, "Real sponge contact was lost before the region could be cleaned.")
			return
	check(progress.remaining_amount <= limit, "Actual wet wiping must reach the requested remaining amount.")

func capture_wiping(name: String) -> void:
	if DisplayServer.get_name() == "headless" or not OS.get_cmdline_user_args().has("--capture"):
		return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png("res://Temp/step27-" + name + ".png") == OK, "A wet-sponge preview must save.")

func verify_wipe_regions() -> void:
	for name in ["TrayPlate01", "TrayMug01"]:
		var dish: DishBody = await prepare_wiping(name, true)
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
			var full_pixels: PackedColorArray = await local_pixels(dish, region)
			var preview: bool = region.region_id in [&"front_food_01", &"back_food_01", &"inside_bottom_food"]
			if preview:
				await capture_wiping(str(region.region_id) + "-before")
			await start_wiping(dish, region)
			if region.stain_type == StainRegionConfig.Kind.OIL:
				await ticks(20)
				await stop_wiping()
				unchanged(before)
				check(feedback.has("油渍需要洗洁精"), "Oil contact must explain its unfulfilled detergent requirement.")
				print("SPONGE_OIL_UNCHANGED: ", region.region_id)
				continue
			await wait_wiped_amount(dish, region, region.initial_amount * 0.5)
			await stop_wiping()
			check_visual(dish, region)
			var half_pixels: PackedColorArray = await local_pixels(dish, region)
			if preview:
				await capture_wiping(str(region.region_id) + "-half")
			await start_wiping(dish, region)
			await wait_wiped_amount(dish, region, 0.0)
			await ticks(5)
			await stop_wiping()
			unchanged(before, dish, region.region_id)
			check_visual(dish, region)
			var clean_pixels: PackedColorArray = await local_pixels(dish, region)
			if not full_pixels.is_empty():
				var full: float = rgb_difference(full_pixels, clean_pixels)
				var half: float = rgb_difference(half_pixels, clean_pixels)
				check(full > 0.01 and half > 0.001 and half < full * 0.8, "Original native pixels must fade with actual wet wiping.")
				print("SPONGE_PIXELS: ", region.region_id, " full=", full, " half=", half)
			if preview:
				await capture_wiping(str(region.region_id) + "-clean")
			print("SPONGE_RESIDUE_CLEAN: ", region.region_id)
		for progress: StainRegionState in state.stain_regions.values():
			check(progress.remaining_amount == (progress.initial_amount if progress.stain_type == StainRegionConfig.Kind.OIL else 0.0) and progress.foam_amount == 0.0, "Wiping must clear residue only, retaining oil, initial amounts and independent foam.")
		check(not state.detergent_applied and not state.meets_cleanliness_requirement(), "Wet residue wiping must not grant detergent or bypass remaining oil/rack rules.")

func verify_dry_and_stationary() -> void:
	for close: bool in [false, true]:
		for right: bool in [false, true]:
			var dish: DishBody = await prepare_wiping("TrayPlate01", close, right, false)
			var region: StainRegionConfig = dish.stain_config.stain_regions[0]
			var before: Dictionary = amounts()
			await start_wiping(dish, region)
			await ticks(20)
			unchanged(before)
			check(feedback.count("海绵需要先在水流中润湿") == 1, "Dry wiping must explain wetting once per continuous attempt.")
			await stop_wiping()
	var dish: DishBody = await prepare_wiping("TrayPlate01", true)
	var region: StainRegionConfig = dish.stain_config.stain_regions[0]
	var before: Dictionary = amounts()
	# Moving over a stain before pressing must not become stored scrub credit.
	await point_at_region(dish, region)
	button(MOUSE_BUTTON_LEFT, true)
	await ticks(10)
	unchanged(before)
	check(not carry.contact_active and feedback.has("按住左键并移动海绵擦洗"), "A stationary immersive sponge must not clean, including stale idle mouse movement.")
	await start_wiping(dish, region)
	await ticks(8)
	check(carry.get_dish_state(dish).stain_regions[region.region_id].remaining_amount < before[dish.instance_id][region.region_id], "Fresh active movement must begin real wet wiping.")
	stroke.enabled = false
	await ticks(2)
	before = amounts()
	await ticks(10)
	unchanged(before)
	check(not carry.contact_active and carry.sponge_scrub_delta == 0.0, "Stopping mouse movement while still holding left must stop all scrub credit.")
	await capture_wiping("stationary")
	await stop_wiping()
	await start_wiping(dish, region)
	stroke.enabled = false
	motion(Vector2(1, 1))
	await ticks(4)
	before = amounts()
	await ticks(8)
	unchanged(before)
	check(not carry.contact_active and feedback.has("请对准餐具表面的污渍"), "Off-surface movement must not clean and must explain the missing target.")
	await stop_wiping()

func verify_wipe_time_and_hands() -> void:
	var original_rate: int = Engine.physics_ticks_per_second
	for rate: int in [30, 120]:
		Engine.physics_ticks_per_second = rate
		for close: bool in [false, true]:
			for right: bool in [false, true]:
				var dish: DishBody = await prepare_wiping("TrayPlate01", close, right)
				var region: StainRegionConfig = dish.stain_config.stain_regions[0]
				var before: Dictionary = amounts()
				var hand: HandItem = carry.hands[1 if right else 0]
				var progress: StainRegionState = carry.get_dish_state(dish).stain_regions[region.region_id]
				var slot: KitchenSlot = registry.find_occupied_slot(dish.instance_id)
				await start_wiping(dish, region, close)
				var start: float = progress.remaining_amount
				var frame: int = Engine.get_physics_frames()
				await ticks(rate / 2)
				var seconds: float = float(Engine.get_physics_frames() - frame) / float(rate)
				var removed: float = start - progress.remaining_amount
				check(absf(removed - 0.5 * seconds) <= 0.5 / 30.0 + 1e-6, "An undosed wet sponge must remove 0.5 residue units per actual second under 30/120 Hz physics, faster than spray.")
				check(carry.hands[1 if right else 0] == hand and (slot == null or slot.state.occupant_id == dish.instance_id), "Wiping must retain original hand, target location and slot occupancy.")
				check(not feedback.has("按住左键并移动海绵擦洗"), "Continuous real movement must not produce stationary hints between mouse packets.")
				await stop_wiping()
				unchanged(before, dish, region.region_id)
				var stopped: Dictionary = amounts()
				await ticks(6)
				unchanged(stopped)
				print("SPONGE_TIME_OK: hz=", rate, " close=", close, " right=", right, " seconds=", seconds, " removed=", removed)
	Engine.physics_ticks_per_second = original_rate
	for right: bool in [false, true]:
		var dish: DishBody = await prepare_wiping("TrayMug01", false, right)
		var region: StainRegionConfig = dish.stain_config.stain_regions[2]
		var before: Dictionary = amounts()
		await point_at_region(dish, region)
		if not right:
			await capture_wiping("world-mug-before")
		await start_wiping(dish, region)
		await wait_wiped_amount(dish, region, 0.0)
		await stop_wiping()
		unchanged(before, dish, region.region_id)
		check_visual(dish, region)
		if not right:
			await capture_wiping("world-mug-clean")

func verify_wipe_interruptions() -> void:
	for close: bool in [false, true]:
		var dish: DishBody = await prepare_wiping("TrayPlate01", close)
		var region: StainRegionConfig = dish.stain_config.stain_regions[0]
		await start_wiping(dish, region)
		if close:
			stroke.enabled = false
		var barrier: StaticBody3D = blocker(Vector3(0, 0, -0.2), Vector3(0.6, 0.6, 0.01))
		await ticks(4)
		var before: Dictionary = amounts()
		await ticks(8)
		unchanged(before)
		check(not carry.contact_active, "A real foreground surface must stop sponge contact and cleaning.")
		barrier.free()
		await stop_wiping()
		if not close:
			await stand(Vector3(0, 0.03, 2.8))
			await point_at_region(dish, region)
			before = amounts()
			button(MOUSE_BUTTON_LEFT, true)
			await ticks(10)
			unchanged(before)
			check(not carry.contact_active, "A distant dish must not receive wet-sponge cleaning.")
			await stop_wiping()
			await stand(Vector3(0, 0.03, 0.8))
		await start_wiping(dish, region)
		await open_pause(close)
		before = amounts()
		await ticks(12)
		unchanged(before)
		await capture_wiping("paused-" + str(close))
		await resume(true)
		await ticks(8)
		unchanged(before)
		check(not carry.is_using_tool() and faucet().state.sponge_is_wet, "Pause/focus resume must preserve wetness but not replay old wiping.")
		await stop_wiping()
		await start_wiping(dish, region)
		if close:
			button(MOUSE_BUTTON_MIDDLE, true)
			before = amounts()
			await ticks(8)
			unchanged(before)
			button(MOUSE_BUTTON_MIDDLE, false)
			await stop_wiping()
			tap(&"game_toggle_close")
			before = amounts()
			await wait_transition()
			unchanged(before)
			await pose_at(Vector3(0, 0.03, 1.3), 180, 0)
			tap(&"game_drop")
			await ticks(220)
			unchanged(before)
			await aim(dish)
			tap(&"game_interact")
			await ticks()
			unchanged(before)
			check(carry.selected_dish == dish, "The same partially wiped original dish must retain progress through G and repick.")
		await stop_wiping()
	await load_game()
	check(not faucet().state.sponge_is_wet, "A fresh gameplay instance must reset the sponge to dry.")
	for state: DishState in carry.dish_states.values():
		check(state.get_cleanliness() == 0.0, "New gameplay must recreate all initial dirt after wiping.")

func verify() -> void:
	await verify_wipe_regions()
	await verify_dry_and_stationary()
	await verify_wipe_time_and_hands()
	await verify_wipe_interruptions()
	game.free()
	if failures == 0:
		print("SPONGE_CLEANING_OK")
	quit(0 if failures == 0 else 1)
