extends "res://Tools/verify_oil_cleaning.gd"
## Step 31: real pumping/wetting/wiping, persistent original-surface foam.
## godot --headless --path . --script Tools/verify_attached_foam.gd
## godot --path . --script Tools/verify_attached_foam.gd -- --capture

const RegionState = preload("res://Scripts/State/stain_region_state.gd")
const FoamHUD = preload("res://Tools/hud_progress_probe.gd")

func foam_amounts() -> Dictionary:
	var result: Dictionary = {}
	for id: StringName in carry.dish_states:
		var regions: Dictionary = {}
		for region: StainRegionState in carry.dish_states[id].stain_regions.values():
			regions[region.region_id] = region.foam_amount
		result[id] = regions
	return result

func foam_unchanged(before: Dictionary, dish: DishBody = null, region_id: StringName = &"") -> void:
	for id: StringName in before:
		for key: StringName in before[id]:
			if dish != null and id == dish.instance_id and key == region_id:
				continue
			check(carry.dish_states[id].stain_regions[key].foam_amount == before[id][key], "Foam must remain local to the one actually wiped region: %s/%s" % [id, key])

func check_foam(dish: DishBody, region: StainRegionConfig) -> void:
	var state: DishState = carry.get_dish_state(dish)
	var progress: StainRegionState = state.stain_regions[region.region_id]
	var patch: MeshInstance3D = dish.stains.foam_patches[region.region_id]
	check(float((patch.material_override as ShaderMaterial).get_shader_parameter("foam_fraction")) == progress.get_foam_fraction() and patch.visible == (progress.foam_amount > 0.0), "The original attached foam material must read the same authoritative regional amount.")
	check(patch.mesh == dish.stains.patches[region.region_id].mesh and patch.transform == Transform3D.IDENTITY and patch.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "Foam must reuse the exact original clipped footprint, stay attached and cast no shadow.")
	var card: Node = FoamHUD.status_card(game, dish)
	check(card != null and card.foam_value.text == "%d%%" % state.get_foam_percent() and is_equal_approx(card.foam_bar.value, state.get_foam_fraction() * 100.0), "The visible foam bar and percentage must use the authoritative weighted fraction.")

func wait_foam(dish: DishBody, region: StainRegionConfig, limit: float) -> void:
	var progress: StainRegionState = carry.get_dish_state(dish).stain_regions[region.region_id]
	var budget: int = Engine.physics_ticks_per_second * 3
	while progress.foam_amount < limit and budget > 0:
		await ticks(1)
		budget -= 1
		if carry.contact_dish != dish or carry.contact_region != region:
			check(false, "Original first-surface wiping contact was lost before generating foam.")
			return
	check(progress.foam_amount >= limit, "Actual effective wiping must build the requested foam amount.")

func capture_foam(name: String) -> void:
	if DisplayServer.get_name() == "headless" or not OS.get_cmdline_user_args().has("--capture"):
		return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png("res://Temp/step31-" + name + ".png") == OK, "An attached-foam preview must save.")

func native_foam_difference(dish: DishBody, region: StainRegionConfig) -> float:
	if DisplayServer.get_name() == "headless":
		return 0.0
	var patch: MeshInstance3D = dish.stains.foam_patches[region.region_id]
	var shown: PackedColorArray = await surface_pixels(dish, region)
	patch.hide()
	var hidden: PackedColorArray = await surface_pixels(dish, region)
	patch.show()
	return rgb_difference(shown, hidden)

func surface_pixels(dish: DishBody, region: StainRegionConfig) -> PackedColorArray:
	# Sparse foam can intentionally leave the centre clear. Sample the original
	# triangles across the entire footprint rather than only its centre pixel.
	await RenderingServer.frame_post_draw
	var rendered: Image = root.get_texture().get_image()
	var scale: Vector2 = Vector2(rendered.get_size()) / root.get_visible_rect().size
	var points: Dictionary[Vector2i, bool] = {}
	var faces: PackedVector3Array = dish.stains.surface_faces[region.region_id]
	for index in range(0, faces.size(), 3):
		for y in 6:
			for x in range(6 - y):
				var local: Vector3 = faces[index] + (faces[index + 1] - faces[index]) * ((float(x) + 0.25) / 5.5) + (faces[index + 2] - faces[index]) * ((float(y) + 0.25) / 5.5)
				var point: Vector2 = camera.unproject_position(dish.to_global(local)) * scale
				points[Vector2i(clampi(roundi(point.x), 0, rendered.get_width() - 1), clampi(roundi(point.y), 0, rendered.get_height() - 1))] = true
	var colors := PackedColorArray()
	for point: Vector2i in points:
		colors.append(rendered.get_pixelv(point))
	return colors

func verify_weighted_foam() -> void:
	# Unequal synthetic weights exercise the aggregation independently of production input.
	var config := DishConfig.new()
	config.dish_type = &"plate"
	for index in 3:
		var region := StainRegionConfig.new()
		region.region_id = StringName("weighted_" + str(index))
		region.initial_amount = float(index + 1) * 10.0
		region.foam_weight = [1.0, 3.0, 0.0][index]
		config.stain_regions.append(region)
	var state := DishState.new(&"foam_fixture", config, &"")
	var first: StainRegionState = state.stain_regions[&"weighted_0"]
	var second: StainRegionState = state.stain_regions[&"weighted_1"]
	var ignored: StainRegionState = state.stain_regions[&"weighted_2"]
	first.foam_amount = 1.0
	ignored.foam_amount = 1.0
	check(state.get_foam_fraction() == 0.25 and state.get_foam_percent() == 25, "Whole-dish foam must use fixed regional capacities and unequal foam weights, independently of dirt amounts.")
	second.foam_amount = 0.5
	check(state.get_foam_fraction() == 0.625 and state.get_foam_percent() == 63, "Weighted foam display must round only after actual aggregation.")
	first.foam_amount = -3.0
	second.foam_amount = 9.0
	check(state.get_foam_fraction() == 0.75 and first.foam_amount == -3.0 and second.foam_amount == 9.0, "Visual reads must clamp each region without mutating state or letting overflow hide other regions.")
	for region: StainRegionState in state.stain_regions.values():
		region.foam_amount = RegionState.FOAM_CAPACITY
		region.remaining_amount = 0.0
	check(state.get_foam_fraction() == 1.0 and state.get_cleanliness() == 1.0 and state.meets_cleanliness_requirement(), "Full foam must not reduce actual cleanliness or its rack gate.")
	for region: StainRegionState in state.stain_regions.values():
		region.foam_weight = 0.0
	check(state.get_foam_fraction() == 0.0, "Zero total foam weight must return zero without division by zero.")
	check(config.stain_regions[0].foam_weight == 1.0 and config.stain_regions[1].initial_amount == 20.0 and RegionState.FOAM_CAPACITY == 1.0, "Runtime foam and weights cannot mutate shared configuration or capacity.")
	print("FOAM_WEIGHTED_OK")

func verify_foam_surfaces() -> void:
	for name in ["TrayPlate01", "TrayMug01"]:
		var dish: DishBody = await prepare_oil(name, true)
		var fixed: Array = invariants()
		var flipped: bool = false
		for region: StainRegionConfig in dish.stain_config.stain_regions:
			if region.surface_id == &"back" and not flipped:
				drag(MOUSE_BUTTON_MIDDLE, Vector2(PI / 0.01, 0))
				await ticks()
				flipped = true
			var before: Dictionary = foam_amounts()
			await point_at_region(dish, region)
			motion(Vector2(50, 50))
			await ticks()
			var preview: bool = region.region_id in [&"front_oil_01", &"back_oil_01", &"inside_bottom_oil", &"inside_wall_oil_01"]
			if preview:
				await capture_foam(str(region.region_id) + "-before")
			await start_wiping(dish, region)
			await wait_foam(dish, region, 0.5)
			await stop_wiping()
			check_foam(dish, region)
			var half_difference: float = await native_foam_difference(dish, region)
			if preview:
				await capture_foam(str(region.region_id) + "-half")
			await start_wiping(dish, region)
			await wait_foam(dish, region, RegionState.FOAM_CAPACITY)
			await ticks(8)
			await stop_wiping()
			foam_unchanged(before, dish, region.region_id)
			check_foam(dish, region)
			check(invariants() == fixed, "Generating foam cannot change identity, eligibility, wetness, supply, initial amounts, weights, slots or shared geometry/configuration.")
			check(dish.stains.foam_patches[region.region_id].layers == ImmersionFocus.FOREGROUND_LAYER, "Foam generated inside immersion must join the same sharp original foreground.")
			var full_difference: float = await native_foam_difference(dish, region)
			if DisplayServer.get_name() != "headless":
				# Dirt also fades between these captures, so contrast against it need
				# not rise in proportion to foam; each draw is isolated independently.
				check(half_difference > 0.001 and full_difference > 0.001, "Both half and full authoritative foam must independently produce visible native foam pixels.")
				print("FOAM_PIXELS: ", region.region_id, " half=", half_difference, " full=", full_difference)
			if preview:
				await capture_foam(str(region.region_id) + "-full")
			print("FOAM_SURFACE_OK: ", region.region_id)
		check(carry.get_dish_state(dish).get_foam_percent() == 100, "Every original region at the unchanged cap must aggregate to exactly 100%.")

func verify_foam_conditions_and_time() -> void:
	var original_rate: int = Engine.physics_ticks_per_second
	for rate: int in [30, 120]:
		Engine.physics_ticks_per_second = rate
		for close: bool in [false, true]:
			for right: bool in [false, true]:
				var dish: DishBody = await prepare_oil("TrayPlate01", close, right)
				var region: StainRegionConfig = oil_region(dish)
				var before: Dictionary = foam_amounts()
				await start_wiping(dish, region)
				var progress: StainRegionState = carry.get_dish_state(dish).stain_regions[region.region_id]
				var start: float = progress.foam_amount
				var frame: int = Engine.get_physics_frames()
				await ticks(rate / 4)
				var seconds: float = float(Engine.get_physics_frames() - frame) / float(rate)
				check(absf(progress.foam_amount - start - seconds) <= 1.0 / 30.0 + 1e-6, "A 60 Hz mouse must generate equal foam per actual second at 30/120 Hz in either mode/hand.")
				await stop_wiping()
				foam_unchanged(before, dish, region.region_id)
				check_foam(dish, region)
				print("FOAM_TIME_OK: hz=", rate, " close=", close, " right=", right)
	Engine.physics_ticks_per_second = original_rate
	for close: bool in [false, true]:
		for wet: bool in [false, true]:
			var dish: DishBody = await prepare_oil("TrayPlate01", close, false, wet, not wet)
			var before: Dictionary = foam_amounts()
			await start_wiping(dish, oil_region(dish))
			await ticks(15)
			await stop_wiping()
			foam_unchanged(before)
		var dish: DishBody = await prepare_oil("TrayPlate01", true)
		var region: StainRegionConfig = oil_region(dish)
		var before: Dictionary = foam_amounts()
		await start_wiping(dish, region, false)
		await ticks(12)
		foam_unchanged(before)
		await capture_foam("stationary")
		await start_wiping(dish, region)
		stroke.enabled = false
		motion(Vector2(1, 1))
		await ticks(3)
		before = foam_amounts()
		await ticks(8)
		foam_unchanged(before)
		await stop_wiping()
	var dish: DishBody = await prepare_oil("TrayPlate01", false)
	var other := game.get_node("PlayableDishes/TrayPlate02") as DishBody
	var before: Dictionary = foam_amounts()
	await start_wiping(other, oil_region(other))
	await ticks(10)
	await stop_wiping()
	foam_unchanged(before)
	# Dish identity and region type must both be authoritative before any foam write.
	var state: DishState = carry.get_dish_state(dish)
	state.instance_id = &"wrong_instance"
	await start_wiping(dish, oil_region(dish))
	await ticks(8)
	await stop_wiping()
	foam_unchanged(before)
	state.instance_id = dish.instance_id
	var progress: StainRegionState = state.stain_regions[oil_region(dish).region_id]
	progress.stain_type = StainRegionConfig.Kind.FOOD_RESIDUE
	await start_wiping(dish, oil_region(dish))
	await ticks(8)
	await stop_wiping()
	foam_unchanged(before)
	progress.stain_type = StainRegionConfig.Kind.OIL
	var barrier: StaticBody3D = blocker(Vector3(0, 0, -0.2), Vector3(0.6, 0.6, 0.01))
	await ticks()
	button(MOUSE_BUTTON_LEFT, true)
	await ticks(10)
	foam_unchanged(before)
	check(not carry.contact_active, "A real foreground must block foam generation on an eligible dish.")
	await stop_wiping()
	barrier.free()
	await stand(Vector3(0, 0.03, 2.8))
	await point_at_region(dish, oil_region(dish))
	button(MOUSE_BUTTON_LEFT, true)
	await ticks(10)
	foam_unchanged(before)
	check(not carry.contact_active, "Foam generation must retain the actual world interaction range.")
	await stop_wiping()
	print("FOAM_CONDITIONS_OK")

func verify_foam_cap_and_repeat() -> void:
	var dish: DishBody = await prepare_cleaning("TrayPlate01", false)
	var region: StainRegionConfig = dish.stain_config.stain_regions[0]
	await start_spray(dish, region)
	await wait_amount(dish, region, 0.0)
	await stop_spray()
	await pose_at(Vector3(0, 0.03, 0.8), 0, -15)
	tap(&"game_interact")
	await ticks()
	await aim_switch()
	tap(&"game_interact")
	await ticks()
	await apply_soap("TrayPlate01")
	dish = await prepare_wiping("TrayPlate01", false, false, true, false)
	var dirt: Dictionary = amounts()
	check(carry.get_dish_state(dish).stain_regions[region.region_id].foam_amount == 0.0 and carry.get_dish_state(dish).stain_regions[region.region_id].remaining_amount == 0.0, "Water must first actually clean this region without creating foam.")
	await start_wiping(dish, region)
	await wait_foam(dish, region, RegionState.FOAM_CAPACITY)
	await stop_wiping()
	unchanged(dirt)
	check_foam(dish, region)
	var before: Dictionary = foam_amounts()
	await start_wiping(dish, region)
	await ticks(40)
	await stop_wiping()
	foam_unchanged(before)
	unchanged(dirt)
	check_foam(dish, region)
	check(carry.get_dish_state(dish).stain_regions[region.region_id].foam_amount == RegionState.FOAM_CAPACITY, "Repeated wiping on clean ceramic must retain its original fixed cap.")
	await pose_at(Vector3(0, 0.03, 0.8), 0, -15)
	tap(&"game_interact")
	await ticks()
	check(carry.held_count() == 0, "The original sponge must return before repumping.")
	for dose in 2:
		await apply_soap("TrayPlate01")
		foam_unchanged(before)
		unchanged(dirt)
	await aim(water().sprayer)
	tap(&"game_interact")
	await open_supply()
	# Step 32 now rinses existing foam; cap/repeat dosing is checked above.
	await start_spray(dish, region)
	await ticks(15)
	await stop_spray()
	foam_unchanged(before, dish, region.region_id)
	check(carry.get_dish_state(dish).stain_regions[region.region_id].foam_amount < RegionState.FOAM_CAPACITY, "Step 32 actual held water must rinse the previously generated foam.")
	unchanged(dirt)
	await capture_foam("spray-rinses-foam")
	print("FOAM_CAP_REPEAT_OK")

func verify_foam_retention() -> void:
	for close: bool in [false, true]:
		var dish: DishBody = await prepare_oil("TrayPlate01", close)
		var region: StainRegionConfig = oil_region(dish)
		await start_wiping(dish, region)
		await wait_foam(dish, region, 0.4)
		await stop_wiping()
		var before: Dictionary = foam_amounts()
		var patch: MeshInstance3D = dish.stains.foam_patches[region.region_id]
		var identity: int = patch.get_instance_id()
		var pose: Transform3D = patch.transform
		if close:
			drag(MOUSE_BUTTON_MIDDLE, Vector2(0.2, 0.1))
			await ticks()
			foam_unchanged(before)
		for focus_loss: bool in [false, true]:
			await start_wiping(dish, region)
			before = foam_amounts()
			open_pause(focus_loss)
			await frozen_interval()
			foam_unchanged(before)
			await capture_foam("paused-" + str(close) + "-" + str(focus_loss))
			resume(true)
			await ticks(10)
			foam_unchanged(before)
			check(not carry.is_using_tool(), "Explicit resume must never replay interrupted foam generation.")
		if close:
			tap(&"game_toggle_close")
			await wait_transition()
			foam_unchanged(before)
			check(patch.layers == 1, "F exit must restore the original foam render layer.")
			await pose_at(Vector3(0, 0.03, 1.3), 180, 0)
			tap(&"game_drop")
			await ticks(220)
			foam_unchanged(before)
			check(dish.location == DishBody.Location.WORLD, "Foam must survive the original dish's actual G fall.")
			await aim(dish)
			tap(&"game_interact")
			await ticks()
			foam_unchanged(before)
			check(carry.selected_dish == dish, "Repick must retain the same foamy original dish.")
		else:
			await pose_at(Vector3(0, 0.03, 0.8), 0, -15)
			tap(&"game_interact")
			await ticks()
			await aim(water().sprayer)
			tap(&"game_interact")
			await ticks()
			foam_unchanged(before)
		check(patch.get_instance_id() == identity and patch.transform == pose and patch.visible, "Mode/tool changes, rotation, pause and repick must retain the exact attached foam mesh and local pose.")
	await load_game()
	for state: DishState in carry.dish_states.values():
		check(state.get_foam_fraction() == 0.0 and not state.detergent_applied, "New gameplay must recreate independent zero foam and no detergent.")
	var viewer := (load("res://Scenes/kitchen-demo.tscn") as PackedScene).instantiate()
	root.add_child(viewer)
	check(viewer.find_children("Stains", "Node3D", true, false).is_empty() and viewer.get_node_or_null("DishWashing") == null, "F6 must not gain gameplay foam meshes or washing.")
	viewer.free()
	print("FOAM_RETENTION_OK")

func verify() -> void:
	verify_weighted_foam()
	await verify_foam_surfaces()
	await verify_foam_conditions_and_time()
	await verify_foam_cap_and_repeat()
	await verify_foam_retention()
	game.free()
	if failures == 0:
		print("ATTACHED_FOAM_OK")
	quit(0 if failures == 0 else 1)
