extends "res://Tools/verify_tutorial_unlocks.gd"
## Step 44: cancel preserves frozen originals; confirm uses the common lifecycle.
## godot --headless --path . --script Tools/verify_order_confirmation.gd
## godot --path . --script Tools/verify_order_confirmation.gd -- --capture

func confirmation_snapshot() -> Array:
	var poses: Array = []
	for node: Node3D in game.find_children("*", "Node3D", true, false):
		poses.append([node.get_instance_id(), node.transform])
		if node is RigidBody3D:
			poses.append([node.linear_velocity, node.angular_velocity])
	# Detached motion bodies also live under PlayableDishes; enumerate originals
	# by the session's identity map, not by assuming every child is a DishBody.
	var identities: Array = [faucet().state.sponge_is_wet, faucet().state.faucet_is_on]
	for slot: KitchenSlot in registry.slots.values():
		identities.append(slot.state.occupant_id)
	for dish: DishBody in game._order_dishes.values():
		var state: DishState = carry.get_dish_state(dish)
		identities.append([dish.get_instance_id(), dish.location, state, state.current_slot_id, state.is_held, state.detergent_applied])
	return [poses, identities, amounts(), foam_amounts(), game.state.elapsed_seconds, water().flow_time, game.get_node("ImmersionFocus").focus_amount, carry.hands.duplicate(), reward_records(), game.player_progress.tutorial_completed, game.player_progress.tutorial_skipped]

func request_confirmation(button: Button, label: String) -> void:
	await process_frame
	await process_frame
	click_control(button)
	await process_frame
	await process_frame
	check(game.confirmation.is_open() and router.confirmation_open and paused and not game._replacement_pending, "An unconfirmed action cannot replace or resume this attempt.")
	check(game.confirmation.panel.visible and not game.get_node("GameHUD/Menu").visible and not ui().panel.visible and not ui().result_panel.visible, "Only the confirmation interface may cover the paused kitchen.")
	check(game.confirmation.detail.text.contains("本局清洗进度不会保存") and game.confirmation.cancel_button.has_focus(), "Warn about unsaved attempt progress and default focus to cancel.")
	for control: Control in [game.confirmation.title, game.confirmation.detail, game.confirmation.confirm_button, game.confirmation.cancel_button]:
		check(root.get_visible_rect().encloses(control.get_global_rect()), "Confirmation text and actions must fit within the viewport.")
	if DisplayServer.get_name() != "headless" and OS.get_cmdline_user_args().has("--capture"):
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png("res://Temp/step44-" + label + ".png") == OK, "Save native confirmation pixels.")

func setup_confirmation_case(kind: String) -> void:
	source_order = Session.AFTER_BREAKFAST
	if kind in ["cleaning", "sprayer", "transition"]:
		var dish: DishBody = await prepare_oil("TrayPlate01", true)
		await start_wiping(dish, oil_region(dish))
		await wait_foam(dish, oil_region(dish), 0.3)
		if kind == "sprayer":
			await stop_wiping()
			await change_to_sprayer(true)
			await start_spray(dish, oil_region(dish))
			await ticks(3)
		elif kind == "transition":
			tap(&"game_toggle_close")
			check(router.hand_mode == GameInput.HandMode.TRANSITION, "The confirmation case must freeze a real F transition.")
	else:
		await load_game()
		var dish: DishBody = game.get_node("PlayableDishes/TrayPlate01")
		if kind == "bottle":
			await aim(game.get_node("WorldCleaningTools").soap_bottle)
			tap(&"game_interact")
			await aim(dish)
			click()
			await ticks(4)
			check(game.get_node("SoapApplication").active and carry.held_soap() != null, "Begin with a real held and actively depressed original bottle.")
		else:
			if kind == "partial-rack":
				# Explicit known-clean fixture, then real G placement and E pickup.
				set_remaining_fraction(dish, 0.0)
				for region: StainRegionState in carry.get_dish_state(dish).stain_regions.values():
					region.foam_amount = 0.4
			await aim(dish)
			tap(&"game_interact")
			await ticks()
			if kind == "partial-rack":
				await view_rack(registry.slots[&"Rack_Slot_01"])
				tap(&"game_drop")
				check(game.get_completed_count() == 1, "The fixture's original plate is actually racked before cancellation.")
				await stand(Vector3(0, 0.03, 0.8))
				await aim(game.get_node("PlayableDishes/TrayMug01"))
				tap(&"game_interact")
			elif kind == "falling":
				await pose_at(Vector3(0, 0.03, 1.2), 180, 0)
				tap(&"game_drop")
				await ticks(2)
				check(dish.motion_body.get_parent() != dish, "Include an actual detached free-motion body.")
	open_pause(false)

func verify_cancellation(kind: String) -> void:
	var before: Array = confirmation_snapshot()
	var restart: Button = game.get_node("GameHUD/Menu/Center/Panel/Margin/Rows/Orders/Restart")
	await request_confirmation(restart, kind + "-reset")
	check(confirmation_snapshot() == before, "Opening reset confirmation must not change frozen state: " + kind)
	router.set_interface_open(false)
	router.set_orders_open(true)
	game.get_node("GameHUD")._resume()
	router.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	await frozen_interval()
	check(confirmation_snapshot() == before and game.confirmation.is_open(), "Resume, focus, gameplay and old inputs cannot mutate a pending confirmation: " + kind)
	check(not game.restart_order() and not game.return_to_menu() and not ui().request_settlement(), "Hidden actions cannot replace a pending request or settle behind it.")
	click_control(game.confirmation.cancel_button)
	check(not router.confirmation_open and paused and router.interface_open and game.get_node("GameHUD/Menu").visible, "Cancel returns to pause without resuming gameplay.")
	game.confirmation.confirm_button.pressed.emit()
	check(confirmation_snapshot() == before and not game._replacement_pending, "A stale confirmation after cancel cannot reset any original or record.")
	await request_confirmation(game.get_node("GameHUD/Menu/Center/Panel/Margin/Rows/Orders/MainMenu"), kind + "-exit")
	esc()
	check(not game.confirmation.is_open() and paused and confirmation_snapshot() == before, "Esc cancels exit and preserves the same paused kitchen: " + kind)
	if kind in ["cleaning", "sprayer"]:
		var dirt: Dictionary = amounts()
		var foam: Dictionary = foam_amounts()
		resume(false)
		await ticks(4)
		check_idle()
		check(amounts() == dirt and foam_amounts() == foam and not water().flowing, "Explicit resume after cancel still requires fresh washing input.")
		open_pause(false)
	print("ORDER_CANCEL_PRESERVES_OK: ", kind)

func verify_reset_and_exit(kind: String) -> void:
	await setup_confirmation_case(kind)
	await verify_cancellation(kind)
	var progress: RefCounted = game.player_progress
	var records: Array = reward_records()
	var old_ids: Array[int] = watch_replacement(game)
	await request_confirmation(game.get_node("GameHUD/Menu/Center/Panel/Margin/Rows/Orders/Restart"), kind + "-confirmed-reset")
	await confirm_requested_action()
	await wait_replacement(old_ids, progress)
	bind_game(arrived)
	await ticks(3)
	check_fresh(source_order)
	check(reward_records() == records and progress.tutorial_skipped, "Confirmed reset retains the same run records without awarding or erasing progress.")
	await setup_confirmation_case(kind)
	progress = game.player_progress
	open_pause_if_needed()
	await return_through_button(game.get_node("GameHUD/Menu/Center/Panel/Margin/Rows/Orders/MainMenu"))
	check(not paused and menu.player_progress == progress and progress.points == 0 and progress.completed_orders.is_empty(), "Confirmed exit cleans the old attempt and returns to a responsive menu without rewards.")
	await press_menu(&"Orders")
	await enter_from_menu(&"AfterBreakfast", Session.AFTER_BREAKFAST)
	check(game.player_progress == progress, "Re-entering after exit preserves access and creates fresh original dishes.")
	print("ORDER_CONFIRM_LIFECYCLE_OK: ", kind)

func open_pause_if_needed() -> void:
	if not router.interface_open:
		open_pause(false)

func verify_revalidation_and_skip() -> void:
	source_order = Session.FIRST_WASH
	await load_game()
	open_pause(false)
	var before: Array = confirmation_snapshot()
	var skip: Button = game.get_node("GameHUD/Menu/Center/Panel/Margin/Rows/Orders/SkipTutorial")
	await request_confirmation(skip, "skip")
	click_control(game.confirmation.cancel_button)
	check(confirmation_snapshot() == before and not game.player_progress.tutorial_skipped, "Cancelling skip cannot unlock or consume teaching completion/reward eligibility.")
	await request_confirmation(skip, "revalidate")
	var layout: KitchenLayoutConfig = registry.layout
	registry.layout = layout.duplicate(true)
	registry.layout.slots.clear()
	click_control(game.confirmation.confirm_button)
	check(game.confirmation.is_open() and game.confirmation.error.visible and not game._replacement_pending and not game.player_progress.tutorial_skipped, "Confirm must revalidate changed destinations and retain both request and access records on failure.")
	registry.layout = layout
	click_control(game.confirmation.cancel_button)
	check(confirmation_snapshot() == before, "Cancelling a failed confirmation still preserves the original attempt.")
	await request_confirmation(game.get_node("GameHUD/Menu/Center/Panel/Margin/Rows/Orders/FirstWash"), "switch-same-order")
	click_control(game.confirmation.cancel_button)
	check(confirmation_snapshot() == before, "Selecting the current order cannot bypass reset confirmation.")
	print("ORDER_CONFIRM_REVALIDATION_OK")

func verify() -> void:
	replay_gate = ReplayGate.new()
	root.add_child(replay_gate)
	timing_config = {"mouse_hz": 60}
	for kind: String in ["bottle", "carrying", "cleaning", "partial-rack", "falling", "sprayer", "transition"]:
		await verify_reset_and_exit(kind)
		if failures != 0: break
	if failures == 0:
		await verify_revalidation_and_skip()
	if is_instance_valid(game): game.free()
	if is_instance_valid(menu): menu.free()
	replay_gate.free()
	if failures == 0:
		print("ORDER_CONFIRMATION_OK: cancel/escape preserve frozen originals; reset/exit revalidate and clean up without rewards.")
	quit(0 if failures == 0 else 1)
