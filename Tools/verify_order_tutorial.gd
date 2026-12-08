extends "res://Tools/verify_menu_flow.gd"
## Step 42: real input/actions complete a fresh single-plate lesson, no dirt seeding.
## godot --headless --path . --script Tools/verify_order_tutorial.gd
## godot --path . --script Tools/verify_order_tutorial.gd -- --capture

const Lesson = preload("res://Scripts/Orders/order_tutorial.gd")

func lesson() -> Lesson:
	return game.tutorial as Lesson

func checkpoint(expected: Lesson.Step) -> bool:
	await ticks(2)
	var valid: bool = lesson() != null and lesson().step == expected
	check(valid, "Real action must reach tutorial stage %s; actual=%s" % [Lesson.Step.keys()[expected], Lesson.Step.keys()[lesson().step] if lesson() != null else "missing"])
	if not valid:
		print("TUTORIAL_FEEDBACK: ", messages.slice(-4))
		return false
	if expected != Lesson.Step.DONE:
		check(lesson().panel.visible and lesson().heading.text == "新手教学 · %d/%d" % [expected + 1, Lesson.Step.DONE], "Exactly the current lesson must be visible while playing.")
		check(root.get_visible_rect().encloses(lesson().panel.get_global_rect()), "The current teaching card must fit in the viewport: %s in %s" % [lesson().panel.get_global_rect(), root.get_visible_rect()])
		check(not lesson().panel.get_global_rect().intersects(ui().task_panel.get_global_rect()), "The current teaching card cannot cover the task list.")
		var cards: Control = game.get_node("GameHUD/Cleanliness")
		if cards.visible:
			check(not lesson().panel.get_global_rect().intersects(cards.get_global_rect()), "The current teaching card cannot cover cleanliness/foam information.")
		for control: Control in [lesson().panel] + lesson().panel.find_children("*", "Control", true, false):
			check(control.mouse_filter == Control.MOUSE_FILTER_IGNORE, "Tutorial guidance cannot intercept gameplay or tool input.")
	if DisplayServer.get_name() != "headless" and OS.get_cmdline_user_args().has("--capture"):
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png("res://Temp/step42-" + str(expected) + ".png") == OK, "Save native lesson pixels.")
	print("TUTORIAL_STAGE_OK: ", Lesson.Step.keys()[expected])
	return true

func change_tutorial_tool(kind: ToolState.Tool) -> void:
	if router.hand_mode == GameInput.HandMode.CLOSE_UP:
		tap(&"game_toggle_close")
		await wait_transition()
	await pose_at(Vector3(0, 0.03, 0.8), 0, -15)
	var held: CleaningTool = carry.held_tool()
	if held != null:
		camera.look_at(held.home_pose.origin)
		await ticks()
		tap(&"game_interact")
		await ticks()
	check(carry.held_tool() == null, "Changing tutorial tools must return the original without losing the dish.")
	await aim(sponge() if kind == ToolState.Tool.SPONGE else water().sprayer)
	tap(&"game_interact")
	await ticks()
	if not faucet().state.faucet_is_on:
		await open_supply()
	if carry.selected_dish != null:
		await pose_at(Vector3(0, 0.03, 0.9), 0, -15)
		tap(&"game_toggle_close")
		await wait_transition()

func verify_lesson(from_current: bool = false) -> void:
	source_order = Session.FIRST_WASH
	if from_current:
		# Reuse the real menu-launched attempt and its shared run progress.
		await stand(Vector3(0, 0.03, 0.8))
	else:
		await load_game()
	carry.message_requested.connect(func(message: String) -> void: messages.append(message))
	if not await checkpoint(Lesson.Step.WALK): return
	# Input intentions and paused movement do not constitute successful actions.
	open_pause(false)
	action(&"game_move_right", true)
	motion(Vector2(400, 300), Vector2(100, 0))
	await ticks(8)
	check(lesson().step == Lesson.Step.WALK and not lesson().panel.visible, "Paused input cannot progress or cover the pause menu with a lesson.")
	resume(false)
	await ticks()
	action(&"game_move_right", true)
	await ticks(22)
	action(&"game_move_right", false)
	if not await checkpoint(Lesson.Step.LOOK): return
	motion(Vector2(400, 300), Vector2.ZERO)
	motion(Vector2(400, 300), Vector2(100, 0))
	if not await checkpoint(Lesson.Step.PICKUP): return
	var dish: DishBody = game.get_node("PlayableDishes/TrayPlate01")
	await stand(Vector3(0, 0.03, 3.4))
	await aim(dish)
	tap(&"game_interact")
	check(lesson().step == Lesson.Step.PICKUP and carry.held_count() == 0, "An out-of-range pickup cannot count as the tutorial interaction.")
	await stand(Vector3(0, 0.03, 0.8))
	await aim(dish)
	tap(&"game_interact")
	if not await checkpoint(Lesson.Step.DROP): return
	await view_rack(registry.slots[&"Rack_Slot_01"])
	tap(&"game_drop")
	check(lesson().step == Lesson.Step.DROP and carry.selected_dish == dish, "A refused dirty rack placement cannot count as gravity release.")
	await pose_at(Vector3(0, 0.03, 1.2), 180, 0)
	tap(&"game_drop")
	if not await checkpoint(Lesson.Step.RACK_LOOK): return
	await ticks(85)
	check(dish.location == DishBody.Location.WORLD and dish.motion_body.get_parent() != dish, "The lesson really released the original plate into independent gravity.")
	await view_rack(registry.slots[&"Rack_Slot_01"])
	motion(root.get_visible_rect().size * 0.5, Vector2(1, 0))
	if not await checkpoint(Lesson.Step.FAUCET): return
	await stand(Vector3(0, 0.03, 0.8))
	await open_supply()
	if not await checkpoint(Lesson.Step.WET): return
	await aim(sponge())
	tap(&"game_interact")
	await ticks()
	await aim_water()
	button(MOUSE_BUTTON_LEFT, true)
	await ticks(8)
	button(MOUSE_BUTTON_LEFT, false)
	if not await checkpoint(Lesson.Step.SOAP_PICKUP): return
	check(faucet().state.sponge_is_wet, "Only actual original sponge/water contact completed wetting.")
	await pose_at(Vector3(0, 0.03, 0.8), 0, -15)
	camera.look_at(sponge().home_pose.origin)
	await ticks()
	tap(&"game_interact")
	await ticks()
	var bottle: Node3D = game.get_node("WorldCleaningTools").soap_bottle
	await aim(bottle)
	tap(&"game_interact")
	if not await checkpoint(Lesson.Step.DOSE): return
	check(carry.held_count() == 1 and carry.held_soap() == bottle, "The teaching never requires holding a bottle and plate together.")
	await stand(Vector3(dish.global_position.x, 0.03, dish.global_position.z - 0.6))
	await aim(dish)
	click()
	check(game.get_node("SoapApplication").active, "Pause must interrupt an actual original pump stroke.")
	await ticks(4)
	check(lesson().step == Lesson.Step.DOSE, "Starting a pump animation is insufficient before its validated dispensing window.")
	open_pause(false)
	await ticks(10)
	check(lesson().step == Lesson.Step.DOSE and not lesson().panel.visible, "Paused pumping cannot dispense or progress the lesson.")
	resume(false)
	await ticks()
	await aim(dish)
	click()
	await ticks(35)
	if not await checkpoint(Lesson.Step.SOAP_RETURN): return
	await stand(Vector3(0, 0.03, 0.8))
	camera.look_at(bottle.home_point())
	await ticks()
	tap(&"game_interact")
	if not await checkpoint(Lesson.Step.WORLD_WIPE): return
	await aim(sponge())
	tap(&"game_interact")
	await ticks()
	# Use the currently upward original surface after its real gravity settling.
	var visible_region: StainRegionConfig
	for region: StainRegionConfig in dish.stain_config.stain_regions:
		if (dish.global_basis * region.surface_normal).y > 0.6:
			visible_region = region
			break
	check(visible_region != null, "The fallen original plate must have a reachable upward face.")
	if visible_region == null: return
	await stand(Vector3(dish.global_position.x, 0.03, dish.global_position.z - 0.6))
	await start_wiping(dish, visible_region)
	await ticks(15)
	await stop_wiping()
	if not await checkpoint(Lesson.Step.CLOSE): return
	await aim(dish)
	tap(&"game_interact")
	await ticks()
	await pose_at(Vector3(0, 0.03, 0.9), 0, -15)
	tap(&"game_toggle_close")
	await wait_transition()
	if not await checkpoint(Lesson.Step.RESIDUE): return
	await change_tutorial_tool(ToolState.Tool.SPRAYER)
	var food: StainRegionConfig = dish.stain_config.stain_regions[0]
	await start_spray(dish, food)
	await wait_amount(dish, food, 0.0)
	await stop_spray()
	if not await checkpoint(Lesson.Step.OIL): return
	await change_tutorial_tool(ToolState.Tool.SPONGE)
	await start_wiping(dish, oil_region(dish))
	await wait_wiped_amount(dish, oil_region(dish), 0.0)
	await stop_wiping()
	if not await checkpoint(Lesson.Step.ROTATE): return
	drag(MOUSE_BUTTON_MIDDLE, Vector2(PI / 0.01, 0))
	if not await checkpoint(Lesson.Step.CLEAN_ALL): return
	# Inspect both original faces; all remaining state is cleared through real tools.
	await change_tutorial_tool(ToolState.Tool.SPRAYER)
	for back: bool in [true, false]:
		for region: StainRegionConfig in dish.stain_config.stain_regions:
			if region.stain_type == StainRegionConfig.Kind.FOOD_RESIDUE and (region.surface_id == &"back") == back:
				await start_spray(dish, region)
				await wait_amount(dish, region, 0.0)
				await stop_spray()
		if back:
			drag(MOUSE_BUTTON_MIDDLE, Vector2(PI / 0.01, 0))
			await ticks()
	await change_tutorial_tool(ToolState.Tool.SPONGE)
	for back: bool in [false, true]:
		for region: StainRegionConfig in dish.stain_config.stain_regions:
			if region.stain_type == StainRegionConfig.Kind.OIL and (region.surface_id == &"back") == back:
				await start_wiping(dish, region)
				await wait_wiped_amount(dish, region, 0.0)
				await stop_wiping()
		if not back:
			drag(MOUSE_BUTTON_MIDDLE, Vector2(PI / 0.01, 0))
			await ticks()
	if not await checkpoint(Lesson.Step.FOAM): return
	check(carry.get_dish_state(dish).get_cleanliness() == 1.0, "All original front/back dirt was removed by actual washing.")
	await change_tutorial_tool(ToolState.Tool.SPRAYER)
	for back: bool in [true, false]:
		for region: StainRegionConfig in dish.stain_config.stain_regions:
			if (region.surface_id == &"back") == back:
				await start_spray(dish, region)
				await wait_rinsed(dish, region, 0.0)
				await stop_spray()
		if back:
			drag(MOUSE_BUTTON_MIDDLE, Vector2(PI / 0.01, 0))
			await ticks()
	if not await checkpoint(Lesson.Step.RACK): return
	tap(&"game_toggle_close")
	await wait_transition()
	await view_rack(registry.slots[&"Rack_Slot_01"])
	tap(&"game_drop")
	if not await checkpoint(Lesson.Step.SETTLE): return
	await open_orders()
	click_control(ui().request_button)
	await ticks()
	check(lesson().step == Lesson.Step.DONE and not lesson().panel.visible and game.is_settled(), "Only actual successful final settlement finishes the lesson and hides its hint.")
	check(game.get_settlement_result().awarded_points == 50, "Teaching completion uses the existing one-time settlement reward.")
	await verify_result_stays()
	print("TUTORIAL_REAL_LESSON_OK")

func verify_replay_and_scope() -> void:
	var old_tutorial: int = lesson().get_instance_id()
	var old_panel: int = lesson().panel.get_instance_id()
	await change_settled_order(Session.FIRST_WASH)
	check(not is_instance_id_valid(old_tutorial) and not is_instance_id_valid(old_panel) and lesson().step == Lesson.Step.WALK, "Replay frees the old guide/UI and starts a new lesson while retaining run rewards.")
	check(game.player_progress.points == 50 and game.player_progress.completed_orders[&"first_wash"] == 1, "A fresh lesson cannot reset or award completed progress.")
	open_pause(false)
	await return_through_button(game.get_node("GameHUD/Menu/Center/Panel/Margin/Rows/Orders/MainMenu"))
	await press_menu(&"Orders")
	await enter_from_menu(&"AfterBreakfast", Session.AFTER_BREAKFAST)
	check(game.tutorial == null and not game.has_node("GameHUD/TutorialHint"), "The free two-plate/mug order must not own the first-wash guide.")
	print("TUTORIAL_REPLAY_SCOPE_OK")

func fixture_stage(value: Lesson.Step) -> void:
	# Explicit boundary fixture only; the full lesson above never assigns a step.
	lesson().step = value
	lesson()._entered_frame = Engine.get_physics_frames()
	lesson()._wash_armed = false
	lesson()._wet_armed = false
	lesson()._close_armed = false
	lesson()._rotation_armed = false
	lesson()._refresh_hint()
	await ticks(3)
	check(root.get_visible_rect().encloses(lesson().panel.get_global_rect()), "Recovery hints must also fit without clipping.")

func verify_early_and_known_states() -> void:
	source_order = Session.FIRST_WASH
	var dish: DishBody = await prepare_oil("TrayPlate01", true)
	check(lesson().step == Lesson.Step.WALK and carry.get_dish_state(dish).detergent_applied and faucet().state.sponge_is_wet, "Real early dosing, wetting, pickup and immersion cannot skip the current movement lesson.")
	var state: DishState = carry.get_dish_state(dish)
	for region: StainRegionState in state.stain_regions.values():
		region.remaining_amount = 0.0
		region.foam_amount = 0.0
	for stage: Lesson.Step in [Lesson.Step.WET, Lesson.Step.DOSE, Lesson.Step.CLOSE, Lesson.Step.RESIDUE, Lesson.Step.OIL, Lesson.Step.CLEAN_ALL, Lesson.Step.FOAM, Lesson.Step.RACK]:
		await fixture_stage(stage)
		await ticks(6)
		check(lesson().step == stage, "Known wet/soap/clean/foam/held state alone must not auto-complete a lesson: " + Lesson.Step.keys()[stage])
	# Fresh validated actions can confirm work already done, without restoring dirt.
	await fixture_stage(Lesson.Step.OIL)
	var region: StainRegionConfig = oil_region(dish)
	await start_wiping(dish, region, false)
	await ticks(6)
	check(lesson().step == Lesson.Step.OIL, "An idle close sponge cannot confirm even a previously clean oil surface.")
	await stop_wiping()
	await start_wiping(dish, region)
	await ticks(6)
	await stop_wiping()
	check(lesson().step == Lesson.Step.ROTATE and state.get_cleanliness() == 1.0, "A fresh valid wipe confirms early-clean oil without creating dirt or losing progress.")
	for progress: StainRegionState in state.stain_regions.values():
		progress.foam_amount = 0.0
	await fixture_stage(Lesson.Step.FOAM)
	await ticks(5)
	check(lesson().step == Lesson.Step.FOAM, "Holding a wet sponge cannot complete rinsing through a cached zero-foam value.")
	await change_tutorial_tool(ToolState.Tool.SPRAYER)
	await start_spray(dish, region)
	await ticks(5)
	await stop_spray()
	check(lesson().step == Lesson.Step.RACK, "A fresh actual sprayer contact confirms already rinsed surfaces.")
	print("TUTORIAL_EARLY_KNOWN_STATE_OK")

func verify() -> void:
	replay_gate = ReplayGate.new()
	root.add_child(replay_gate)
	timing_config = {"mouse_hz": 60}
	await verify_lesson()
	if failures == 0:
		await verify_replay_and_scope()
	if failures == 0:
		await verify_early_and_known_states()
	game.free()
	replay_gate.free()
	if failures == 0:
		print("ORDER_TUTORIAL_OK: real walk/look/pick/drop/water/wet/pump/wash/rotate/rinse/rack/settle and paused/invalid input.")
	quit(0 if failures == 0 else 1)
