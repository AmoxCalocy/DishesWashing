extends "res://Tools/verify_order_completion.gd"
## Step 38: real UI input, original paper rendering and read-only requests.
## godot --headless --path . --script Tools/verify_order_interface.gd
## godot --path . --script Tools/verify_order_interface.gd -- --capture

var requests: int = 0
const OrderHUD = preload("res://Tools/hud_progress_probe.gd")

func ui() -> Node:
	return game.order_interface

func tab_key() -> void:
	for pressed: bool in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = KEY_TAB
		event.pressed = pressed
		root.push_input(event, true)

func open_orders() -> void:
	tab_key()
	check(router.orders_open and router.interface_open and paused and ui().panel.visible, "Physical Tab must show the order panel and pause gameplay immediately.")
	check(not game.get_node("GameHUD/Menu").visible, "Order information and the Esc menu must not overlap.")
	await process_frame
	await process_frame

func close_orders() -> void:
	tab_key()
	check(not router.orders_open and not router.interface_open and not paused and not ui().panel.visible, "Tab must close the order panel even when a GUI button owns keyboard focus.")

func follow_scene_button(scene: Node3D, button: Button) -> Node3D:
	var next: Array[Node3D] = []
	var old_id: int = scene.get_instance_id()
	scene.replaced.connect(func(node: Node3D) -> void: next.append(node), CONNECT_ONE_SHOT)
	await process_frame
	await process_frame
	click_control(button)
	var deadline: int = Time.get_ticks_msec() + 5000
	while next.is_empty() and Time.get_ticks_msec() < deadline:
		await process_frame
	check(not next.is_empty(), "The visible result/menu button must replace the scene.")
	if next.is_empty():
		return null
	await process_frame
	check(not is_instance_id_valid(old_id) and current_scene == next[0], "Result navigation must release the old root and update the actual current scene.")
	return next[0]

func change_settled_order(config: OrderConfig) -> void:
	var progress: RefCounted = game.player_progress
	var replay: bool = game.initial_order == config
	var next: Node3D = await follow_scene_button(game, ui().result_replay if replay else ui().result_menu)
	if next == null:
		return
	if not replay:
		await process_frame
		await process_frame
		click_control(next.buttons[&"Orders"])
		next = await follow_scene_button(next, next.buttons[&"FirstWash" if config == Session.FIRST_WASH else &"AfterBreakfast"])
		if next == null:
			return
	bind_game(next)
	source_order = config
	await ticks(3)
	check_fresh(config)
	check(game.player_progress == progress and not router.result_open, "Result navigation shares credited rewards while the new attempt clears the result lock.")

func assert_live_info() -> void:
	var actual: Dictionary = game.get_order_info()
	check(not game.get_node("GameHUD").has_node("OrderProgress"), "The old isolated top-right completed-count label must be removed.")
	check(ui().task_title.text == actual.title and ui().task_items.get_child_count() == actual.items.size(), "The persistent task panel follows the current formal order and item list.")
	check(ui().info == actual, "The screen and paper must read the current authoritative order values.")
	check(actual.completed == game.get_completed_count(), "Information and completion must use the same actual threshold and rack checks.")
	for index: int in actual.items.size():
		var item: Dictionary = actual.items[index]
		var progress: DishState = game.state.dishes[item.id]
		var task: Label = ui().task_items.get_child(index)
		check(task.text.contains(item.name) and task.text.begins_with("✓" if item.qualified and item.racked else "□"), "Task completion markers must follow the current rack/cleanliness state, including repick.")
		check(item.cleanliness == progress.get_cleanliness_percent() and item.foam == progress.get_foam_percent(), "Displayed dirt and foam must use the existing authoritative weighted values.")
		var cells: Array = ui().table.get_children()
		var status: String = "已完成" if item.qualified and item.racked else ("待清洗" if not item.qualified else "待入架")
		check(cells[4 + index * 4].text == item.name and cells[5 + index * 4].text == "%d%%" % progress.get_cleanliness_percent() and cells[6 + index * 4].text == "%d%%" % progress.get_foam_percent() and cells[7 + index * 4].text == status, "Compact panel rows must agree with actual cleaning and current rack qualification after washing/rinsing/G/E.")
		var paper_line: Label = ui().paper_text.get_child(3 + index)
		check(paper_line.text.contains(item.name + " · " + item.location) and paper_line.text.contains("清洁度 %d%%" % progress.get_cleanliness_percent()) and paper_line.text.contains("泡沫残留 %d%%" % progress.get_foam_percent()), "The actual original paper's rendered label text must agree with the panel and current state.")

func capture_interface(label: String) -> void:
	var viewport: Rect2 = root.get_visible_rect()
	if ui().task_panel.visible:
		check(viewport.encloses(ui().task_panel.get_global_rect()) and ui().task_panel.position.x < 40.0 and ui().task_panel.position.y < 40.0, "The passive mission panel must stay at the top-left inside the viewport.")
		for control: Control in ui().task_panel.find_children("*", "Control", true, false):
			check(control.mouse_filter == Control.MOUSE_FILTER_IGNORE, "The persistent task display must never consume tool or look input.")
	var cleanliness: VBoxContainer = game.get_node("GameHUD/Cleanliness")
	if cleanliness.visible:
		check(viewport.encloses(cleanliness.get_global_rect()) and cleanliness.get_global_rect().end.x > viewport.size.x - 40.0, "Current/target cleanliness and foam must stay aligned at the top-right.")
		check(not cleanliness.get_global_rect().intersects(ui().task_panel.get_global_rect()), "Task and dish information must not overlap.")
		for card: Node in cleanliness.get_children():
			if not card.visible:
				continue
			var state: DishState = game.state.dishes[card.dish_id]
			check(is_equal_approx(card.clean_bar.value, state.get_cleanliness() * 100.0) and is_equal_approx(card.foam_bar.value, state.get_foam_fraction() * 100.0), "Actual native progress bars must use the current independent dirt and foam fractions.")
			check(card.clean_value.text.begins_with("%d%%" % state.get_cleanliness_percent()) and card.foam_value.text == "%d%%" % state.get_foam_percent(), "Small percentage labels must match the same authoritative fractions.")
			check(is_equal_approx(card.threshold.position.x + card.threshold.size.x * 0.5, card.clean_bar.size.x * DishState.REQUIRED_CLEANLINESS), "The visible threshold line must mark the actual 95 percent position.")
		for control: Control in cleanliness.find_children("*", "Control", true, false):
			check(control.mouse_filter == Control.MOUSE_FILTER_IGNORE, "Progress bars and their labels cannot intercept tool/cursor input.")
	for child: Control in ui().paper_text.get_children():
		check(child.position.y + child.size.y + ui().paper_text.position.y <= ui().paper_viewport.size.y and child.size.x + ui().paper_text.position.x <= ui().paper_viewport.size.x, "Live whiteboard content must stay inside the original writing face UVs.")
	if router.orders_open:
		for control: Control in [ui().title, ui().summary, ui().table, ui().feedback, ui().request_button, ui().close_button]:
			check(root.get_visible_rect().encloses(control.get_global_rect()), "All order panel content and actions must remain in the viewport.")
	if DisplayServer.get_name() != "headless" and OS.get_cmdline_user_args().has("--capture"):
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png("res://Temp/step38-" + label + ".png") == OK, "Save native order-interface pixels.")
		if label.ends_with("-board"):
			check(ui().paper_viewport.get_texture().get_image().save_png("res://Temp/step38-" + label + "-paper.png") == OK, "Save the original live paper viewport without editing its pixels.")

func capture_completion(label: String) -> void:
	# Inherited complete production washing and actual G/E loops reach here.
	assert_live_info()
	await capture_interface("hud-" + label)
	await open_orders()
	check(not ui().task_panel.visible, "The persistent task list hides behind order and pause interfaces.")
	await capture_interface(label)
	close_orders()
	await ticks()
	check(ui().task_panel.visible, "Returning to gameplay restores the persistent task list.")

func verify_board() -> void:
	source_order = Session.AFTER_BREAKFAST
	await load_game()
	var board: Node3D = game.get_node("Models/OrderWhiteboard")
	check(not game.has_node("Models/OrderClipboard"), "The old wall clipboard must be replaced, without a hidden duplicate.")
	var body: StaticBody3D = board.get_node("SurfaceCollision")
	var paper: MeshInstance3D = ui().paper
	var original: Material = paper.mesh.surface_get_material(0)
	check(paper.get_active_material(0) != original and paper.get_active_material(0).albedo_texture == ui().paper_viewport.get_texture(), "Only the original paper's per-instance material receives live order content.")
	var back: MeshInstance3D = board.find_child("Writing_Surface_Back", true, false)
	check(back.get_active_material(0) != back.mesh.surface_get_material(0) and back.get_active_material(0).albedo_texture == ui().paper_viewport.get_texture(), "Both original writing faces must show the same live order without mutating shared materials.")
	check(body.get_collision_layer_value(5), "The actual freestanding prop must also block the player's walking layer.")
	var bounds := AABB()
	var first: bool = true
	for mesh: MeshInstance3D in board.find_children("*", "MeshInstance3D", true, false):
		for vertex: Vector3 in mesh.mesh.get_faces():
			var point: Vector3 = mesh.global_transform * vertex
			bounds = AABB(point, Vector3.ZERO) if first else bounds.expand(point)
			first = false
	check(absf(bounds.position.y) < 1e-4 and absf(bounds.end.y - 1.475) < 1e-4 and bounds.position.x > 1.65 and bounds.end.x < 2.5 and bounds.position.z > -.4, "The real whiteboard vertices rest on the floor beside the rack, clear of cabinet and room bounds: " + str(bounds))
	var surface_count: int = body.get_child_count()
	await stand(Vector3(.95, 0.03, 1.1))
	camera.look_at(paper.global_transform * paper.get_aabb().get_center())
	await ticks()
	check(targeting.query_order_board() and router.target == GameInput.Target.ORDER_BOARD, "The board must be selected through its original first real triangle hit.")
	check(game.get_node("GameHUD/HandHint").text.contains("订单板") and not game.get_node("GameHUD/Crosshair/TargetName").visible, "The board's E/Tab hint stays below the view, leaving the actual paper readable.")
	await capture_interface("breakfast-board")
	button(MOUSE_BUTTON_RIGHT, true)
	await ticks()
	await capture_interface("breakfast-board-zoom")
	button(MOUSE_BUTTON_RIGHT, false)
	tap(&"game_interact")
	check(router.orders_open, "Actual E on the reachable board must open the same information panel.")
	await process_frame
	await process_frame
	await capture_interface("breakfast-panel")
	close_orders()
	await ticks()
	# A real foreground box blocks the existing ray; no special board-only ray.
	var blocker := StaticBody3D.new()
	blocker.collision_layer = MeshSurfaceCollision.ENVIRONMENT_LAYER
	blocker.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3.ONE * 0.18
	shape.shape = box
	blocker.add_child(shape)
	game.add_child(blocker)
	blocker.global_position = camera.global_position.lerp(paper.global_transform * paper.get_aabb().get_center(), 0.5)
	await ticks()
	check(not targeting.query_order_board(), "A foreground first hit must block the order board.")
	router.set_context(GameInput.HandMode.EMPTY, GameInput.Target.ORDER_BOARD)
	tap(&"game_interact")
	check(not router.orders_open, "A stale board target must be requeried before opening from E.")
	tab_key()
	check(router.orders_open, "Global Tab remains available with an occluded or stale board target.")
	close_orders()
	blocker.free()
	await stand(Vector3(-1.0, 0.03, 1.3))
	camera.look_at(paper.global_transform * paper.get_aabb().get_center())
	await ticks()
	check(not targeting.query_order_board(), "A distant board must not gain an interaction exception.")
	check(body.get_child_count() == surface_count, "Live paper must not change the original board collision geometry.")
	await change_order("FirstWash", Session.FIRST_WASH)
	check(ui().info.title == "初次清洗" and ui().info.total == 1, "Switching orders must also replace the board's sample name and item list.")
	await stand(Vector3(.95, 0.03, 1.1))
	camera.look_at(ui().paper.global_transform * ui().paper.get_aabb().get_center())
	await ticks()
	await capture_interface("tutorial-board")
	await open_orders()
	await capture_interface("tutorial-panel")
	esc()
	check(not paused and not router.orders_open, "Esc closes the order panel without opening a second menu.")
	open_pause(false)
	check(not ui().panel.visible, "Esc from gameplay still opens the established pause menu.")
	await process_frame
	await process_frame
	resume(true)
	print("ORDER_INTERFACE_BOARD_OK")

func verify_requests() -> void:
	source_order = Session.AFTER_BREAKFAST
	await load_game()
	requests = 0
	ui().settlement_requested.connect(func() -> void: requests += 1)
	await open_orders()
	var before: Array = [invariants(), amounts(), foam_amounts(), game.state.elapsed_seconds]
	click_control(ui().request_button)
	check(requests == 0 and not ui().request_pending, "Incomplete requests must not emit a successful settlement request.")
	for name: String in ["餐盘 1", "餐盘 2", "马克杯"]:
		check(ui().feedback.text.contains(name), "Each incomplete original must be identified by its visible name.")
	check(ui().feedback.text.contains("清洁度未达标") and ui().feedback.text.contains("尚未有效入架"), "Dirty unracked dishes must report both missing requirements.")
	check([invariants(), amounts(), foam_amounts(), game.state.elapsed_seconds] == before, "Unfinished requests never mutate cleaning, slots, eligibility, configuration, tools or time.")
	await capture_interface("missing-requirements")
	var ids: Array[StringName] = [&"Rack_Slot_01", &"Rack_Slot_02", &"Rack_Cup_Slot_01"]
	var dishes: Array = game.get_node("PlayableDishes").get_children()
	for index: int in dishes.size():
		var dish: DishBody = dishes[index]
		set_remaining_fraction(dish, 0.0)
		put_fixture(dish, registry.slots[ids[index]])
		for region: StainRegionState in carry.get_dish_state(dish).stain_regions.values():
			region.foam_amount = 1.0
	var first: DishBody = dishes[0]
	set_remaining_fraction(first, 0.051)
	click_control(ui().request_button)
	check(requests == 0 and ui().info.items[0].cleanliness == 95 and not ui().info.items[0].qualified, "Rounded 95% cannot authorize an actually 94.9% request.")
	check(ui().feedback.text.contains("餐盘 1：清洁度未达标") and not ui().feedback.text.contains("餐盘 2："), "Current missing reasons exclude dishes already qualified and racked.")
	set_remaining_fraction(first, 0.05)
	# Validate at request time, even if the panel last displayed a ready order.
	var rack_pose: Transform3D = first.global_transform
	first.position.x += 0.01
	check(not ui().request_settlement() and requests == 0 and not ui().request_pending, "Before settlement a moved rack original immediately revokes readiness instead of using a displayed cache.")
	var progress: DishState = carry.get_dish_state(first)
	var region: StainRegionState = progress.stain_regions.values()[0]
	progress.stain_regions.erase(region.region_id)
	ui().refresh()
	check(ui().info.items[0].cleanliness == -1 and ui().info.items[0].foam == -1 and not ui().request_settlement(), "Missing authority is explicitly unknown and cannot default to clean.")
	progress.stain_regions[region.region_id] = region
	var old_state: OrderState = game.state
	game.state = null
	ui().refresh()
	check(ui().summary.text.contains("未知") and not ui().request_settlement(), "Missing whole-order state cannot display a misleading completed 0/0 or authorize a request.")
	game.state = old_state
	first.global_transform = rack_pose
	before = [invariants(), amounts(), foam_amounts(), game.state.elapsed_seconds]
	check(ui().request_settlement() and requests == 1 and ui().request_pending and game.is_settled(), "All currently qualified/racked originals may settle once with maximum foam.")
	var receipt: Dictionary = game.get_settlement_result()
	check(ui().request_settlement() and requests == 1 and game.get_settlement_result() == receipt, "Repeated requests must reopen the frozen receipt without another award.")
	check([invariants(), amounts(), foam_amounts(), game.state.elapsed_seconds] == before, "Settlement changes only reward/completion records, leaving gameplay cleaning and occupancy untouched.")
	await capture_interface("qualified-with-foam")
	tab_key()
	esc()
	check(router.result_open and ui().result_panel.visible and paused, "After settlement Tab/Esc must retain the final result instead of returning to the kitchen.")
	print("ORDER_INTERFACE_REQUESTS_OK")

func verify_walking_orders() -> void:
	await load_game()
	await pose_at(Vector3(0, 0.03, 1.2), 180, 0)
	var start: Vector3 = player.global_position
	action(&"game_move_forward", true)
	await ticks(6)
	check(player.global_position.distance_to(start) > 0.05, "The ordinary Tab fixture must actually be walking before opening.")
	await open_orders()
	var before: Array = [player.global_transform, camera.global_transform, game.state.elapsed_seconds]
	action(&"game_move_forward", true)
	motion(Vector2(20, 20), Vector2(700, 400))
	await ticks(8)
	check([player.global_transform, camera.global_transform, game.state.elapsed_seconds] == before and router.get_movement_vector() == Vector2.ZERO, "Tab must stop ordinary walking, looking and time, not just immersive controls.")
	close_orders()
	await ticks(6)
	check([player.global_transform, camera.global_transform] == before.slice(0, 2), "Closing orders cannot replay held walking or buffered look.")
	action(&"game_move_forward", true)
	await ticks(4)
	action(&"game_move_forward", false)
	check(player.global_position.distance_to(before[0].origin) > 0.03, "A fresh movement press works after closing orders.")
	print("ORDER_INTERFACE_WALK_OK")

func verify_progress_widgets() -> void:
	source_order = Session.AFTER_BREAKFAST
	await load_game()
	var dish: DishBody = game.get_node("PlayableDishes/TrayPlate01")
	var progress: DishState = carry.get_dish_state(dish)
	await aim(dish)
	for remaining: float in [1.0, 0.5, 0.051, 0.05, 0.0]:
		# Known display fixtures; real washing and rinsing run separately below.
		set_remaining_fraction(dish, remaining)
		for region: StainRegionState in progress.stain_regions.values():
			region.foam_amount = remaining
		await ticks()
		var card: Node = OrderHUD.status_card(game, dish)
		check(card != null and is_equal_approx(card.clean_bar.value, progress.get_cleanliness() * 100.0) and is_equal_approx(card.foam_bar.value, remaining * 100.0), "Empty, partial, 94.9/95 percent and full bars must follow exact independent fractions.")
		check(card.clean_value.text.ends_with("已达标" if progress.meets_cleanliness_requirement() else "未达标"), "The threshold marker and rounded labels never change the actual qualification rule.")
		await capture_interface("bars-fixture-" + str(progress.get_cleanliness_percent()) + "-" + str(progress.meets_cleanliness_requirement()))
	tap(&"game_interact")
	await ticks()
	var other: DishBody = game.get_node("PlayableDishes/TrayMug01")
	await aim(other)
	var current_card: Node = OrderHUD.status_card(game, dish)
	var target_card: Node = OrderHUD.status_card(game, other)
	check(current_card != null and target_card != null and current_card != target_card, "A held dish and a different world target must retain separate progress cards.")
	check(not current_card.get_global_rect().intersects(target_card.get_global_rect()), "Two current/target cards must stack without overlapping.")
	await capture_interface("bars-current-and-target")
	print("ORDER_PROGRESS_BARS_OK")

func verify_cleaning_and_pause() -> void:
	source_order = Session.AFTER_BREAKFAST
	var dish: DishBody = await prepare_oil("TrayPlate01", true)
	var region: StainRegionConfig = oil_region(dish)
	var initial: Dictionary = game.get_order_info().duplicate(true)
	await start_wiping(dish, region)
	await wait_foam(dish, region, 0.6)
	await stop_wiping()
	assert_live_info()
	await capture_interface("real-wiping-hud")
	check(ui().info.items[0].cleanliness > initial.items[0].cleanliness and ui().info.items[0].foam > initial.items[0].foam, "Actual original wet-sponging must update information for both dirt and generated foam.")
	# Open during an active stroke; the scene, water and input intentions freeze.
	await start_wiping(dish, region)
	await open_orders()
	var before: Array = [invariants(), amounts(), foam_amounts(), game.state.elapsed_seconds, player.global_transform, camera.global_transform, dish.global_transform, sponge().global_transform]
	for name: StringName in [&"game_move_forward", &"game_interact", &"game_drop", &"game_toggle_close", &"game_return"]:
		tap(name)
	motion(Vector2(10, 10), Vector2(400, 200))
	pointer(MOUSE_BUTTON_LEFT, true, Vector2(8, 8))
	pointer(MOUSE_BUTTON_LEFT, false, Vector2(8, 8))
	click_control(ui().request_button)
	await ticks(8)
	check([invariants(), amounts(), foam_amounts(), game.state.elapsed_seconds, player.global_transform, camera.global_transform, dish.global_transform, sponge().global_transform] == before, "Panel clicks, keys and motion must not drive the world or change paused cleaning/time/poses.")
	check_idle()
	await capture_interface("real-wiping-paused")
	close_orders()
	if is_instance_valid(stroke):
		stroke.enabled = false
	await ticks(6)
	check_idle()
	check(amounts() == before[1] and foam_amounts() == before[2], "Closing the panel must not replay the old held scrub intention.")
	await change_to_sprayer(true)
	var foam_before: int = carry.get_dish_state(dish).get_foam_percent()
	await start_spray(dish, region)
	await wait_rinsed(dish, region, 0.0)
	await stop_spray()
	assert_live_info()
	await capture_interface("real-rinsed-hud")
	check(ui().info.items[0].foam < foam_before, "Actual held spraying must reduce the displayed weighted foam residue.")
	await open_orders()
	await capture_interface("real-rinsed-panel")
	router.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	check(paused and router.orders_open, "Focus loss cannot resume the order panel's paused scene.")
	click_control(ui().close_button)
	check(not paused and not router.interface_open, "The actual return button closes the panel and restores gameplay.")
	await ticks()
	check_idle()
	print("ORDER_INTERFACE_CLEANING_PAUSE_OK")

func verify() -> void:
	replay_gate = ReplayGate.new()
	root.add_child(replay_gate)
	timing_config = {"mouse_hz": 60}
	await verify_progress_widgets()
	await verify_board()
	await verify_requests()
	await verify_walking_orders()
	await verify_cleaning_and_pause()
	await verify_actual_clean_and_rack("TrayPlate01", false)
	await verify_actual_clean_and_rack("TrayMug01", true)
	game.free()
	replay_gate.free()
	if failures == 0:
		print("ORDER_INTERFACE_OK: original live paper, Tab/E/GUI, real cleaning/rinsing and G/E, current requests, missing/unknown state, pause and input isolation.")
	quit(0 if failures == 0 else 1)
