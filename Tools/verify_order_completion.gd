extends "res://Tools/verify_order_initialization.gd"
## Step 37: derived current completion, data boundaries and real wash/G/repick.
## godot --headless --path . --script Tools/verify_order_completion.gd
## godot --path . --script Tools/verify_order_completion.gd -- --capture

var completion_checks: int = 0

func expect_completed(expected: int, label: String) -> void:
	check(game.get_completed_count() == expected, "Current completion count: " + label)
	completion_checks += 1

func set_remaining_fraction(dish: DishBody, fraction: float) -> void:
	# Boundary fixtures seed authoritative amounts, never replace the production
	# region schema. The independent full-washing case below uses actual inputs.
	var progress: DishState = carry.get_dish_state(dish)
	var total: float = 0.0
	for region: StainRegionState in progress.stain_regions.values():
		total += region.initial_amount
		region.remaining_amount = 0.0
	progress.stain_regions.values()[0].remaining_amount = total * fraction

func put_fixture(dish: DishBody, slot: KitchenSlot) -> void:
	for source: KitchenSlot in registry.slots.values():
		if source.state.occupant_id == dish.instance_id:
			source.state.occupant_id = &""
	dish.global_transform = slot.get_pose()
	dish.location = DishBody.Location.REGISTERED
	var progress: DishState = carry.get_dish_state(dish)
	progress.current_slot_id = slot.config.slot_id
	progress.is_held = false
	slot.state.occupant_id = dish.instance_id

func capture_completion(label: String) -> void:
	if DisplayServer.get_name() != "headless" and OS.get_cmdline_user_args().has("--capture"):
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png("res://Temp/step37-" + label + ".png") == OK, "Save the original completion HUD view.")

func verify_current_rules() -> void:
	source_order = Session.AFTER_BREAKFAST
	await load_game()
	var dish: DishBody = game.get_node("PlayableDishes/TrayPlate01")
	var progress: DishState = carry.get_dish_state(dish)
	var slot: KitchenSlot = registry.slots[&"Rack_Slot_01"]
	expect_completed(0, "initial dirty tray")
	set_remaining_fraction(dish, 0.0)
	expect_completed(0, "clean but still on the tray")
	put_fixture(dish, slot)
	for fraction: float in [0.051, 0.05, 0.049]:
		set_remaining_fraction(dish, fraction)
		check(progress.get_cleanliness_percent() == 95, "All boundary fixtures must display the same rounded 95 percent.")
		expect_completed(0 if fraction == 0.051 else 1, "actual 94.9/95/95.1 percent boundary")
	set_remaining_fraction(dish, 0.0)
	for amount: float in [0.0, 0.5, RegionState.FOAM_CAPACITY]:
		for region: StainRegionState in progress.stain_regions.values():
			region.foam_amount = amount
		expect_completed(1, "foam fraction never changes completion")
	progress.detergent_applied = false
	expect_completed(1, "already qualified dirt does not require a detergent flag")
	progress.is_held = true
	expect_completed(0, "held state cannot qualify even with stale rack occupancy")
	progress.is_held = false
	dish.location = DishBody.Location.WORLD
	expect_completed(0, "a free dish cannot qualify from stale slot metadata")
	dish.location = DishBody.Location.REGISTERED
	var pose: Transform3D = dish.global_transform
	dish.position.x += 0.01
	expect_completed(0, "actual dish has left its complete rack pose")
	dish.global_transform = pose
	dish.rotate_y(0.1)
	expect_completed(0, "actual dish rotation differs from its rack pose")
	dish.global_transform = pose
	progress.current_slot_id = &"missing"
	expect_completed(0, "unknown current slot")
	progress.current_slot_id = slot.config.slot_id
	slot.state.occupant_id = &"other"
	expect_completed(0, "slot belongs to a different dish")
	slot.state.occupant_id = dish.instance_id
	var extra: KitchenSlot = registry.slots[&"Rack_Slot_02"]
	extra.state.occupant_id = dish.instance_id
	expect_completed(0, "duplicated occupancy cannot certify a valid current rack")
	extra.state.occupant_id = &""
	var config: SlotConfig = slot.config
	slot.config = config.duplicate()
	slot.config.accepted_dish_types = [&"mug"]
	expect_completed(0, "incompatible rack type")
	slot.config.accepted_dish_types = [&"plate"]
	slot.config.maximum_dish_size = Vector3.ONE * 0.01
	expect_completed(0, "incompatible rack size")
	slot.config = config
	var slot_state: SlotState = slot.state
	slot.state = null
	expect_completed(0, "unknown live slot state")
	slot.state = slot_state
	game.state.slots.erase(config.slot_id)
	expect_completed(0, "missing authoritative slot state")
	game.state.slots[config.slot_id] = slot_state
	slot.state.slot_kind = SlotConfig.Kind.TEMPORARY
	expect_completed(0, "mismatched authoritative slot kind")
	slot.state.slot_kind = SlotConfig.Kind.DRAINING_RACK
	game.state.dishes.erase(dish.instance_id)
	expect_completed(0, "missing authoritative dish state")
	game.state.dishes[dish.instance_id] = progress
	progress.instance_id = &"wrong"
	expect_completed(0, "mismatched dish state identity")
	progress.instance_id = dish.instance_id
	var region: StainRegionState = progress.stain_regions.values()[0]
	progress.stain_regions.erase(region.region_id)
	expect_completed(0, "missing region data is unknown, not completely clean")
	progress.stain_regions[region.region_id] = region
	region.stain_type = StainRegionConfig.Kind.OIL
	expect_completed(0, "mismatched regional authority")
	region.stain_type = StainRegionConfig.Kind.FOOD_RESIDUE
	var order_id: StringName = game.state.order_id
	game.state.order_id = &"old_order"
	expect_completed(0, "state belongs to another attempt's order")
	game.state.order_id = order_id
	put_fixture(dish, registry.slots[dish.initial_slot_id])
	expect_completed(0, "returning to the dirty-tray origin is not completion")
	put_fixture(dish, slot)
	var before: Array = [invariants(), amounts(), foam_amounts(), game.state.elapsed_seconds]
	for repeat: int in 20:
		expect_completed(1, "read-only queries must not accumulate completion")
	check([invariants(), amounts(), foam_amounts(), game.state.elapsed_seconds] == before, "Completion queries must not mutate dirt, foam, eligibility, tools, configuration, occupancy or time.")
	await ticks()
	check(game.order_interface.info.completed == 1 and game.order_interface.info.total == 3, "Order information must reflect the current derived count.")
	await capture_completion("boundary-qualified-foam")
	print("ORDER_COMPLETION_RULES_OK")

func view_rack(slot: KitchenSlot) -> void:
	await stand(Vector3(slot.get_pose().origin.x, 0.03, 0.9))
	camera.look_at(slot.get_pose().origin)
	await ticks()

func verify_actual_clean_and_rack(name: String, right: bool) -> void:
	source_order = Session.AFTER_BREAKFAST
	var dish: DishBody = await prepare_oil(name, true, right)
	var flipped: bool = false
	for region: StainRegionConfig in dish.stain_config.stain_regions:
		if region.surface_id == &"back" and not flipped:
			drag(MOUSE_BUTTON_MIDDLE, Vector2(PI / 0.01, 0))
			await ticks()
			flipped = true
		await start_wiping(dish, region)
		await wait_wiped_amount(dish, region, 0.0)
		await stop_wiping()
	var progress: DishState = carry.get_dish_state(dish)
	check(progress.get_cleanliness() == 1.0 and progress.get_foam_fraction() == 1.0, "This case must actually wash every original region and retain its generated foam.")
	expect_completed(0, "actual clean dish is still held in immersion")
	tap(&"game_toggle_close")
	await wait_transition()
	var slot: KitchenSlot = registry.slots[&"Rack_Cup_Slot_01" if dish.dish_type == &"mug" else &"Rack_Slot_01"]
	for cycle: int in 3:
		await view_rack(slot)
		tap(&"game_drop")
		check(slot.state.occupant_id == dish.instance_id and carry.get_selected_dish_item() == null, "Actual G must commit the same original clean dish into a real compatible rack slot.")
		expect_completed(1, "actual placement counts once, including full foam")
		check(game.order_interface.info.completed == 1, "Placement must refresh order information in the same input operation.")
		await ticks()
		if cycle == 0:
			await capture_completion(name + "-racked-with-foam")
		await aim(dish)
		tap(&"game_interact")
		check(carry.get_selected_dish_item() != null and slot.is_empty(), "Actual E must repick the same original and clear only its current rack slot.")
		expect_completed(0, "actual pickup immediately retracts completion")
		check(game.order_interface.info.completed == 0, "Pickup must refresh order information synchronously, without waiting for a polling frame.")
		await ticks()
		if cycle == 0:
			await capture_completion(name + "-repicked")
	await view_rack(slot)
	tap(&"game_drop")
	expect_completed(1, "repeated place/repick is current state, never cumulative credit")
	print("ORDER_COMPLETION_REAL_CYCLE_OK: ", name, " right_tool=", right)

func verify_mixed_and_new_attempts() -> void:
	source_order = Session.AFTER_BREAKFAST
	await load_game()
	var slots: Array[StringName] = [&"Rack_Slot_01", &"Rack_Slot_02", &"Rack_Cup_Slot_01"]
	var bodies: Array = game.get_node("PlayableDishes").get_children()
	for index: int in bodies.size():
		var dish: DishBody = bodies[index]
		set_remaining_fraction(dish, 0.0)
		put_fixture(dish, registry.slots[slots[index]])
		expect_completed(index + 1, "each unique plate/mug contributes at most once")
	check(not game.is_dish_completed(&"background"), "Unknown/background identities never participate in the order.")
	# Extra known data outside the formal item list must not increase the total.
	game.state.dishes[&"background"] = DishState.new(&"background", Session.AFTER_BREAKFAST.items[0].dish, &"Rack_Slot_06")
	expect_completed(3, "foreign data is excluded from formal order membership")
	await ticks()
	await capture_completion("three-of-three")
	var elapsed: float = game.state.elapsed_seconds
	var count: int = game.get_completed_count()
	open_pause(false)
	await create_timer(0.1, true).timeout
	check(game.state.elapsed_seconds == elapsed and game.get_completed_count() == count, "Pause must preserve qualification and cannot create completion.")
	resume(true)
	await ticks()
	expect_completed(3, "resume retains the same current rack qualification")
	await change_order("FirstWash", Session.FIRST_WASH)
	expect_completed(0, "switching orders discards old completion")
	check(game.order_interface.info.completed == 0 and game.order_interface.info.total == 1, "The denominator follows the new order.")
	var first: DishBody = game.get_node("PlayableDishes/TrayPlate01")
	set_remaining_fraction(first, 0.0)
	put_fixture(first, registry.slots[&"Rack_Slot_01"])
	await ticks()
	expect_completed(1, "one-plate order can currently complete")
	await capture_completion("one-of-one")
	await change_order("Restart", Session.FIRST_WASH)
	expect_completed(0, "restart returns the current numerator to zero")
	check(game.order_interface.info.completed == 0 and game.order_interface.info.total == 1, "No old count or total survives restart.")
	await change_order("AfterBreakfast", Session.AFTER_BREAKFAST)
	expect_completed(0, "switching back starts a fresh three-item attempt")
	check(game.order_interface.info.completed == 0 and game.order_interface.info.total == 3, "Three-item denominator is restored from the formal order.")
	print("ORDER_COMPLETION_MIXED_RESET_OK")

func verify() -> void:
	replay_gate = ReplayGate.new()
	root.add_child(replay_gate)
	timing_config = {"mouse_hz": 60}
	await verify_current_rules()
	await verify_actual_clean_and_rack("TrayPlate01", false)
	await verify_actual_clean_and_rack("TrayMug01", true)
	await verify_mixed_and_new_attempts()
	game.free()
	replay_gate.free()
	if failures == 0:
		print("ORDER_COMPLETION_OK: ", completion_checks, " current-state checks; actual plate/mug cleaning and G/E cycles, thresholds, foam, authority, HUD and new attempts.")
	quit(0 if failures == 0 else 1)
