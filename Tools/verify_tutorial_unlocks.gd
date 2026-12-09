extends "res://Tools/verify_order_tutorial.gd"
## Step 43: real fresh-menu completion/skip paths and independent reward records.
## godot --headless --path . --script Tools/verify_tutorial_unlocks.gd
## godot --path . --script Tools/verify_tutorial_unlocks.gd -- --capture

func capture_access(label: String) -> void:
	await process_frame
	await process_frame
	var surface: Control = menu.backdrop if is_instance_valid(menu) else game.get_node("GameHUD/Menu")
	for control: Control in surface.find_children("*", "Button", true, false):
		if control.is_visible_in_tree():
			check(root.get_visible_rect().encloses(control.get_global_rect()), "Access and skip controls must fit the viewport.")
	if DisplayServer.get_name() != "headless" and OS.get_cmdline_user_args().has("--capture"):
		await RenderingServer.frame_post_draw
		check(root.get_texture().get_image().save_png("res://Temp/step43-" + label + ".png") == OK, "Save native tutorial access pixels.")

func check_new_access(progress: RefCounted) -> void:
	check(not progress.tutorial_completed and not progress.tutorial_skipped and progress.points == 0 and progress.completed_orders.is_empty() and progress.first_rewards_claimed.is_empty(), "A new run starts with independent, empty tutorial and reward records.")
	check(progress.is_order_unlocked(Session.FIRST_WASH) and not progress.is_order_unlocked(Session.AFTER_BREAKFAST) and not progress.is_order_unlocked(null), "Only teaching is accessible in fresh progress.")

func verify_locked_menu() -> void:
	await load_menu()
	check_new_access(menu.player_progress)
	await press_menu(&"Orders")
	check(menu.buttons[&"AfterBreakfast"].disabled and not menu.buttons[&"FirstWash"].disabled, "The fresh selector must explain the breakfast lock while retaining teaching.")
	await capture_access("locked-orders")
	var old_id: int = menu.get_instance_id()
	await press_menu(&"AfterBreakfast")
	menu.buttons[&"AfterBreakfast"].pressed.emit()
	check(not menu.start_order(Session.AFTER_BREAKFAST) and not menu._replacement_pending and menu.get_instance_id() == old_id and current_scene == menu, "Disabled UI, delayed signals and direct launch requests cannot bypass locked access.")
	check_new_access(menu.player_progress)
	await enter_from_menu(&"FirstWash", Session.FIRST_WASH)
	check(game.get_next_order() == null and not game.start_order(Session.AFTER_BREAKFAST), "The paused order launcher and next-order route use the same lock.")
	check(not game.skip_tutorial(), "Skipping cannot be triggered through an inactive gameplay menu.")
	var skip: Button = game.get_node("GameHUD/Menu/Center/Panel/Margin/Rows/Orders/SkipTutorial")
	skip.pressed.emit()
	check_new_access(game.player_progress)
	await open_orders()
	check(not game.skip_tutorial(), "An order-detail or result context cannot execute a hidden skip action.")
	close_orders()
	await ticks()
	print("TUTORIAL_ACCESS_LOCK_OK")

func verify_completion_unlock() -> void:
	# This complete lesson assigns neither tutorial stages nor cleaning progress.
	await verify_lesson(true)
	if failures != 0: return
	var progress: RefCounted = game.player_progress
	check(progress.tutorial_completed and not progress.tutorial_skipped and progress.first_rewards_claimed.has(&"first_wash") and progress.points == 50, "Actual first teaching settlement records completion and first reward without recording a skip.")
	check(progress.is_order_unlocked(Session.AFTER_BREAKFAST) and not ui().result_next.disabled, "Genuine completion unlocks breakfast immediately on the existing result page.")
	check(not game.skip_tutorial() and not progress.tutorial_skipped, "A settled lesson cannot be converted to a skip by a stale callback.")
	await capture_result("step43-real-completion")
	await replace_from_game(ui().result_next, Session.AFTER_BREAKFAST)
	check(game.player_progress == progress and game.tutorial == null and progress.points == 50, "The real next button creates the unlocked breakfast without duplicating teaching rewards.")
	print("TUTORIAL_COMPLETION_UNLOCK_OK")

func verify_skip_unlock() -> void:
	await load_menu()
	check_new_access(menu.player_progress)
	await enter_from_menu(&"Start", Session.FIRST_WASH)
	var progress: RefCounted = game.player_progress
	var attempt_id: int = game._attempt_id
	var bottle: Node3D = game.get_node("WorldCleaningTools").soap_bottle
	await aim(bottle)
	tap(&"game_interact")
	await aim(game.get_node("PlayableDishes/TrayPlate01"))
	click()
	await ticks(4)
	check(game.get_node("SoapApplication").active and carry.held_soap() == bottle, "Skip cleanup begins during an actual held original pump stroke.")
	open_pause(false)
	var skip: Button = game.get_node("GameHUD/Menu/Center/Panel/Margin/Rows/Orders/SkipTutorial")
	var breakfast: Button = game.get_node("GameHUD/Menu/Center/Panel/Margin/Rows/Orders/AfterBreakfast")
	check(skip.is_visible_in_tree() and breakfast.disabled and paused and not lesson().panel.visible, "Pause exposes skip, explains locked breakfast and hides teaching guidance.")
	await capture_access("skip-pause")
	# A failed destination preflight cannot mark skipped or discard this kitchen.
	var layout: KitchenLayoutConfig = registry.layout
	registry.layout = layout.duplicate(true)
	registry.layout.slots.clear()
	var before: Array = [invariants(), amounts(), foam_amounts(), game.state.elapsed_seconds]
	check(not game.skip_tutorial() and not game._replacement_pending and paused, "Invalid breakfast preparation must preserve the current paused attempt.")
	check_new_access(progress)
	check([invariants(), amounts(), foam_amounts(), game.state.elapsed_seconds] == before, "Rejected skip does not clean, move, count time or mutate current gameplay.")
	registry.layout = layout
	game.last_errors.clear()
	game._show_errors()
	var old_ids: Array[int] = watch_replacement(game)
	old_ids.append(lesson().get_instance_id())
	old_ids.append(lesson().panel.get_instance_id())
	click_control(skip)
	check(not game.skip_tutorial(), "A duplicate skip cannot queue another scene or create another award.")
	await confirm_requested_action()
	await wait_replacement(old_ids, progress)
	bind_game(arrived)
	source_order = Session.AFTER_BREAKFAST
	await ticks(3)
	check_fresh(source_order)
	check(progress.tutorial_skipped and not progress.tutorial_completed and progress.points == 0 and progress.completed_orders.is_empty() and progress.first_rewards_claimed.is_empty() and not progress.has_result(attempt_id), "Skipping grants access only: no receipt, completion, points or consumed first reward.")
	check(progress.is_order_unlocked(Session.AFTER_BREAKFAST) and game.tutorial == null and not game.skip_tutorial(), "Breakfast is immediately playable, has no lesson and cannot execute a teaching-only skip.")
	open_pause(false)
	await return_through_button(game.get_node("GameHUD/Menu/Center/Panel/Margin/Rows/Orders/MainMenu"))
	await press_menu(&"Orders")
	check(not menu.buttons[&"AfterBreakfast"].disabled and menu.buttons[&"FirstWash"].text.contains("重玩教学"), "Returning after a skip retains breakfast access and an explicit teaching replay entry.")
	await capture_access("skipped-unlocked-orders")
	await enter_from_menu(&"AfterBreakfast", Session.AFTER_BREAKFAST)
	open_pause(false)
	await return_through_button(game.get_node("GameHUD/Menu/Center/Panel/Margin/Rows/Orders/MainMenu"))
	await press_menu(&"Orders")
	await enter_from_menu(&"FirstWash", Session.FIRST_WASH)
	check(game.player_progress == progress and lesson().step == Lesson.Step.WALK and progress.points == 0, "Menu replay starts teaching fresh while retaining its independent skip history.")
	print("TUTORIAL_SKIP_UNLOCK_OK")
	# The previously skipped attempt did not consume eligibility. Complete a real
	# menu-replayed lesson with all original surfaces, then inspect the receipt.
	await verify_lesson(true)
	if failures != 0: return
	check(progress.tutorial_skipped and progress.tutorial_completed and progress.completed_orders[&"first_wash"] == 1 and progress.first_rewards_claimed.has(&"first_wash"), "Later real completion preserves skip history while independently recording completion and first reward.")
	check(game.get_settlement_result().first_bonus == 20 and progress.points == 50, "First genuine completion after skipping still receives its configured first extra.")
	await capture_result("step43-completed-after-skip")
	await replace_from_game(ui().result_replay, Session.FIRST_WASH)
	check(progress.tutorial_skipped and progress.tutorial_completed and progress.points == 50 and lesson().step == Lesson.Step.WALK, "Replay cannot reset access, history or existing rewards.")
	# Separate explicit known-state fixture for repeat reward rules; the two full
	# lessons above have not assigned cleanliness, foam or teaching stages.
	await open_orders()
	seed_ready_order([0.0])
	check(ui().request_settlement(), "An independently prepared repeat completion may settle once.")
	var receipt: Dictionary = game.get_settlement_result()
	check(not receipt.first_completion and receipt.first_bonus == 0 and receipt.awarded_points == 30 and progress.points == 80 and progress.completed_orders[&"first_wash"] == 2, "Repeating after skip and completion pays the base only, never another first extra.")
	check(game.settle_order() == receipt and progress.points == 80 and progress.completed_orders[&"first_wash"] == 2, "Duplicate settlement remains idempotent with separate tutorial history.")
	print("TUTORIAL_SKIP_REWARD_SEPARATION_OK")

func verify() -> void:
	replay_gate = ReplayGate.new()
	root.add_child(replay_gate)
	timing_config = {"mouse_hz": 60}
	await verify_locked_menu()
	if failures == 0:
		await verify_completion_unlock()
	if failures == 0:
		await verify_skip_unlock()
	if is_instance_valid(game):
		game.free()
	if is_instance_valid(menu):
		menu.free()
	replay_gate.free()
	if failures == 0:
		print("TUTORIAL_UNLOCKS_OK: fresh locks, actual completion and skip/replay, atomic cleanup and separate first rewards.")
	quit(0 if failures == 0 else 1)
