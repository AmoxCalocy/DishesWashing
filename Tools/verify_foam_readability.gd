extends "res://Tools/verify_attached_foam.gd"
## Sparse foam readability and authoritative local feedback, using real washing.
## godot --path . --script Tools/verify_foam_readability.gd -- --capture

func capture_readability(name: String) -> void:
	if DisplayServer.get_name() == "headless" or not OS.get_cmdline_user_args().has("--capture"):
		return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png("res://Temp/step31-readable-" + name + ".png") == OK, "A foam readability preview must save.")

func verify_readable_surfaces() -> void:
	for name in ["TrayPlate01", "TrayMug01"]:
		var dish: DishBody = await prepare_oil(name, true)
		var flipped: bool = false
		for region: StainRegionConfig in dish.stain_config.stain_regions:
			if region.surface_id == &"back" and not flipped:
				drag(MOUSE_BUTTON_MIDDLE, Vector2(PI / 0.01, 0))
				await ticks()
				flipped = true
			await start_wiping(dish, region)
			await wait_foam(dish, region, RegionState.FOAM_CAPACITY)
			await stop_wiping()
			var before: Dictionary = amounts()
			var foam_before: Dictionary = foam_amounts()
			if DisplayServer.get_name() != "headless":
				var foam: MeshInstance3D = dish.stains.foam_patches[region.region_id]
				var stain: MeshInstance3D = dish.stains.patches[region.region_id]
				var shown: PackedColorArray = await surface_pixels(dish, region)
				foam.hide()
				var dirt_only: PackedColorArray = await surface_pixels(dish, region)
				stain.hide()
				var ceramic: PackedColorArray = await surface_pixels(dish, region)
				foam.show()
				stain.show()
				var open: int = 0
				var covered: int = 0
				var dirt_samples: int = 0
				var retained_contrast: float = 0.0
				for index in shown.size():
					var a: Color = shown[index]
					var b: Color = dirt_only[index]
					var c: Color = ceramic[index]
					var difference: float = absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b)
					open += int(difference < 0.035)
					covered += int(difference >= 0.035)
					var dirt_vector := Vector3(b.r - c.r, b.g - c.g, b.b - c.b)
					if dirt_vector.length() > 0.035:
						dirt_samples += 1
						var shown_vector := Vector3(a.r - c.r, a.g - c.g, a.b - c.b)
						retained_contrast += clampf(shown_vector.dot(dirt_vector) / dirt_vector.length_squared(), 0.0, 1.0)
				var open_fraction: float = float(open) / float(shown.size())
				var foam_fraction: float = float(covered) / float(shown.size())
				var contrast: float = retained_contrast / float(maxi(dirt_samples, 1))
				check(open_fraction >= 0.5 and foam_fraction >= 0.04, "Even maximum foam must leave real observation gaps while remaining visible: " + str(region.region_id))
				check(dirt_samples > 0 and contrast >= 0.65, "Remaining dirt must retain clear native contrast underneath maximum foam: " + str(region.region_id))
				print("FOAM_READABLE: ", region.region_id, " samples=", shown.size(), " open=", open_fraction, " visible=", foam_fraction, " dirt_contrast=", contrast)
			unchanged(before)
			foam_unchanged(foam_before)
			if region.region_id in [&"front_oil_01", &"back_oil_01", &"inside_bottom_oil", &"inside_wall_oil_01"]:
				await capture_readability(str(region.region_id))

func verify_local_feedback() -> void:
	for close: bool in [false, true]:
		var dish: DishBody = await prepare_oil("TrayPlate01", close)
		var label := game.get_node("GameHUD/ContactStatus") as Label
		check(not label.visible and label.mouse_filter == Control.MOUSE_FILTER_IGNORE, "Local feedback must start hidden and never consume mouse input.")
		for id in [&"front_food_02", &"front_oil_02"]:
			var region: StainRegionConfig
			for candidate: StainRegionConfig in dish.stain_config.stain_regions:
				if candidate.region_id == id:
					region = candidate
			await start_wiping(dish, region)
			var dirty_text: String = "该处仍有油渍" if region.stain_type == StainRegionConfig.Kind.OIL else "该处仍有残渣"
			check(label.visible and label.text == dirty_text, "Actual first-surface feedback must identify the remaining stain kind, independently of foam.")
			await capture_readability("dirty-" + str(close) + "-" + str(id))
			await wait_wiped_amount(dish, region, 0.0)
			await ticks(2)
			check(label.visible and label.text == "该区域已洗净" and carry.get_dish_state(dish).get_cleanliness() < 0.95, "Only the actually cleaned region may report clean; this must not imply the entire dish is qualified.")
			check(root.get_visible_rect().encloses(label.get_global_rect()), "Local feedback must stay fully within the logical viewport.")
			await capture_readability("clean-" + str(close) + "-" + str(id))
			await stop_wiping()
			check(not label.visible, "Releasing use must clear local feedback instead of retaining a stale clean result.")
		var region: StainRegionConfig = dish.stain_config.stain_regions[0]
		await start_wiping(dish, region)
		var progress: DishState = carry.get_dish_state(dish)
		carry.dish_states.erase(dish.instance_id)
		await ticks(3)
		check(label.visible and label.text == "该处状态未知", "Missing authority must never display a false clean state.")
		carry.dish_states[dish.instance_id] = progress
		await ticks(3)
		open_pause(close)
		check(not label.visible, "Menu/focus interruption must immediately hide local feedback.")
		resume(true)
		await ticks(4)
		check(not label.visible and not carry.is_using_tool(), "Resume must not replay old feedback or tool use.")
		await stop_wiping()
		await start_wiping(dish, region)
		if close:
			stroke.enabled = false
		var barrier: StaticBody3D = blocker(Vector3(0, 0, -0.2), Vector3(0.6, 0.6, 0.01))
		await ticks(4)
		check(not label.visible and carry.contact_dish == null, "Real first-surface occlusion must clear local feedback without seeing through a foreground object.")
		barrier.free()
		await stop_wiping()
		print("LOCAL_CLEAN_FEEDBACK_OK: close=", close)

func verify() -> void:
	await verify_readable_surfaces()
	await verify_local_feedback()
	game.free()
	if failures == 0:
		print("FOAM_READABILITY_OK")
	quit(0 if failures == 0 else 1)
