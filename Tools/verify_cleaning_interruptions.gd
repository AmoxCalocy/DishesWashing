extends "res://Tools/verify_foam_rinsing.gd"
## Step 33: one authoritative cleaning chain, interrupted through real inputs.
## godot --headless --path . --script Tools/verify_cleaning_interruptions.gd
## godot --path . --script Tools/verify_cleaning_interruptions.gd -- --capture

func cleaning_state() -> Array:
	return [invariants(), amounts(), foam_amounts()]

func check_cleaning_stopped(before: Array, label: String) -> void:
	check(cleaning_state() == before, label + ": all original dirt, foam, eligibility, wetness, configuration and occupancy must remain unchanged.")
	check(not carry.is_using_tool() and not carry.contact_active and not carry.wetting_contact_active and carry.sponge_scrub_delta == 0.0, label + ": interrupted use must grant no contact or scrub time.")
	check(water().flow_mode != FaucetWater.FlowMode.HELD, label + ": old held-water input must not resume; docked supply remains independent.")

func capture_interruption(label: String) -> void:
	if DisplayServer.get_name() == "headless" or not OS.get_cmdline_user_args().has("--capture"):
		return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png("res://Temp/step33-" + label + ".png") == OK, "An actual interruption preview must save.")

func start_effect(dish: DishBody, region: StainRegionConfig, spraying: bool) -> void:
	var before: Array = cleaning_state()
	if spraying:
		await start_spray(dish, region)
	else:
		await start_wiping(dish, region)
	check(cleaning_state() != before, "A fresh press must actually change original dirt or foam before testing its interruption.")
	check(carry.contact_dish == dish and dish.get_stain_region(carry.contact_point, carry.contact_normal) == region and carry.get_dish_state(dish).detergent_applied and faucet().state.sponge_is_wet, "The full cleaning chain must use actual qualification, wetness and this first-hit region.")

func check_paused_clocks() -> void:
	var phase: float = water().flow_time
	var stream_pose: Transform3D = water().stream.global_transform
	var before: Array = cleaning_state()
	await frozen_interval()
	check(cleaning_state() == before, "Pause must freeze all cleaning state while GUI consumes blocked inputs.")
	check(water().flow_time == phase and water().stream.global_transform.is_equal_approx(stream_pose), "Pause must freeze the original supply clock and stream pose.")

func swap_tools(close: bool) -> Array:
	var original_player_pose: Transform3D = player.global_transform
	var original_camera_pose: Transform3D = camera.transform
	if close:
		tap(&"game_toggle_close")
		await wait_transition()
	var original: CleaningTool = carry.held_tool()
	var original_side: int = 0 if carry.hands[0] != null and carry.hands[0].node == original else 1
	var other: CleaningTool = sponge() if original == water().sprayer else water().sprayer
	# Both hands are occupied, so E aimed at a placed dish returns the tool.
	tap(&"game_interact")
	check(carry.held_tool() == null, "Tool change must first return the original physical tool through E.")
	var before: Array = cleaning_state()
	await ticks()
	check_cleaning_stopped(before, "original tool returned")
	for tool: CleaningTool in [other, original]:
		await aim(tool)
		tap(&"game_interact")
		await ticks(5)
		check(carry.held_tool() == tool and carry.hands[original_side].node == tool, "Physical tool changes must reuse the vacated stable hand.")
		check_cleaning_stopped(before, "changed tool without a new left press")
		if tool == other:
			await pose_at(Vector3(0, 0.03, 0.8), 0, -15)
			tap(&"game_interact")
			await ticks()
			check(carry.held_tool() == null, "Return the intermediate original tool before re-taking the first.")
	# Fixture approach paths may move the observer to return a tool. Recover
	# the same ordinary cup view before checking a fresh surface use.
	player.global_transform = original_player_pose
	player.velocity = Vector3.ZERO
	camera.transform = original_camera_pose
	await ticks()
	if close:
		tap(&"game_toggle_close")
		await wait_transition()
	return before

func interrupt_effect(event: String, close: bool, capture_name: String) -> void:
	var before: Array
	if event in ["esc", "focus"]:
		open_pause(event == "focus")
		before = cleaning_state()
		await check_paused_clocks()
		await capture_interruption(capture_name + "-" + event)
		resume(true)
	elif event == "middle":
		button(MOUSE_BUTTON_MIDDLE, true)
		motion(root.get_visible_rect().size * 0.5, Vector2(3, 1))
		before = cleaning_state()
		await ticks(2)
		button(MOUSE_BUTTON_MIDDLE, false)
	elif event in ["q", "e"]:
		var key: StringName = &"game_return" if event == "q" else &"game_interact"
		action(key, true)
		before = cleaning_state()
		await ticks(2)
		action(key, false)
	elif event == "wheel":
		wheel(true)
		before = cleaning_state()
	elif event == "f":
		tap(&"game_toggle_close")
		check(router.hand_mode == GameInput.HandMode.TRANSITION, "An active cleaning pair must begin a real F transition.")
		before = cleaning_state()
		# Pause before the first tween step in either F direction.
		open_pause(false)
		await check_paused_clocks()
		await capture_interruption(capture_name + "-f-paused")
		resume(true)
		await wait_transition()
		check_cleaning_stopped(before, "completed interrupted F transition")
		tap(&"game_toggle_close")
		await wait_transition()
		check(router.hand_mode == (GameInput.HandMode.CLOSE_UP if close else GameInput.HandMode.CARRYING), "F round trip must recover the original mode without replaying input.")
	elif event == "swap":
		before = await swap_tools(close)
	await ticks(6)
	check_cleaning_stopped(before, event)
	# Mouse packets continue after interruption; movement alone is not a press.
	check(not carry.get("_wetting") and not carry.get("_rotating"), event + ": old wetting and rotation intentions must be cleared.")
	button(MOUSE_BUTTON_LEFT, false)

func verify_cleaning_matrix() -> void:
	var original_rate: int = Engine.physics_ticks_per_second
	var cases: Array[Dictionary] = [
		{"hz": 30, "name": "TrayPlate01", "close": false, "right": false},
		{"hz": 120, "name": "TrayMug01", "close": false, "right": true},
		{"hz": 30, "name": "TrayMug01", "close": true, "right": false},
		{"hz": 120, "name": "TrayPlate01", "close": true, "right": true},
	]
	for fixture: Dictionary in cases:
		Engine.physics_ticks_per_second = fixture.hz
		for spraying: bool in [false, true]:
			var close: bool = fixture.close
			var dish: DishBody = await prepare_oil(fixture.name, close, fixture.right)
			# Both physical tools can reach this ordinary cup front wall. All oil
			# regions used in immersion remain behind their real original surfaces.
			var region: StainRegionConfig = oil_region(dish) if close else dish.stain_config.stain_regions[2 if dish.dish_type == &"mug" else 0]
			if spraying:
				await start_wiping(dish, region)
				await wait_foam(dish, region, 0.8)
				await stop_wiping()
				await change_to_sprayer(close)
				if dish.dish_type == &"mug" and not close:
					await stand(Vector3(dish.global_position.x, 0.03, 0.8))
			# Ordinary rotation and F require a separate actually held dish;
			# the placed surface recipient must stay placed and occupied.
			if not close and carry.held_dish == null:
				await aim(game.get_node("PlayableDishes/TrayPlate02") as DishBody)
				tap(&"game_interact")
				await ticks()
			check(carry.held_count() == 2, "Interruption matrix must own one original dish plus the original tool.")
			var pair: Array = [carry.hands[0].node, carry.hands[1].node]
			var events: Array[String] = ["esc", "focus", "middle"]
			if close:
				events.append_array(["q", "e", "wheel"])
			events.append_array(["f", "swap"])
			var label: String = "%s-%s-%s-%s" % [fixture.name, fixture.hz, close, spraying]
			for event: String in events:
				await start_effect(dish, region, spraying)
				await interrupt_effect(event, close, label)
				check(carry.hands[0].node == pair[0] and carry.hands[1].node == pair[1], "Every interruption must recover the original two identities in their stable hands.")
				print("CLEANING_INTERRUPT_CASE_OK: ", label, " event=", event)
			await start_effect(dish, region, spraying)
			if spraying:
				await stop_spray()
			else:
				await stop_wiping()
			print("CLEANING_CHAIN_RECOVERY_OK: ", label)
	Engine.physics_ticks_per_second = original_rate

func verify_wetting_commit_boundaries() -> void:
	for right: bool in [false, true]:
		for focus_loss: bool in [false, true]:
			await prepare_sponge(right)
			await aim_water()
			button(MOUSE_BUTTON_LEFT, true)
			# There has been intention but no real wetting physics contact yet.
			open_pause(focus_loss)
			var before: Array = cleaning_state()
			await check_paused_clocks()
			check(not faucet().state.sponge_is_wet, "Pause before wetting contact must not grant wetness.")
			resume(true)
			await ticks(6)
			check_cleaning_stopped(before, "wetting before contact")
			button(MOUSE_BUTTON_LEFT, false)
			await aim_water()
			button(MOUSE_BUTTON_LEFT, true)
			await ticks(8)
			check(carry.wetting_contact_active and faucet().state.sponge_is_wet, "A fresh press must genuinely wet the same original sponge after explicit resume.")
			open_pause(focus_loss)
			before = cleaning_state()
			await check_paused_clocks()
			await capture_interruption("wetting-%s-%s" % [right, focus_loss])
			resume(true)
			await ticks(6)
			check_cleaning_stopped(before, "wetting after contact")
			button(MOUSE_BUTTON_LEFT, false)
			print("WETTING_COMMIT_INTERRUPT_OK: right=", right, " focus=", focus_loss)

func pump() -> SoapApplication:
	return game.get_node("SoapApplication") as SoapApplication

func begin_held_pump(during_dose: bool) -> DishBody:
	await load_game()
	var bottle = (game.get_node("WorldCleaningTools") as WorldTools).soap_bottle
	var dish := game.get_node("PlayableDishes/TrayPlate01") as DishBody
	await aim(bottle)
	tap(&"game_interact")
	await ticks()
	await aim(dish)
	button(MOUSE_BUTTON_LEFT, true)
	check(pump().active, "A held left press must start the original pump stroke.")
	if during_dose:
		var budget: int = Engine.physics_ticks_per_second
		while not pump().stream.visible and budget > 0:
			await ticks(1)
			budget -= 1
		check(pump().stream.visible and carry.get_dish_state(dish).detergent_applied, "Post-commit interruption must first reach the real dispensing window.")
	else:
		check(not carry.get_dish_state(dish).detergent_applied, "Pre-commit interruption must begin before any dispensing physics step.")
	return dish

func verify_pump_commit_boundaries() -> void:
	for during_dose: bool in [false, true]:
		for focus_loss: bool in [false, true]:
			var dish: DishBody = await begin_held_pump(during_dose)
			var elapsed: float = pump().elapsed
			var shown: bool = pump().stream.visible
			var animation_at: float = pump().bottle.animation.current_animation_position
			open_pause(focus_loss)
			var before: Array = cleaning_state()
			await check_paused_clocks()
			check(pump().active and pump().elapsed == elapsed and pump().stream.visible == shown and pump().bottle.animation.current_animation_position == animation_at, "Pause must freeze the exact original pump, jet and animation time on either side of the commit boundary.")
			await capture_interruption("pump-%s-%s" % [during_dose, focus_loss])
			resume(true)
			await ticks(10)
			check(cleaning_state() == before and not pump().active and not pump().stream.visible, "Resume must discard the old stroke without granting or undoing detergent.")
			await aim(dish)
			await ticks(8)
			check(cleaning_state() == before and not pump().active, "Still-held left and fresh aiming alone cannot restart an interrupted pump.")
			button(MOUSE_BUTTON_LEFT, false)
			button(MOUSE_BUTTON_LEFT, true)
			check(pump().active, "Only a fresh press may start the next original pump stroke.")
			var budget: int = Engine.physics_ticks_per_second * 2
			while pump().active and budget > 0:
				await ticks(1)
				budget -= 1
			check(not pump().active and carry.get_dish_state(dish).detergent_applied, "The fresh stroke must complete actual qualification normally.")
			await ticks(10)
			check(not pump().active, "A held left button must not queue another stroke after completion.")
			button(MOUSE_BUTTON_LEFT, false)
			print("PUMP_COMMIT_INTERRUPT_OK: applied=", during_dose, " focus=", focus_loss)
	for during_dose: bool in [false, true]:
		var dish: DishBody = await begin_held_pump(during_dose)
		var bottle = pump().bottle
		camera.look_at(bottle.home_point())
		tap(&"game_interact")
		await ticks(8)
		check(carry.held_soap() == null and not pump().active and carry.get_dish_state(dish).detergent_applied == during_dose, "Real E return must cancel the original stroke and preserve exactly the already committed qualification.")
		button(MOUSE_BUTTON_LEFT, false)
	print("PUMP_RETURN_BOUNDARY_OK")

func verify_docked_supply_pause() -> void:
	await load_game()
	await open_supply()
	for focus_loss: bool in [false, true]:
		check(water().flow_mode == FaucetWater.FlowMode.DOCKED, "Fixed supply must actually flow before pause.")
		open_pause(focus_loss)
		var before: Array = cleaning_state()
		await check_paused_clocks()
		resume(true)
		await ticks(8)
		check(cleaning_state() == before and water().flow_mode == FaucetWater.FlowMode.DOCKED, "Explicit resume may restore persistent docked supply, but never passive washing or wetting.")
	print("DOCKED_SUPPLY_INTERRUPT_OK")

func verify() -> void:
	await verify_cleaning_matrix()
	await verify_wetting_commit_boundaries()
	await verify_pump_commit_boundaries()
	await verify_docked_supply_pause()
	game.free()
	if failures == 0:
		print("CLEANING_INTERRUPTION_OK")
	quit(0 if failures == 0 else 1)
