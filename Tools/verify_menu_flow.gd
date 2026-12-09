extends "res://Tools/verify_order_settlement.gd"
## Step 41: real menu/result buttons, fresh attempts and shared run progress.
## godot --headless --path . --script Tools/verify_menu_flow.gd
## godot --path . --script Tools/verify_menu_flow.gd -- --capture
## godot --headless --path . --script Tools/verify_menu_flow.gd -- --quit-check

var menu: Node3D
var arrived: Node3D

func press_menu(id: StringName) -> void:
	# Containers must finish layout after a page becomes visible before input.
	await process_frame
	await process_frame
	click_control(menu.buttons[id])

func load_menu() -> void:
	if is_instance_valid(game):
		game.free()
	game = null
	if is_instance_valid(menu):
		menu.free()
	menu = (load(Session.MENU_SCENE) as PackedScene).instantiate() as Node3D
	root.add_child(menu)
	current_scene = menu
	await process_frame
	await process_frame

func capture_menu(label: String) -> void:
	await process_frame
	await process_frame
	check(not paused and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "The standalone main menu owns no scene pause or captured cursor.")
	check(menu.find_children("*", "RigidBody3D", true, false).is_empty() and not menu.has_node("DishCarry"), "The main menu cannot retain a gameplay kitchen or detached bodies.")
	for button: Button in menu.buttons.values():
		if button.is_visible_in_tree():
			check(root.get_visible_rect().encloses(button.get_global_rect()), "Visible menu buttons must fit in the viewport.")
	if DisplayServer.get_name() != "headless" and OS.get_cmdline_user_args().has("--capture"):
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png("res://Temp/step41-" + label + ".png") == OK, "Save native main menu pixels.")

func watch_replacement(node: Node3D) -> Array[int]:
	arrived = null
	node.replaced.connect(func(next: Node3D) -> void: arrived = next, CONNECT_ONE_SHOT)
	var ids: Array[int] = [node.get_instance_id()]
	for child: Node in node.find_children("*", "RigidBody3D", true, false):
		ids.append(child.get_instance_id())
	for path: String in ["DishCarry", "FaucetWater", "SoapApplication", "WorldCleaningTools", "ImmersionFocus", "PlayableDishes"]:
		if node.has_node(path):
			ids.append(node.get_node(path).get_instance_id())
	return ids

func wait_replacement(old_ids: Array[int], progress: RefCounted) -> void:
	var deadline: int = Time.get_ticks_msec() + 5000
	while arrived == null and Time.get_ticks_msec() < deadline:
		await process_frame
	check(arrived != null and current_scene == arrived, "A real menu/result action must replace the actual current scene.")
	await process_frame
	for id: int in old_ids:
		check(not is_instance_id_valid(id), "Old roots, tools, effects and detached motion bodies must all be released.")
	check(arrived.player_progress == progress, "Every transition must retain the same run reward/completion owner.")

func enter_from_menu(id: StringName, config: OrderConfig) -> void:
	var progress: RefCounted = menu.player_progress
	var old_ids: Array[int] = watch_replacement(menu)
	await press_menu(id)
	check(not menu.start_order(config), "Rapid repeat start cannot create a parallel kitchen.")
	await wait_replacement(old_ids, progress)
	bind_game(arrived)
	menu = null
	source_order = config
	await ticks(3)
	check_fresh(config)
	check(not ui().result_panel.visible and not ui().panel.visible, "Starting a new order cannot replay an old result or menu click.")

func replace_from_game(button: Button, config: OrderConfig) -> void:
	await process_frame
	await process_frame
	var progress: RefCounted = game.player_progress
	var old_ids: Array[int] = watch_replacement(game)
	click_control(button)
	await confirm_requested_action()
	check(not game.restart_order(), "A pending result transition must reject a second replacement.")
	await wait_replacement(old_ids, progress)
	bind_game(arrived)
	source_order = config
	await ticks(3)
	check_fresh(config)

func return_through_button(button: Button) -> void:
	await process_frame
	await process_frame
	check(root.get_visible_rect().encloses(button.get_global_rect()), "The actual return-to-menu button must fit within the viewport.")
	if DisplayServer.get_name() != "headless" and OS.get_cmdline_user_args().has("--capture") and game.get_node("GameHUD/Menu").visible:
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png("res://Temp/step41-pause-menu.png") == OK, "Save the real pause menu with the return action.")
	var progress: RefCounted = game.player_progress
	var old_ids: Array[int] = watch_replacement(game)
	click_control(button)
	await confirm_requested_action()
	check(not game.return_to_menu(), "Repeated return cannot create duplicate menus.")
	await wait_replacement(old_ids, progress)
	menu = arrived
	game = null
	await capture_menu("returned-home")

func capture_loop_result(label: String) -> void:
	await capture_result(label)
	for button: Button in [ui().result_replay, ui().result_next, ui().result_menu]:
		check(root.get_visible_rect().encloses(button.get_global_rect()), "Replay/next/menu controls must fit within the final result screen.")
	await verify_result_stays()
	if DisplayServer.get_name() != "headless" and OS.get_cmdline_user_args().has("--capture"):
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png("res://Temp/step41-" + label + ".png") == OK, "Save final result loop buttons.")

func verify_menu_pages() -> void:
	check(ProjectSettings.get_setting("application/run/main_scene") == Session.MENU_SCENE, "F5 must enter the formal main menu.")
	await load_menu()
	await capture_menu("main-menu")
	await press_menu(&"Orders")
	check(menu.current_page == &"Orders", "The real order selector must open both formal orders.")
	await capture_menu("order-selection")
	esc()
	check(menu.current_page == &"Home", "Esc returns from order selection without exiting the app.")
	await press_menu(&"Settings")
	check(menu.current_page == &"Settings", "The settings entry must open its own page.")
	await capture_menu("settings-entry")
	await press_menu(&"SettingsBack")
	var count: int = root.get_child_count()
	var bad: OrderConfig = Session.FIRST_WASH.duplicate()
	bad.base_reward = -1
	check(not menu.start_order(bad) and current_scene == menu and root.get_child_count() == count and menu.player_progress.points == 0 and menu.error_label.visible, "Failed preflight must preserve menu, progress and scene ownership without a partial kitchen.")
	await press_menu(&"Orders")
	await press_menu(&"OrdersBack")
	await enter_from_menu(&"Start", Session.FIRST_WASH)
	check(not game.start_next_order(), "Next order cannot bypass current settlement.")
	print("MENU_PAGES_OK")

func verify_result_loop() -> void:
	await open_orders()
	seed_ready_order([0.0])
	check(ui().request_settlement(), "Known ready first order must settle before result actions.")
	check(game.player_progress.points == 50 and not ui().result_next.disabled, "First settlement earns its reward and enables the next formal order.")
	await capture_loop_result("first-result-actions")
	await replace_from_game(ui().result_replay, Session.FIRST_WASH)
	check(game.player_progress.points == 50 and game.player_progress.completed_orders[&"first_wash"] == 1, "Replay neither erases nor repeats the old award.")
	await open_orders()
	seed_ready_order([0.0])
	check(ui().request_settlement() and game.get_settlement_result().awarded_points == 30 and game.player_progress.points == 80, "Actual replay earns base points without the first extra.")
	await replace_from_game(ui().result_next, Session.AFTER_BREAKFAST)
	check(game.player_progress.points == 80 and game.get_node("PlayableDishes").get_child_count() == 3, "Next order creates exactly two original plates and one mug with retained points.")
	await open_orders()
	seed_ready_order([0.0, 0.3, 0.6])
	check(ui().request_settlement() and game.player_progress.points == 167, "The second formal order retains independent first eligibility.")
	var receipt: Dictionary = game.get_settlement_result()
	check(ui().result_next.disabled and ui().result_next.text == "已是最后一单" and game.get_next_order() == null and not game.start_next_order(), "The last order must explicitly disable next and never target missing content.")
	await capture_loop_result("last-result-actions")
	click_control(ui().result_next)
	await ticks(3)
	check(game.get_settlement_result() == receipt and not game._replacement_pending and game.player_progress.points == 167, "A disabled last-order action cannot replace the scene or re-award results.")
	await return_through_button(ui().result_menu)
	check(menu.player_progress.points == 167 and menu.player_progress.completed_orders[&"first_wash"] == 2, "Returning to the main menu preserves all committed run progress.")
	await press_menu(&"Orders")
	await enter_from_menu(&"AfterBreakfast", Session.AFTER_BREAKFAST)
	check(game.player_progress.points == 167 and not game.is_settled(), "Re-entering through order selection starts a fresh attempt without losing rewards.")
	open_pause(false)
	await return_through_button(game.get_node("GameHUD/Menu/Center/Panel/Margin/Rows/Orders/MainMenu"))
	await press_menu(&"Orders")
	await enter_from_menu(&"FirstWash", Session.FIRST_WASH)
	check(game.player_progress.points == 167, "Both formal orders remain accessible through menu selection without granting new points.")
	print("MENU_RESULT_LOOP_OK")

func verify_dirty_returns() -> void:
	# Actual input preparations, distinct from the known ready fixtures above.
	source_order = Session.FIRST_WASH
	var dish: DishBody = await prepare_oil("TrayPlate01", true)
	await start_wiping(dish, oil_region(dish))
	await wait_foam(dish, oil_region(dish), 0.4)
	await stop_wiping()
	tap(&"game_toggle_close")
	open_pause(false)
	await return_through_button(game.get_node("GameHUD/Menu/Center/Panel/Margin/Rows/Orders/MainMenu"))
	await enter_from_menu(&"Start", Session.FIRST_WASH)
	# An original depressed pump and its jet must disappear with the old tree.
	var bottle: Node3D = game.get_node("WorldCleaningTools").soap_bottle
	await aim(bottle)
	tap(&"game_interact")
	await aim(game.get_node("PlayableDishes/TrayPlate01"))
	click()
	await ticks(4)
	check(game.get_node("SoapApplication").active and carry.held_soap() == bottle, "This cleanup must begin during a real original pump stroke.")
	open_pause(false)
	await return_through_button(game.get_node("GameHUD/Menu/Center/Panel/Margin/Rows/Orders/MainMenu"))
	await enter_from_menu(&"Start", Session.FIRST_WASH)
	dish = game.get_node("PlayableDishes/TrayPlate01")
	await aim(dish)
	tap(&"game_interact")
	await pose_at(Vector3(0, 0.03, 1.2), 180, 0)
	tap(&"game_drop")
	await ticks(2)
	check(dish.location == DishBody.Location.WORLD, "This cleanup must include an actual detached gravity body.")
	open_pause(false)
	await return_through_button(game.get_node("GameHUD/Menu/Center/Panel/Margin/Rows/Orders/MainMenu"))
	await enter_from_menu(&"Start", Session.FIRST_WASH)
	print("MENU_DIRTY_CLEANUP_OK")

func verify() -> void:
	if OS.get_cmdline_user_args().has("--quit-check"):
		await load_menu()
		await press_menu(&"Quit")
		print("MENU_QUIT_OK: actual main menu exit button.")
		await create_timer(2.0, true).timeout
		push_error("The quit button did not exit the application.")
		quit(1)
		return
	replay_gate = ReplayGate.new()
	root.add_child(replay_gate)
	timing_config = {"mouse_hz": 60}
	await verify_menu_pages()
	await verify_result_loop()
	await verify_dirty_returns()
	game.free()
	var viewer := (load("res://Scenes/kitchen-demo.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(viewer)
	await process_frame
	await process_frame
	check(viewer.get_node("Dishes").get_child_count() == 7 and not viewer.has_node("OrderInterface") and not viewer.has_node("GameHUD"), "F6 retains its independent original viewer without menus or gameplay state.")
	viewer.free()
	replay_gate.free()
	# Drain renderer commands after freeing the separate viewer's textures.
	await process_frame
	await process_frame
	if failures == 0:
		print("MENU_FLOW_OK: entry, selection/settings, replay/next/last, menu returns, shared rewards, real dirty cleanup and F6 isolation.")
	quit(0 if failures == 0 else 1)
