extends "res://Tools/verify_order_interface.gd"
## Step 39: internal foam scoring and reward flooring; no pre-settlement display.
## godot --headless --path . --script Tools/verify_rinsing_score.gd
## godot --path . --script Tools/verify_rinsing_score.gd -- --capture

func seed_scoring_foam(fractions: Array) -> void:
	# Explicit arithmetic fixtures; actual pumping/wiping/rinsing is tested below.
	for index: int in source_order.items.size():
		var progress: DishState = game.state.dishes[source_order.items[index].instance_id]
		for region: StainRegionState in progress.stain_regions.values():
			region.foam_amount = fractions[index]

func expect_score(score: float, regular: int, first: int) -> void:
	var result: Dictionary = game.get_rinsing_preview()
	check(not result.is_empty(), "Known current authority must produce a rinsing preview.")
	if result.is_empty():
		return
	check(absf(result.score - score) < 1e-9 and result.regular_points == regular and result.first_points == first, "Expected score/rewards %s/%d/%d, got %s." % [score, regular, first, result])
	check(result.items.size() == source_order.items.size(), "Only formal order dishes contribute to the equal-per-dish average.")
	check(result.regular_deduction + regular == result.base and result.first_deduction + first == result.base + result.first_bonus, "Calculated deductions and awards must reconcile with configured totals.")
	check(game.get_order_info().rinsing == result, "Shared order reads retain the same unrounded internal calculation.")

func capture_scoring(label: String) -> void:
	ui().refresh()
	await process_frame
	await process_frame
	for control: Control in [ui().title, ui().summary, ui().table, ui().feedback, ui().request_button, ui().close_button]:
		check(root.get_visible_rect().encloses(control.get_global_rect()), "Order progress and actions must fit inside the viewport.")
	check(ui().panel.find_child("RewardPreview", true, false) == null, "The order panel must not create a reward preview.")
	for text_label: Label in ui().panel.find_children("*", "Label", true, false) + ui().paper_text.get_children():
		for hidden_text: String in ["评分", "奖励", "预估", "预计", "点数", "扣减"]:
			check(not text_label.text.contains(hidden_text), "Scores and rewards must be absent from the live order panel and whiteboard until final settlement.")
	if DisplayServer.get_name() != "headless" and OS.get_cmdline_user_args().has("--capture"):
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png("res://Temp/step39-" + label + ".png") == OK, "Save native scoring preview pixels.")

func verify_score_math() -> void:
	source_order = Session.AFTER_BREAKFAST
	await load_game()
	await open_orders()
	for fixture: Array in [
		[[0.0, 0.0, 0.0], 100.0, 100, 125, "fully-rinsed"],
		[[0.0, 0.3, 0.6], 70.0, 70, 87, "mixed-70"],
		[[1.0, 1.0, 1.0], 0.0, 0, 0, "full-foam"],
		[[0.9, 0.9, 0.9], 10.0, 10, 12, "ten-percent"],
		[[0.30001, 0.30001, 0.30001], 69.999, 69, 87, "below-integer"],
		[[0.29999, 0.29999, 0.29999], 70.001, 70, 87, "above-integer"],
		[[-1.0, 2.0, 0.0], 200.0 / 3.0, 66, 83, "bounded"]
	]:
		seed_scoring_foam(fixture[0])
		var before: Array = [invariants(), amounts(), foam_amounts(), game.state.elapsed_seconds]
		for repeat: int in 3:
			expect_score(fixture[1], fixture[2], fixture[3])
		check([invariants(), amounts(), foam_amounts(), game.state.elapsed_seconds] == before, "Score reads cannot mutate dirt, foam, capacity, qualification, configuration, occupancy, tools or time.")
		await capture_scoring(fixture[4])
	seed_scoring_foam([0.0, 0.0, 0.0])
	var dish: DishBody = game.get_node("PlayableDishes/TrayPlate01")
	var progress: DishState = carry.get_dish_state(dish)
	var regions: Array = progress.stain_regions.values()
	for region: StainRegionState in regions:
		region.foam_weight = 0.0
	regions[0].foam_weight = 3.0
	regions[0].foam_amount = 1.0
	regions[1].foam_weight = 1.0
	expect_score(75.0, 75, 93)
	check(is_equal_approx(game.get_rinsing_preview().items[0].score, 25.0), "Unequal regional weights are resolved within the dish before equal-per-dish averaging.")
	regions[0].foam_weight = 0.0
	regions[1].foam_weight = 0.0
	expect_score(100.0, 100, 125)
	for region: StainRegionConfig in dish.stain_config.stain_regions:
		progress.stain_regions[region.region_id].foam_weight = region.foam_weight
	seed_scoring_foam([0.0, 0.3, 0.6])
	var original: Dictionary = game.get_rinsing_preview()
	set_remaining_fraction(dish, 0.0)
	progress.detergent_applied = true
	progress.is_held = true
	game.state.dishes[&"background_fixture"] = DishState.new(&"background_fixture", dish.stain_config, &"")
	check(game.get_rinsing_preview() == original, "Dirt, handling, detergent and extra background identities cannot change the scoring denominator.")
	game.state.dishes.erase(&"background_fixture")
	progress.is_held = false
	var region: StainRegionState = regions[0]
	progress.stain_regions.erase(region.region_id)
	check(game.get_rinsing_preview().is_empty(), "Missing regional authority must stay unknown instead of becoming full score.")
	ui().refresh()
	check(ui().info.items[0].cleanliness == -1 and ui().info.items[0].foam == -1, "Unknown regional authority must remain unknown in the progress panel.")
	progress.stain_regions[region.region_id] = region
	var old_id: StringName = progress.instance_id
	progress.instance_id = &"wrong"
	check(game.get_rinsing_preview().is_empty(), "Mismatched dish identity cannot produce a score.")
	progress.instance_id = old_id
	var saved: OrderState = game.state
	game.state = null
	check(game.get_rinsing_preview().is_empty(), "Missing whole-order state cannot produce a score.")
	game.state = saved
	close_orders()
	await change_order("FirstWash", Session.FIRST_WASH)
	source_order = Session.FIRST_WASH
	await open_orders()
	seed_scoring_foam([0.4])
	expect_score(60.0, 18, 30)
	var config: OrderConfig = game.initial_order
	game.initial_order = config.duplicate()
	game.initial_order.base_reward = 1
	game.initial_order.first_completion_bonus = 1
	expect_score(60.0, 0, 1)
	game.initial_order.base_reward = 0
	game.initial_order.first_completion_bonus = 0
	expect_score(60.0, 0, 0)
	game.initial_order = config
	await capture_scoring("tutorial")
	close_orders()
	print("RINSING_SCORE_MATH_OK")

func verify_score_requests() -> void:
	source_order = Session.AFTER_BREAKFAST
	await load_game()
	await open_orders()
	requests = 0
	ui().settlement_requested.connect(func() -> void: requests += 1)
	seed_scoring_foam([0.0, 0.0, 0.0])
	check(not ui().request_settlement() and requests == 0, "A perfect rinse score cannot authorize dirty or unracked dishes.")
	var slots: Array[StringName] = [&"Rack_Slot_01", &"Rack_Slot_02", &"Rack_Cup_Slot_01"]
	for index: int in source_order.items.size():
		var dish: DishBody = game._order_dishes[source_order.items[index].instance_id]
		set_remaining_fraction(dish, 0.0)
		put_fixture(dish, registry.slots[slots[index]])
	seed_scoring_foam([0.3, 0.3, 0.3])
	ui().refresh()
	expect_score(70.0, 70, 87)
	seed_scoring_foam([0.30001, 0.30001, 0.30001])
	check(ui().request_settlement() and requests == 1, "Settlement must read current actual foam even when the panel still displayed the same rounded 30 percent.")
	expect_score(69.999, 69, 87)
	var receipt: Dictionary = game.get_settlement_result()
	check(absf(receipt.score - 69.999) < 1e-9 and receipt.awarded_points == 87, "The committed first-completion result uses actual fractions and the combined reward.")
	seed_scoring_foam([0.3, 0.3, 0.3])
	var before: Array = [invariants(), amounts(), foam_amounts(), game.state.elapsed_seconds]
	check(ui().request_settlement() and requests == 1 and game.get_settlement_result() == receipt, "Later foam changes cannot replace or re-award an already committed receipt.")
	check([invariants(), amounts(), foam_amounts(), game.state.elapsed_seconds] == before, "Repeated requests retain all authoritative gameplay data.")
	await capture_scoring("ready-estimate")
	close_orders()
	await change_order("Restart", Session.AFTER_BREAKFAST)
	expect_score(100.0, 100, 125)
	check(not game.get_order_info().ready and not ui().request_pending, "Restart discards old preview/request state without granting completion.")
	print("RINSING_SCORE_REQUESTS_OK")

func verify_real_scoring(name: String, close: bool, right: bool, hz: int) -> void:
	Engine.physics_ticks_per_second = hz
	source_order = Session.AFTER_BREAKFAST
	await load_game()
	await apply_soap(name)
	var before_dose: Dictionary = game.get_rinsing_preview()
	await apply_soap(name)
	check(game.get_rinsing_preview() == before_dose, "Repeated actual pump strokes cannot change score, foam capacity or reward denominator.")
	var dish: DishBody = await prepare_wiping(name, close, right, true, false)
	var region: StainRegionConfig = oil_region(dish)
	await start_wiping(dish, region)
	await wait_foam(dish, region, RegionState.FOAM_CAPACITY)
	await stop_wiping()
	var expected: float = 100.0 - 100.0 / (dish.stain_config.stain_regions.size() * 3.0)
	check(absf(game.get_rinsing_preview().score - expected) < 1e-9, "Actual lather must reduce the order score by this region's independently weighted share.")
	await open_orders()
	await capture_scoring(name + "-real-lather")
	close_orders()
	await change_to_sprayer(close)
	var dirt: Dictionary = amounts()
	await start_spray(dish, region)
	await wait_rinsed(dish, region, 0.5)
	await stop_spray()
	check(game.get_rinsing_preview().score > expected and game.get_rinsing_preview().score < 100.0 and amounts() == dirt, "Actual oil-region rinsing improves score without changing dirt.")
	await open_orders()
	await capture_scoring(name + "-real-partial-rinse")
	close_orders()
	await start_spray(dish, region)
	await wait_rinsed(dish, region, 0.0)
	await stop_spray()
	expect_score(100.0, 100, 125)
	check(amounts() == dirt, "Full foam removal restores full rewards without altering cleanliness.")
	await open_orders()
	await capture_scoring(name + "-real-rinsed")
	close_orders()
	print("RINSING_SCORE_REAL_OK: ", name, " close=", close, " right=", right, " hz=", hz)

func verify() -> void:
	replay_gate = ReplayGate.new()
	root.add_child(replay_gate)
	timing_config = {"mouse_hz": 60}
	await verify_score_math()
	await verify_score_requests()
	await verify_real_scoring("TrayPlate01", false, false, 30)
	await verify_real_scoring("TrayMug01", true, true, 120)
	game.free()
	replay_gate.free()
	if failures == 0:
		print("RINSING_SCORE_OK: weighted regional foam, equal dish average, final flooring, conditional first bonus, unknown authority, real double-pump/wipe/rinse and no pre-settlement score/reward display.")
	quit(0 if failures == 0 else 1)
