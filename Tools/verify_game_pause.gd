extends "res://Tools/verify_dish_manipulation.gd"
## Import first. Headless checks: godot --headless --path . --script Tools/verify_game_pause.gd
## Window/UI captures: godot --path . --script Tools/verify_game_pause.gd -- --capture

func esc() -> void:
	for pressed in [true, false]:
		var event := InputEventKey.new()
		event.physical_keycode = KEY_ESCAPE
		event.pressed = pressed
		root.push_input(event, true)

func pointer(code: MouseButton, pressed: bool, point: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = code
	event.pressed = pressed
	event.position = point
	root.push_input(event, true)

func open_pause(focus_loss: bool) -> void:
	var tool: CleaningTool = carry.held_tool()
	var tool_pose: Transform3D = tool.global_transform if tool != null else Transform3D.IDENTITY
	if focus_loss:
		router.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	else:
		esc()
	check(paused and router.interface_open and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "Esc/focus must pause the whole scene and release the cursor immediately.")
	check((game.get_node("GameHUD/Menu") as Control).is_visible_in_tree(), "A usable menu must be visible while the scene is paused.")
	if tool != null:
		check(tool.global_transform.is_equal_approx(tool_pose), "Opening pause must not move the tool away from its frozen hose/contact pose.")

func resume(click_button: bool) -> void:
	if click_button:
		var control := game.get_node("GameHUD/Menu/Center/Panel/Margin/Rows/Resume") as Button
		for pressed in [true, false]:
			pointer(MOUSE_BUTTON_LEFT, pressed, control.get_global_rect().get_center())
	else:
		esc()
	check(not paused and not router.interface_open, "Physical Esc and actual GUI clicks must both resume a paused scene.")

func check_idle() -> void:
	check(router.get_movement_vector() == Vector2.ZERO and router.get_dish_rotation_axis() == 0.0 and not carry.contact_active and not carry.get("_using") and not carry.get("_rotating"), "Pause/resume must clear movement, use and both rotation intentions.")

func frozen_interval() -> void:
	var poses: Dictionary = {}
	var velocities: Dictionary = {}
	for node: Node3D in game.find_children("*", "Node3D", true, false):
		poses[node] = node.transform
		if node is RigidBody3D:
			velocities[node] = [node.linear_velocity, node.angular_velocity]
	var focus := game.get_node("ImmersionFocus") as ImmersionFocus
	var amount: float = focus.focus_amount
	var mode: GameInput.HandMode = router.hand_mode
	var hand_nodes: Array = [carry.hands[0], carry.hands[1]]
	# These events occur behind UI; holding them across resume must not replay them.
	for name: StringName in [&"game_move_forward", &"game_return", &"game_interact", &"game_toggle_close", &"game_drop", &"game_tool_sponge"]:
		action(name, true)
	pointer(MOUSE_BUTTON_LEFT, true, Vector2(8, 8))
	pointer(MOUSE_BUTTON_MIDDLE, true, Vector2(8, 8))
	wheel(true)
	motion(Vector2(20, 20), Vector2(300, 180))
	router.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
	await ticks(24)
	check(paused and router.interface_open and router.hand_mode == mode, "Regaining focus and waiting must never automatically resume or change mode.")
	check(carry.hands[0] == hand_nodes[0] and carry.hands[1] == hand_nodes[1], "Blocked inputs must not pick up, drop, return or exchange the original items.")
	for node: Node3D in poses:
		check(node.transform.is_equal_approx(poses[node]), "Every original scene pose, tool mesh and hose link must remain frozen: " + str(node.get_path()))
	for body: RigidBody3D in velocities:
		check(body.linear_velocity.is_equal_approx(velocities[body][0]) and body.angular_velocity.is_equal_approx(velocities[body][1]), "Pausing physics must retain free-body velocities for continuation.")
	check(is_equal_approx(focus.focus_amount, amount), "The blur tween must freeze at the same value as the F movement tween.")
	if carry.held_tool() != null and carry.held_tool().tool_kind == ToolState.Tool.SPRAYER:
		check_sprayer_hose(carry.held_tool())
	check_idle()

func capture(name: String) -> void:
	if DisplayServer.get_name() == "headless" or not OS.get_cmdline_user_args().has("--capture"):
		return
	await RenderingServer.frame_post_draw
	var picture: Image = root.get_texture().get_image()
	check(picture.save_png("res://Temp/step18-" + name + ".png") == OK, "Pause verification image must save.")

func verify_walking() -> void:
	for focus_loss in [false, true]:
		await load_game()
		await pose_at(Vector3(0, 0.03, 1.2), 180, 0)
		var start: Vector3 = player.global_position
		action(&"game_move_forward", true)
		await ticks(6)
		check(player.global_position.distance_to(start) > 0.05, "The walking fixture must actually be moving before interruption.")
		button(MOUSE_BUTTON_RIGHT, true)
		check(camera.fov < 40.0, "Walking fixture must have active FOV zoom before interruption.")
		open_pause(focus_loss)
		var view: Transform3D = camera.global_transform
		check(camera.fov > 40.0, "Pause must restore the original zoom FOV.")
		await frozen_interval()
		await capture("walking-paused")
		resume(focus_loss)
		# Inject immediately, before the OS-generated capture packet can consume it.
		motion(Vector2(50, 50), Vector2(800, 500))
		check(camera.global_transform.is_equal_approx(view), "The first mouse packet after recapture must be discarded.")
		await ticks(5)
		check(camera.global_transform.is_equal_approx(view), "Resume must not replay old walking or accumulated look motion.")
		check_idle()
		motion(Vector2(50, 50), Vector2(2, 1))
		check(not camera.global_transform.is_equal_approx(view), "Fresh look must work after recapture.")
		start = player.global_position
		action(&"game_move_forward", true)
		await ticks(4)
		action(&"game_move_forward", false)
		check(player.global_position.distance_to(start) > 0.03, "Fresh movement must work after explicit resume.")
	print("PAUSE_WALK_OK")

func verify_held_and_close() -> void:
	for kind in [ToolState.Tool.SPONGE, ToolState.Tool.SPRAYER]:
		for focus_loss in [false, true]:
			var tool_first: bool = focus_loss
			if not await pair("TrayMug01" if tool_first else "TrayPlate01", kind, tool_first):
				return
			await pose_at(Vector3(0, 0.03, 0.9), 0, -15)
			var dish: DishBody = carry.held_dish
			var tool: CleaningTool = carry.held_tool()
			# Pickup has committed synchronously; pause before another solve or pickup.
			button(MOUSE_BUTTON_MIDDLE, true)
			motion(root.get_visible_rect().size * 0.5, Vector2(3, 2))
			open_pause(focus_loss)
			await frozen_interval()
			resume(focus_loss)
			await ticks()
			check_pair(dish, tool, 1 if tool_first else 0, dish.get_instance_id(), dish.get_rid())
			var angle: Basis = dish.global_basis
			var hand_rotation: Basis = carry.get_selected_dish_item().rotation
			motion(root.get_visible_rect().size * 0.5, Vector2(20, 10))
			check(carry.get_selected_dish_item().rotation.is_equal_approx(hand_rotation), "The old middle hold must not rotate a resumed ordinary dish.")
			await pose_at(Vector3(0, 0.03, 0.9), 0, -15)
			# Both movement and blur must pause during entry and return.
			for entering in [true, false]:
				tap(&"game_toggle_close")
				await ticks(3)
				check(router.hand_mode == GameInput.HandMode.TRANSITION, "F must be in flight before pausing.")
				open_pause(focus_loss)
				await frozen_interval()
				await capture("entry-paused" if entering else "exit-paused")
				resume(focus_loss)
				await wait_transition()
				await ticks()
				check(router.hand_mode == (GameInput.HandMode.CLOSE_UP if entering else GameInput.HandMode.CARRYING), "Resume must complete the original F destination once.")
				check_pair(dish, tool, 1 if tool_first else 0, dish.get_instance_id(), dish.get_rid())
				check_idle()
				if entering:
					# Real active surface use, then key rotation, each interrupted separately.
					var cursor: Vector2 = nearest_surface_cursor(dish)
					motion(cursor)
					button(MOUSE_BUTTON_LEFT, true)
					motion(cursor + Vector2(0.01, 0), Vector2(0.01, 0))
					await ticks(1)
					check(carry.contact_active, "Pause-use fixture must first have actual tool contact.")
					open_pause(focus_loss)
					await frozen_interval()
					await capture("close-paused")
					resume(focus_loss)
					await ticks()
					check_idle()
					action(&"game_return", true)
					await ticks(3)
					open_pause(focus_loss)
					await frozen_interval()
					angle = dish.global_basis
					resume(focus_loss)
					await ticks(4)
					check(dish.global_basis.is_equal_approx(angle), "Resume must not continue an old held Q/E rotation.")
			print("PAUSE_PAIR_OK: ", kind, " focus_loss=", focus_loss)

func verify_free_physics() -> void:
	for focus_loss in [false, true]:
		await load_game()
		var dish := game.get_node("PlayableDishes/" + ("TrayMug01" if focus_loss else "TrayPlate01")) as DishBody
		await aim(dish)
		tap(&"game_interact")
		await ticks()
		open_pause(focus_loss)
		await frozen_interval()
		resume(focus_loss)
		check(carry.held_dish == dish and carry.held_count() == 1, "A just-picked original dish must survive pause/resume without duplicate pickup.")
		await pose_at(Vector3(0, 0.03, 1.2), 180, 0)
		tap(&"game_drop")
		await ticks(2)
		check(dish.location == DishBody.Location.WORLD and not dish.motion_body.freeze and dish.motion_body.linear_velocity.length() > 0.01, "G must create a genuinely falling original dish before pausing.")
		open_pause(focus_loss)
		await frozen_interval()
		var pose: Transform3D = dish.motion_body.global_transform
		resume(focus_loss)
		await ticks(5)
		check(not dish.motion_body.global_transform.is_equal_approx(pose) and dish.location == DishBody.Location.WORLD and carry.held_count() == 0, "Free gravity must continue after resume without re-pickup or a second drop.")
		# Removing a paused scene must not poison the next F6 or gameplay instance.
		open_pause(focus_loss)
		game.free()
		game = null
		check(not paused, "Scene teardown while paused must release its pause ownership.")
	print("PAUSE_FREE_PHYSICS_OK")

func verify_world_use() -> void:
	for kind in [ToolState.Tool.SPONGE, ToolState.Tool.SPRAYER]:
		await load_game()
		var dish := game.get_node("PlayableDishes/TrayPlate01") as DishBody
		var tool := game.find_child("SpongeTool" if kind == ToolState.Tool.SPONGE else "SprayerTool", true, false) as CleaningTool
		await aim(tool)
		tap(&"game_interact")
		await ticks()
		await aim(dish)
		button(MOUSE_BUTTON_LEFT, true)
		await ticks(4)
		check(carry.contact_active and carry.contact_dish == dish, "Ordinary tool fixture must start in continuous real contact.")
		var slot: KitchenSlot = registry.find_occupied_slot(dish.instance_id)
		open_pause(kind == ToolState.Tool.SPRAYER)
		await frozen_interval()
		resume(kind == ToolState.Tool.SPRAYER)
		await ticks(4)
		check_idle()
		check(slot.state.occupant_id == dish.instance_id and carry.held_tool() == tool and carry.held_count() == 1, "Pausing ordinary use must preserve placed occupancy and the original tool.")
		button(MOUSE_BUTTON_LEFT, true)
		await ticks(4)
		check(carry.contact_active, "A fresh left press must restore ordinary tool use after resume.")
		button(MOUSE_BUTTON_LEFT, false)
	print("PAUSE_WORLD_USE_OK")

func verify() -> void:
	await verify_walking()
	await verify_held_and_close()
	await verify_world_use()
	await verify_free_physics()
	var viewer := (load("res://Scenes/kitchen-demo.tscn") as PackedScene).instantiate()
	root.add_child(viewer)
	await ticks()
	check(viewer.get_node_or_null("GamePause") == null and not paused, "F6 must remain independent and runnable after paused gameplay cleanup.")
	viewer.free()
	await ticks()
	if failures == 0:
		print("GAME_PAUSE_OK: scene physics, F/blur tweens, tools, fresh input, UI and focus recovery.")
		quit(0)
	else:
		push_error("GAME_PAUSE_FAILED: %d check(s) failed." % failures)
		quit(1)
