extends "res://Tools/verify_rinsing_score.gd"
## Step 40: current-state authorization, immutable receipts and one-time awards.
## godot --headless --path . --script Tools/verify_order_settlement.gd
## godot --path . --script Tools/verify_order_settlement.gd -- --capture

func seed_ready_order(foam: Array) -> void:
	var slots: Array[StringName] = [&"Rack_Slot_01", &"Rack_Slot_02", &"Rack_Cup_Slot_01"]
	for index: int in source_order.items.size():
		var dish: DishBody = game._order_dishes[source_order.items[index].instance_id]
		set_remaining_fraction(dish, 0.0)
		put_fixture(dish, registry.slots[slots[index]])
	seed_scoring_foam(foam)

func reward_records() -> Array:
	return [game.player_progress.points, game.player_progress.completed_orders.duplicate(), game.player_progress.first_rewards_claimed.duplicate()]

func expect_settlement_refused(label: String) -> void:
	var before: Array = reward_records()
	check(game.settle_order().is_empty() and not game.is_settled() and reward_records() == before, "Refusal cannot freeze a result, award points or consume first eligibility: " + label)

func capture_result(label: String) -> void:
	await process_frame
	await process_frame
	var receipt: Dictionary = game.get_settlement_result()
	check(ui().result_panel.visible and not ui().panel.visible and paused and router.orders_open, "The final result must be a separate paused screen, with no overlapping order panel or menu.")
	check(not game.get_node("GameHUD/Menu").visible and not ui().task_panel.visible, "Results hide pause/menu and persistent task overlays.")
	check(ui().result_title.text == receipt.title and ui().result_points.text == "获得 %d 点" % receipt.awarded_points and ui().result_balance.text == "累计点数 %d" % receipt.total_points, "Only the frozen credited result may populate final points and balance.")
	check(ui().result_score.text == "冲洗评分 %.2f / 100" % receipt.score, "The final score must read the receipt rather than live foam.")
	for control: Control in [ui().result_title, ui().result_score, ui().result_details, ui().result_points, ui().result_balance, ui().result_replay, ui().result_next, ui().result_menu]:
		check(root.get_visible_rect().encloses(control.get_global_rect()), "Every result field and scene navigation action must fit inside the viewport.")
	var buttons: Array[Node] = ui().result_panel.find_children("*", "Button", true, false)
	check(buttons.size() == 3, "Results offer only replay, next and main menu, with no kitchen return action.")
	for text_label: Label in ui().result_panel.find_children("*", "Label", true, false):
		check(not text_label.text.contains("取整") and not text_label.text.contains("公式") and not text_label.text.contains("预估"), "Final results show outcomes and award details without algorithms or previews.")
	for text_label: Label in ui().panel.find_children("*", "Label", true, false) + ui().paper_text.get_children():
		check(not text_label.text.contains("冲洗评分") and not text_label.text.contains("点数"), "Ordinary order progress and whiteboard must not gain a score or reward display.")
	if DisplayServer.get_name() != "headless" and OS.get_cmdline_user_args().has("--capture"):
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png("res://Temp/step40-" + label + ".png") == OK, "Save native final settlement pixels.")

func verify_result_stays() -> void:
	var before: Array = [invariants(), amounts(), foam_amounts(), game.state.elapsed_seconds, player.global_transform, camera.global_transform, reward_records(), water().flow_time]
	var receipt: Dictionary = game.get_settlement_result()
	for repeat: int in 3:
		tab_key()
		esc()
		router.set_orders_open(false)
		game.get_node("GameHUD")._resume()
	ui().close_button.pressed.emit()
	router.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	router.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	for name: StringName in [&"game_move_forward", &"game_interact", &"game_drop", &"game_primary", &"game_toggle_close", &"game_tool_none", &"game_tool_sponge", &"game_return"]:
		tap(name)
	motion(Vector2(20, 20), Vector2(300, 180))
	wheel(true)
	await ticks(6)
	check(router.result_open and router.interface_open and router.orders_open and paused and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "Tab, Esc, resume callbacks and focus recovery cannot dismiss or unpause final results.")
	check(ui().result_panel.visible and not ui().panel.visible and not ui().task_panel.visible and not game.get_node("GameHUD/Menu").visible, "Final results cannot reveal the order panel, pause menu or live kitchen HUD.")
	check([invariants(), amounts(), foam_amounts(), game.state.elapsed_seconds, player.global_transform, camera.global_transform, reward_records(), water().flow_time] == before and game.get_settlement_result() == receipt, "Gameplay inputs on results cannot move, pick/drop, wash, advance clocks or change the frozen award.")
	check(router.get_movement_vector() == Vector2.ZERO and router.get_dish_rotation_axis() == 0.0, "Result navigation cannot retain gameplay intentions.")
	print("ORDER_RESULT_LOCK_OK")

func verify_settlement_refusals() -> void:
	source_order = Session.AFTER_BREAKFAST
	await load_game()
	await open_orders()
	expect_settlement_refused("initial dirty tray")
	seed_ready_order([0.0, 0.0, 0.0])
	var dish: DishBody = game.get_node("PlayableDishes/TrayPlate01")
	set_remaining_fraction(dish, 0.051)
	check(carry.get_dish_state(dish).get_cleanliness_percent() == 95, "The refusal fixture must actually display rounded 95 percent.")
	expect_settlement_refused("actual 94.9 percent")
	set_remaining_fraction(dish, 0.05)
	ui().refresh()
	var pose: Transform3D = dish.global_transform
	dish.position.x += 0.01
	expect_settlement_refused("dish moved after the displayed ready state")
	dish.global_transform = pose
	var state: DishState = carry.get_dish_state(dish)
	state.is_held = true
	expect_settlement_refused("picked up before settlement")
	state.is_held = false
	var region: StainRegionState = state.stain_regions.values()[0]
	state.stain_regions.erase(region.region_id)
	expect_settlement_refused("unknown regional authority")
	state.stain_regions[region.region_id] = region
	game.state.order_id = &"wrong"
	expect_settlement_refused("wrong order authority")
	game.state.order_id = source_order.order_id
	var elapsed: float = game.state.elapsed_seconds
	game.state.elapsed_seconds = NAN
	expect_settlement_refused("unknown elapsed time")
	game.state.elapsed_seconds = elapsed
	game._replacement_pending = true
	expect_settlement_refused("old attempt is being replaced")
	game._replacement_pending = false
	check(game.get_order_info().ready and reward_records() == [0, {}, {}], "Every rejected request must preserve a valid attempt and unconsumed reward records.")
	close_orders()
	print("ORDER_SETTLEMENT_REFUSALS_OK")

func verify_frozen_receipt() -> void:
	source_order = Session.AFTER_BREAKFAST
	await load_game()
	await open_orders()
	seed_ready_order([0.0, 0.3, 0.6])
	var dish: DishBody = game.get_node("PlayableDishes/TrayPlate01")
	set_remaining_fraction(dish, 0.05)
	game.state.elapsed_seconds = 83.75
	requests = 0
	ui().settlement_requested.connect(func() -> void:
		requests += 1
		check(ui().request_settlement(), "Reentrant requests must reopen the already committed result.")
	)
	ui().refresh()
	await process_frame
	await process_frame
	var before: Array = [invariants(), amounts(), foam_amounts(), game.state.elapsed_seconds]
	click_control(ui().request_button)
	click_control(ui().request_button)
	var receipt: Dictionary = game.get_settlement_result()
	check(not receipt.is_empty(), "The actual ready button must produce a receipt.")
	if receipt.is_empty():
		return
	check(requests == 1 and reward_records() == [87, {&"after_breakfast": 1}, {&"after_breakfast": true}], "Double-click and reentrancy must credit exactly one first award and one completion.")
	check(receipt.completed == 3 and receipt.total == 3 and receipt.elapsed_seconds == 83.75 and absf(receipt.average_cleanliness - (0.95 + 1.0 + 1.0) / 3.0) < 1e-9, "The snapshot freezes time and actual per-dish average cleanliness.")
	check(is_equal_approx(receipt.score, 70.0) and receipt.base_points == 100 and receipt.first_bonus == 25 and receipt.foam_deduction == 38 and receipt.awarded_points == 87 and receipt.total_points == 87, "The final first reward and deduction must reconcile to the configured combined amount.")
	check([invariants(), amounts(), foam_amounts(), game.state.elapsed_seconds] == before, "Committing rewards must not change dish progress, physical identity, supply, tools or occupancy.")
	await capture_result("mixed-first-result")
	var cells: Array = ui().result_details.get_children()
	check(cells[3].text == "01:23" and cells[5].text == "98.3%" and cells[9].text == "25 点" and cells[11].text == "−38 点", "Final native labels must show captured time, average, applicable bonus and deduction.")
	var leaked: Dictionary = game.get_settlement_result()
	leaked.title = "edited"
	leaked.items[0].cleanliness = 0.0
	check(game.get_settlement_result() == receipt, "Changing a returned dictionary or nested array cannot change the internal receipt.")
	await verify_result_stays()
	set_remaining_fraction(dish, 0.5)
	seed_scoring_foam([1.0, 1.0, 1.0])
	dish.position.x += 0.01
	check(game.settle_order() == receipt and reward_records()[0] == 87, "Later live changes cannot rescore, refund or award a settled attempt.")
	check(ui().request_settlement(), "Repeated result requests must keep the same final screen and receipt.")
	await capture_result("frozen-after-live-changes")
	await verify_result_stays()
	print("ORDER_SETTLEMENT_RECEIPT_OK")

func verify_reward_replays() -> void:
	source_order = Session.AFTER_BREAKFAST
	await load_game()
	await open_orders()
	seed_ready_order([0.0, 0.3, 0.6])
	check(ui().request_settlement(), "The first mixed order must settle.")
	var first: Dictionary = game.get_settlement_result()
	var ledger: RefCounted = game.player_progress
	await change_settled_order(Session.AFTER_BREAKFAST)
	check(game.player_progress == ledger and not game.is_settled() and ledger.points == 87, "Restart owns a fresh attempt while sharing the same run's credited progress.")
	await open_orders()
	seed_ready_order([0.0, 0.0, 0.0])
	check(ui().request_settlement(), "A genuinely new repeat attempt can settle again.")
	var repeat: Dictionary = game.get_settlement_result()
	check(not repeat.first_completion and repeat.first_bonus == 0 and repeat.awarded_points == 100 and repeat.total_points == 187 and ledger.completed_orders[&"after_breakfast"] == 2, "Replay earns only base reward and records one additional completion.")
	await capture_result("repeat-full-rinsed")
	await change_settled_order(Session.FIRST_WASH)
	source_order = Session.FIRST_WASH
	await open_orders()
	seed_ready_order([0.0])
	check(ui().request_settlement(), "The other formal order has independent first eligibility.")
	var tutorial: Dictionary = game.get_settlement_result()
	check(tutorial.first_completion and tutorial.first_bonus == 20 and tutorial.awarded_points == 50 and tutorial.total_points == 237 and ledger.completed_orders[&"first_wash"] == 1, "A different order receives only its own first extra reward.")
	await capture_result("tutorial-first-result")
	check(first.total_points == 87 and first.awarded_points == 87, "Old receipt totals remain frozen while the run balance grows.")
	await load_game()
	check(game.player_progress != ledger and reward_records() == [0, {}, {}], "A new gameplay root without shared progress starts fresh until file persistence is implemented.")
	print("ORDER_SETTLEMENT_REPLAY_OK")

func verify_zero_award() -> void:
	source_order = Session.AFTER_BREAKFAST
	await load_game()
	await open_orders()
	seed_ready_order([1.0, 1.0, 1.0])
	check(ui().request_settlement(), "Maximum foam must not block a qualified, currently racked order.")
	var receipt: Dictionary = game.get_settlement_result()
	check(receipt.score == 0.0 and receipt.awarded_points == 0 and receipt.foam_deduction == 125 and reward_records() == [0, {&"after_breakfast": 1}, {&"after_breakfast": true}], "Even a zero-point success records completion and consumes that first award once.")
	await capture_result("full-foam-zero-award")
	await change_settled_order(Session.AFTER_BREAKFAST)
	await open_orders()
	seed_ready_order([0.0, 0.0, 0.0])
	check(ui().request_settlement() and game.get_settlement_result().awarded_points == 100 and not game.get_settlement_result().first_completion, "Rinsing a later replay cannot reclaim a first reward already settled with zero points.")
	await verify_result_stays()
	print("ORDER_SETTLEMENT_ZERO_OK")

func verify_real_settlement() -> void:
	source_order = Session.FIRST_WASH
	var dish: DishBody = await prepare_oil("TrayPlate01", true)
	var flipped: bool = false
	for region: StainRegionConfig in dish.stain_config.stain_regions:
		if region.surface_id == &"back" and not flipped:
			drag(MOUSE_BUTTON_MIDDLE, Vector2(PI / 0.01, 0))
			await ticks()
			flipped = true
		await start_wiping(dish, region)
		await wait_wiped_amount(dish, region, 0.0)
		await stop_wiping()
	check(carry.get_dish_state(dish).get_cleanliness() == 1.0 and carry.get_dish_state(dish).get_foam_fraction() == 1.0, "This case must clean every original front/back region through actual sponge input.")
	drag(MOUSE_BUTTON_MIDDLE, Vector2(PI / 0.01, 0))
	await ticks()
	await change_to_sprayer(true)
	flipped = false
	for region: StainRegionConfig in dish.stain_config.stain_regions:
		if region.surface_id == &"back" and not flipped:
			drag(MOUSE_BUTTON_MIDDLE, Vector2(PI / 0.01, 0))
			await ticks()
			flipped = true
		await start_spray(dish, region)
		await wait_rinsed(dish, region, 0.0)
		await stop_spray()
	check(carry.get_dish_state(dish).get_foam_fraction() == 0.0, "The original held sprayer must actually rinse every region to exact zero.")
	tap(&"game_toggle_close")
	await wait_transition()
	var slot: KitchenSlot = registry.slots[&"Rack_Slot_01"]
	await view_rack(slot)
	tap(&"game_drop")
	check(game.get_completed_count() == 1, "Actual G must rack the same clean original.")
	await aim(dish)
	tap(&"game_interact")
	await ticks()
	await open_orders()
	check(not ui().request_settlement() and reward_records() == [0, {}, {}], "Actual E repick before settlement revokes eligibility and preserves all first rewards.")
	close_orders()
	await view_rack(slot)
	tap(&"game_drop")
	await ticks()
	await open_orders()
	click_control(ui().request_button)
	var receipt: Dictionary = game.get_settlement_result()
	check(not receipt.is_empty() and receipt.score == 100.0 and receipt.average_cleanliness == 1.0 and receipt.awarded_points == 50 and receipt.foam_deduction == 0, "A real fully washed, rinsed and currently racked order earns full first reward.")
	await capture_result("real-full-wash-result")
	await verify_result_stays()
	check(game.get_completed_count() == 1 and game.settle_order() == receipt and reward_records()[0] == 50, "The completed original stays racked and the credited full-wash receipt remains unchanged.")
	print("ORDER_SETTLEMENT_REAL_OK")

func verify() -> void:
	replay_gate = ReplayGate.new()
	root.add_child(replay_gate)
	timing_config = {"mouse_hz": 60}
	await verify_settlement_refusals()
	await verify_frozen_receipt()
	await verify_reward_replays()
	await verify_zero_award()
	await verify_real_settlement()
	game.free()
	replay_gate.free()
	if failures == 0:
		print("ORDER_SETTLEMENT_OK: current real rack/95% authorization, copied frozen receipt, one-time first/base awards, run progress across replay, final UI and actual complete wash/rinse/G/E.")
	quit(0 if failures == 0 else 1)
