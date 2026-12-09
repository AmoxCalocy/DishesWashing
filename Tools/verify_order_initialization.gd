extends "res://Tools/verify_cleaning_timing.gd"
## Step 36: real dirty/held/paused attempts, then actual order replacement.
## godot --headless --path . --script Tools/verify_order_initialization.gd
## godot --path . --script Tools/verify_order_initialization.gd -- --capture

const Session = preload("res://Scripts/Orders/order_session.gd")
var source_order: OrderConfig = Session.AFTER_BREAKFAST
var replacement_game: Node3D
var replacement_zero_clock: bool = false
var replacement_frame: int = 0
var replacements: int = 0

func bind_game(node: Node3D) -> void:
	game = node
	player = game.get_node("Player") as PlayerController
	camera = player.view_camera
	router = game.get_node("GameInput") as GameInput
	targeting = game.get_node("DishTargeting") as DishTargeting
	carry = game.get_node("DishCarry") as DishCarry
	registry = game.get_node("KitchenSlots") as KitchenSlotRegistry
	observer = TimingObserver.new()
	observer.carry_ref = carry
	observer.water_ref = water()
	game.add_child(observer)
	stroke = null

func load_game() -> void:
	if is_instance_valid(game):
		game.free()
	var next := (load(Session.GAME_SCENE) as PackedScene).instantiate() as Node3D
	next.initial_order = source_order
	if source_order == Session.AFTER_BREAKFAST:
		# Known access prerequisite for isolated non-tutorial feature fixtures.
		# Actual new-player completion/skip routes have their own verification.
		next.player_progress.skip_tutorial()
	root.add_child(next)
	current_scene = next
	bind_game(next)
	await ticks(8)
	router.set_interface_open(false)
	await stand(Vector3(0, 0.03, 0.8))

func start_wiping(dish: DishBody, region: StainRegionConfig, moving: bool = true) -> void:
	if not is_instance_valid(stroke) and router.hand_mode == GameInput.HandMode.CLOSE_UP and moving:
		install_timing_stroke()
	await super.start_wiping(dish, region, moving)

func capture_order(label: String) -> void:
	if DisplayServer.get_name() != "headless" and OS.get_cmdline_user_args().has("--capture"):
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png("res://Temp/step36-" + label + ".png") == OK, "Save the actual order initialization view.")

func check_fresh(config: OrderConfig) -> void:
	var session := game as Session
	check(current_scene == game and session.initial_order == config and session.state.order_id == config.order_id, "Replacement must select the requested formal order and update the actual current scene.")
	var sessions: int = 0
	for child: Node in root.get_children():
		sessions += int(child is Session)
	check(sessions == 1, "Only one live gameplay attempt may remain, including after rapid repeat requests.")
	check(carry.order_state == session.state and registry.order_state == session.state and faucet().state == session.state.tools, "Carry, registry, faucet and order must share one authoritative attempt.")
	check(game.get_node("Dishes").get_child_count() == 0 and game.get_node("PlayableDishes").get_child_count() == config.items.size(), "Display and old tasks must be removed; only requested dishes are generated.")
	check(game.find_children("*", "RigidBody3D", true, false).size() == config.items.size(), "Each original dish has exactly one owned motion body, without orphan bodies.")
	check(carry.held_count() == 0 and carry.selected_dish == null and targeting.excluded_bodies.is_empty(), "No held original, selected hand or old excluded RID survives.")
	check(router.hand_mode == GameInput.HandMode.EMPTY and not router.interface_open and not router.result_open and not paused and not carry.is_using_tool() and carry.sponge_scrub_delta == 0.0, "New gameplay must clear pause, results, old input, contact and motion credit.")
	check(router.get_movement_vector() == Vector2.ZERO and router.get_dish_rotation_axis() == 0.0, "Old movement and rotation inputs cannot enter the next attempt.")
	check(not session.state.tools.sponge_is_wet and not session.state.tools.faucet_is_on and not session.state.tools.soap_bottle_is_held, "New attempts require dry sponge, closed supply and returned soap.")
	check(not water().flowing and water().flow_mode == FaucetWater.FlowMode.NONE and water().flow_time == 0.0, "Water and its visual clock reset before any fresh use.")
	for slot: KitchenSlot in registry.slots.values():
		check(slot.state == session.state.slots[slot.config.slot_id], "Registry must consume the prepared SlotState reference.")
		var expected: StringName = &""
		for item: OrderItemConfig in config.items:
			if item.initial_slot_id == slot.config.slot_id:
				expected = item.instance_id
		check(slot.state.occupant_id == expected, "Only the selected order's tray origins may be occupied.")
	for dish: DishBody in game.get_node("PlayableDishes").get_children():
		var state: DishState = carry.get_dish_state(dish)
		check(state == session.state.dishes[dish.instance_id] and state.current_slot_id == dish.initial_slot_id and not state.is_held, "All original dishes must bind the same fresh identity/location state.")
		check(dish.location == DishBody.Location.REGISTERED and dish.motion_body.get_parent() == dish and dish.motion_body.freeze, "Fresh physical dishes must be registered and frozen under their owner.")
		check(dish.global_transform.is_equal_approx(registry.slots[dish.initial_slot_id].get_pose()), "Use the complete original marker pose, without another height offset.")
		check(state.get_cleanliness() == 0.0 and state.get_foam_fraction() == 0.0 and not state.detergent_applied, "Dirt, foam and eligibility must reset for every region.")
		for region: StainRegionState in state.stain_regions.values():
			check(region.remaining_amount == region.initial_amount and region.foam_amount == 0.0, "No region borrows old remaining amounts or foam.")
		for patch: MeshInstance3D in dish.stains.foam_patches.values():
			check(not patch.visible and patch.layers == 1, "Fresh original foam meshes start hidden and outside immersion layers.")
	for tool: Node3D in [sponge(), water().sprayer, game.get_node("WorldCleaningTools").soap_bottle]:
		check(tool.get_parent() == tool.home_parent and tool.global_transform.is_equal_approx(tool.home_pose), "Every physical tool must start at its original full home pose.")
	var soap: Node3D = game.get_node("WorldCleaningTools").soap_bottle
	check(not game.get_node("SoapApplication").active and not game.get_node("SoapApplication").stream.visible and soap.pump.transform.is_equal_approx(soap.get("_pump_rest")), "No old pump stroke, depressed head or dose stream survives.")
	check(not game.get_node("ImmersionFocus").active and camera.cull_mask == 1048575, "A reset must release immersion's extra render pass and camera masks.")
	check(absf(player.position.x) < 0.001 and absf(player.position.z - 1.18) < 0.001 and player.rotation == Vector3.ZERO and absf(camera.fov - 53.7) < 0.001 and absf(camera.rotation.x - deg_to_rad(-26.37)) < 0.001 and camera.rotation.y == 0.0 and camera.rotation.z == 0.0, "Restore safe authored spawn, heading, initial pitch and unzoomed view.")

func click_control(control: Control) -> void:
	var point: Vector2 = control.get_global_rect().get_center()
	for pressed: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = point
		root.push_input(event, true)

func confirm_requested_action() -> void:
	if game.confirmation.is_open():
		await process_frame
		await process_frame
		check(paused and game.confirmation.panel.visible and not game.get_node("GameHUD/Menu").visible, "Pending order changes show only the frozen confirmation interface.")
		click_control(game.confirmation.confirm_button)

func change_order(button_name: String, expected: OrderConfig) -> void:
	var old_ids: Array[int] = [game.get_instance_id()]
	for node: Node in game.get_node("PlayableDishes").get_children():
		old_ids.append(node.get_instance_id())
		if node is DishBody:
			old_ids.append(node.motion_body.get_instance_id())
	for tool: Node in [sponge(), water().sprayer, game.get_node("WorldCleaningTools").soap_bottle]:
		old_ids.append(tool.get_instance_id())
	replacement_game = null
	replacement_zero_clock = false
	game.replaced.connect(func(next: Node3D) -> void:
		replacement_game = next
		replacement_zero_clock = next.state.elapsed_seconds == 0.0
		replacement_frame = Engine.get_physics_frames()
	, CONNECT_ONE_SHOT)
	if not router.interface_open:
		open_pause(false)
	for frame: int in 3:
		await process_frame
	await capture_order(str(source_order.order_id) + "-" + button_name + "-before")
	click_control(game.get_node("GameHUD/Menu/Center/Panel/Margin/Rows/Orders/" + button_name))
	if button_name == "Restart":
		click_control(game.get_node("GameHUD/Menu/Center/Panel/Margin/Rows/Orders/" + button_name))
	await confirm_requested_action()
	var timeout: int = Time.get_ticks_msec() + 4000
	while replacement_game == null and Time.get_ticks_msec() < timeout:
		await process_frame
	check(replacement_game != null, "A real pause-menu button must trigger the order replacement.")
	if replacement_game == null:
		return
	bind_game(replacement_game)
	await ticks(3)
	var expected_elapsed: float = float(Engine.get_physics_frames() - replacement_frame) / float(Engine.physics_ticks_per_second)
	check(replacement_zero_clock and absf(game.state.elapsed_seconds - expected_elapsed) <= 1.0 / float(Engine.physics_ticks_per_second) + 1e-6, "Order time must reset before the first tick and then follow actual physics time, including render stalls: zero=%s actual=%s expected=%s" % [replacement_zero_clock, game.state.elapsed_seconds, expected_elapsed])
	check_fresh(expected)
	for id: int in old_ids:
		check(not is_instance_id_valid(id), "Old roots, dishes, detached rigid bodies and held tools must all be freed.")
	await capture_order(str(source_order.order_id) + "-" + button_name + "-fresh")
	replacements += 1
	print("ORDER_REPLACED_OK: ", expected.order_id, " via=", button_name)

func verify_failures_and_clock() -> void:
	await load_game()
	# Fixture-only old qualified rack placement, to test reset of occupied racks
	# and fully cleaned state; production washing is exercised separately below.
	var racked: DishBody = game.get_node("PlayableDishes/TrayPlate02")
	var rack: KitchenSlot = registry.slots[&"Rack_Slot_01"]
	registry.slots[racked.initial_slot_id].state.occupant_id = &""
	rack.state.occupant_id = racked.instance_id
	racked.global_transform = rack.get_pose()
	var racked_state: DishState = carry.get_dish_state(racked)
	racked_state.current_slot_id = rack.config.slot_id
	racked_state.detergent_applied = true
	for region: StainRegionState in racked_state.stain_regions.values():
		region.remaining_amount = 0.0
		region.foam_amount = 0.4
	await aim(game.get_node("PlayableDishes/TrayPlate01"))
	tap(&"game_interact")
	await ticks()
	open_pause(false)
	var state: OrderState = game.state
	var elapsed: float = state.elapsed_seconds
	var hands: Array = [carry.hands[0], carry.hands[1]]
	var occupancy: Array = []
	for slot: KitchenSlot in registry.slots.values():
		occupancy.append(slot.state.occupant_id)
	var bad: OrderConfig = Session.AFTER_BREAKFAST.duplicate()
	bad.items = bad.items.duplicate()
	bad.items.append(bad.items[0])
	check(not game.start_order(bad) and not game.last_errors.is_empty(), "Invalid configuration must reject before any scene change.")
	var original_layout: KitchenLayoutConfig = registry.layout
	var small := KitchenLayoutConfig.new()
	small.slots.assign(original_layout.slots.slice(0, 3))
	registry.layout = small
	check(not game.start_order(Session.AFTER_BREAKFAST) and "\n".join(game.last_errors).contains("容量不足"), "The actual session start gate must reject insufficient compatible capacity before cleanup.")
	registry.layout = original_layout
	var marker: Node3D = registry.slots[&"Rack_Slot_01"].marker
	var marker_name: StringName = marker.name
	marker.name = "MissingMarkerProbe"
	check(not game.start_order(Session.FIRST_WASH), "A missing original physical marker must reject before cleanup.")
	marker.name = marker_name
	await create_timer(0.15, true).timeout
	check(game.state == state and state.elapsed_seconds == elapsed and carry.hands == hands and paused, "A rejected start retains current order, held originals, elapsed time and paused scene.")
	var after: Array = []
	for slot: KitchenSlot in registry.slots.values():
		after.append(slot.state.occupant_id)
	check(occupancy == after, "Rejected starts cannot clear active occupancy.")
	print("ORDER_REJECTION_AND_PAUSE_OK")
	await change_order("FirstWash", Session.FIRST_WASH)
	await change_order("AfterBreakfast", Session.AFTER_BREAKFAST)
	await change_order("Restart", Session.AFTER_BREAKFAST)

func verify_dirty_attempts() -> void:
	for config: OrderConfig in [Session.FIRST_WASH, Session.AFTER_BREAKFAST]:
		source_order = config
		# Production pump/wetting/wiping/lathering and held rinsing, then reset
		# directly from paused immersion with partial foam and open supply.
		var dish: DishBody = await prepare_rinsing(true)
		await start_spray(dish, oil_region(dish))
		await ticks(4)
		open_pause(false)
		check(carry.get_dish_state(dish).detergent_applied and faucet().state.sponge_is_wet and faucet().state.faucet_is_on and carry.get_dish_state(dish).get_foam_fraction() > 0.0, "Reset must start from real dose/wetness/partial foam and active held tools.")
		await change_order("Restart", config)
		# Interrupt a real F tween while old sponge contact and motion packets exist.
		dish = await prepare_oil("TrayPlate01", true)
		install_timing_stroke()
		await start_wiping(dish, oil_region(dish))
		await ticks(6)
		tap(&"game_toggle_close")
		check(router.hand_mode == GameInput.HandMode.TRANSITION, "A real F transition must be pending before reset.")
		open_pause(false)
		if is_instance_valid(stroke):
			stroke.enabled = false
		await change_order("Restart", config)
		# A held original pump is replaced even mid-animation.
		await load_game()
		var bottle: Node3D = game.get_node("WorldCleaningTools").soap_bottle
		await aim(bottle)
		tap(&"game_interact")
		await ticks()
		await aim(game.get_node("PlayableDishes/TrayPlate01"))
		click()
		await ticks(6)
		check(game.get_node("SoapApplication").active and carry.held_soap() == bottle, "The old pump must be physically held and actively animating.")
		await change_order("Restart", config)
		# Actual G frees the separate rigid body from its original dish parent.
		await load_game()
		dish = game.get_node("PlayableDishes/TrayPlate01")
		await aim(dish)
		tap(&"game_interact")
		await ticks()
		await pose_at(Vector3(0, 0.03, 1.3), 180, 0)
		tap(&"game_drop")
		await ticks(8)
		check(dish.location == DishBody.Location.WORLD and dish.motion_body.get_parent() != dish, "Reset must also clean up an actual freely falling detached body.")
		await change_order("Restart", config)

func verify() -> void:
	replay_gate = ReplayGate.new()
	root.add_child(replay_gate)
	timing_config = {"mouse_hz": 60}
	await verify_failures_and_clock()
	await verify_dirty_attempts()
	var viewer := (load("res://Scenes/kitchen-demo.tscn") as PackedScene).instantiate()
	root.add_child(viewer)
	check(viewer.get_node_or_null("DishCarry") == null and viewer.get_node("Dishes").get_child_count() == 7, "Standalone F6 must retain the original seven display dishes without an order session.")
	viewer.free()
	game.free()
	replay_gate.free()
	if failures == 0:
		print("ORDER_INITIALIZATION_OK: ", replacements, " actual menu replacements; shared state, real old cleaning/tools/F/G, pause, cleanup, failures and viewer isolation.")
	quit(0 if failures == 0 else 1)
