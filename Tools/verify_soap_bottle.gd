extends "res://Tools/verify_game_pause.gd"
## Step 28: real exclusive bottle pickup/return; pumping is checked separately.
## godot --headless --path . --script Tools/verify_soap_bottle.gd
## godot --path . --script Tools/verify_soap_bottle.gd -- --capture

const SoapBottle = preload("res://Scripts/Tools/soap_bottle.gd")
const WorldTools = preload("res://Scripts/Tools/world_cleaning_tools.gd")

func bottle() -> SoapBottle:
	return (game.get_node("WorldCleaningTools") as WorldTools).soap_bottle

func state() -> ToolState:
	return (game.get_node("FaucetSwitch") as FaucetSwitch).state

func key_e(pressed: bool, echo: bool = false) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_E
	event.pressed = pressed
	event.echo = echo
	root.push_input(event, true)

func aim_bottle() -> void:
	camera.look_at(bottle().home_point())
	await ticks()

func snapshot() -> Array:
	var values: Array = [state().faucet_is_on, state().sponge_is_wet]
	for slot: KitchenSlot in registry.slots.values():
		values.append(slot.state.occupant_id)
	for dish: DishState in carry.dish_states.values():
		values.append([dish.instance_id, dish.is_held, dish.current_slot_id, dish.detergent_applied])
		for region: StainRegionState in dish.stain_regions.values():
			values.append([region.initial_amount, region.remaining_amount, region.foam_amount])
	return values

func blocker(point: Vector3, size: Vector3 = Vector3(0.2, 0.2, 0.02)) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = MeshSurfaceCollision.ENVIRONMENT_LAYER
	body.collision_mask = 0
	var collision := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	collision.shape = box
	body.add_child(collision)
	game.add_child(body)
	body.global_transform = Transform3D(camera.global_basis, point)
	return body

func capture(name: String) -> void:
	if DisplayServer.get_name() == "headless" or not OS.get_cmdline_user_args().has("--capture"):
		return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png("res://Temp/step28-" + name + ".png") == OK, "Bottle capture must save.")

func check_bottle_view() -> void:
	var screen: Rect2 = camera.get_viewport().get_visible_rect()
	var fits: bool = true
	for mesh: MeshInstance3D in bottle().find_children("*", "MeshInstance3D", true, false):
		for vertex in mesh.mesh.get_faces():
			var point: Vector3 = mesh.to_global(vertex)
			fits = fits and -camera.to_local(point).z > camera.near + 0.005 and screen.has_point(camera.unproject_position(point))
	check(fits, "Every original bottle vertex must stay visible and clear of the near plane.")
	check(absf(bottle().global_basis.determinant() - 1.0) < 0.0001, "Carry must preserve bottle scale.")

func verify_pickup_return() -> void:
	await load_game()
	var original: SoapBottle = bottle()
	var identity: int = original.get_instance_id()
	var rid: RID = original.get_rid()
	var visual: Node3D = original.get_node("SoapDispenser")
	var home: Transform3D = original.home_pose
	var unchanged: Array = snapshot()
	check(not state().soap_bottle_is_held and original.global_transform.is_equal_approx(home), "A fresh bottle starts at its complete home pose with shared held state false.")
	check(visual.get_node_or_null("SurfaceCollision") == null, "No environment snapshot collision may remain attached to the bottle visual.")
	check(original.find_children("*", "MeshInstance3D", true, false).size() == 9, "Keep the nine original imported bottle meshes.")
	await aim_bottle()
	check(targeting.current_soap == original and router.target == GameInput.Target.SOAP_BOTTLE, "A real first bottle surface must route the SOAP_BOTTLE target.")
	var label := game.get_node("GameHUD/Crosshair/TargetName") as Label
	check(label.is_visible_in_tree() and label.text.contains("E 拿取"), "Empty hands must see the bottle pickup hint.")
	await capture("home")
	click()
	check(carry.held_count() == 0, "Bottle pickup is E only, not left click.")
	key_e(true)
	key_e(true, true)
	await ticks(12)
	key_e(false)
	check(carry.held_soap() == original and carry.hands[0].node == original and carry.hands[1] == null and carry.held_count() == 1, "E takes the same bottle into one stable hand exclusively; echo must not return it.")
	if carry.held_soap() == null:
		return
	check(state().soap_bottle_is_held and router.hand_mode == GameInput.HandMode.SOAP_BOTTLE and not router.carrying_dish and router.selected_tool == ToolState.Tool.NONE, "The actual inventory must drive exclusive mode and the existing shared ToolState.")
	check(original.get_instance_id() == identity and original.get_rid() == rid and original.get_node("SoapDispenser") == visual, "Pickup must retain the original body, RID and imported visual.")
	check(targeting.excluded_bodies == [rid] and targeting.query_soap() == null, "The held bottle must exclude its own surface from world rays.")
	# Probe the vacated bottle footprint without reaching the backsplash behind it.
	var old_home := PhysicsRayQueryParameters3D.create(home.origin + Vector3(0, 0.12, 0.06), home.origin + Vector3(0, 0.12, -0.06), MeshSurfaceCollision.QUERY_MASK)
	check(camera.get_world_3d().direct_space_state.intersect_ray(old_home).is_empty(), "Picking up must leave no phantom solid at the original bottle position.")
	check(snapshot() == unchanged, "Picking up must not change dishes, slots, dirt, foam, detergent, wetness or supply.")
	check_bottle_view()
	await capture("held")
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var shown: Image = root.get_texture().get_image()
		visual.hide()
		await RenderingServer.frame_post_draw
		var hidden: Image = root.get_texture().get_image()
		visual.show()
		var changed: int = 0
		for y in range(0, shown.get_height(), 2):
			for x in range(0, shown.get_width(), 2):
				var a: Color = shown.get_pixel(x, y)
				var b: Color = hidden.get_pixel(x, y)
				if absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) > 0.05:
					changed += 1
		check(changed > 60, "Native pixels must prove the original held bottle is visibly drawn.")
	await aim_bottle()
	tap(&"game_interact")
	await ticks()
	check(carry.held_count() == 0 and not state().soap_bottle_is_held and router.hand_mode == GameInput.HandMode.EMPTY, "E at a visible nearby original location returns to empty mode.")
	check(original.get_parent() == original.home_parent and original.global_transform.is_equal_approx(home) and original.get_instance_id() == identity and original.get_rid() == rid, "Return must restore the complete original home pose and same identity.")
	check(snapshot() == unchanged and targeting.excluded_bodies.is_empty(), "Return clears only bottle ownership and restores query exclusions.")
	await aim_bottle()
	check(targeting.query_soap() == original, "Returned bottle triangles must be pickable again.")
	await capture("returned")
	print("SOAP_PICKUP_RETURN_OK")

func verify_refusal() -> void:
	await load_game()
	await aim_bottle()
	camera.look_at(Vector3(0, 2, -2))
	tap(&"game_interact")
	check(carry.held_soap() == null, "A stale bottle target must requery and reject a changed view.")
	await stand(Vector3(0.535, 0.03, 2.5))
	await aim_bottle()
	router.command_requested.emit(&"pickup_soap", true)
	check(targeting.current_soap == null and carry.held_count() == 0, "Beyond 2 m neither cached nor direct intentions may pick up the bottle.")
	await stand(Vector3(0, 0.03, 0.8))
	await aim_bottle()
	var barrier: StaticBody3D = blocker(camera.global_position.lerp(bottle().home_point(), 0.5))
	await ticks()
	router.command_requested.emit(&"pickup_soap", true)
	check(targeting.current_soap == null and carry.held_count() == 0, "The first foreground solid must block bottle pickup.")
	barrier.free()
	await aim_bottle()
	# Keep the actual bottle visible while blocking only the near carry volume.
	barrier = blocker(camera.to_global(Vector3(0, 0.16, -0.08)), Vector3(0.08, 0.04, 0.05))
	await ticks()
	check(targeting.query_soap() == bottle(), "The hand-clearance fixture must leave a real visible bottle hit.")
	tap(&"game_interact")
	check(carry.held_count() == 0 and not state().soap_bottle_is_held, "A blocked safe hand volume must reject pickup without changing ownership.")
	barrier.free()
	for context in [GameInput.HandMode.CLOSE_UP, GameInput.HandMode.TRANSITION]:
		router.set_context(context, GameInput.Target.SOAP_BOTTLE)
		router.command_requested.emit(&"pickup_soap", true)
		check(carry.held_count() == 0, "Immersive and transition contexts cannot pick up the bottle.")
	print("SOAP_PICKUP_REFUSAL_OK")

func verify_exclusive() -> void:
	for setup in ["plate", "mug", "two", "sponge", "sprayer", "pair"]:
		await load_game()
		if setup in ["plate", "mug", "two", "pair"]:
			await aim(game.get_node("PlayableDishes/TrayMug01" if setup == "mug" else "PlayableDishes/TrayPlate01"))
			click()
		if setup == "two":
			await aim(game.get_node("PlayableDishes/TrayMug01"))
			click()
		if setup in ["sponge", "sprayer", "pair"]:
			await aim(game.find_child("SprayerTool" if setup == "sprayer" else "SpongeTool", true, false))
			tap(&"game_interact")
		await ticks()
		var before: Array = carry.hands.duplicate()
		check(carry.held_count() > 0, "Exclusivity fixture must hold its original items: " + setup)
		await aim_bottle()
		router.command_requested.emit(&"pickup_soap", true)
		check(carry.held_soap() == null and carry.hands == before and not state().soap_bottle_is_held, "Bottle cannot coexist with or replace any held dish/tool combination: " + setup)
		if setup in ["sponge", "sprayer"]:
			tap(&"game_interact")
			await ticks()
			var label := game.get_node("GameHUD/Crosshair/TargetName") as Label
			check(carry.held_count() == 0 and label.text.contains("E 拿取"), "Returning a tool while aiming at the bottle must refresh the empty-hand pickup hint.")
			tap(&"game_interact")
			check(carry.held_soap() == bottle(), "A fresh second E can pick up the bottle after tool return, without auto-swapping.")
	await load_game()
	await aim_bottle()
	tap(&"game_interact")
	var original: SoapBottle = bottle()
	var unchanged: Array = snapshot()
	for node: Node3D in [game.get_node("PlayableDishes/TrayPlate01"), game.find_child("SpongeTool", true, false), game.find_child("SprayerTool", true, false)]:
		await aim(node)
		if not node is DishBody:
			click()
		for command: StringName in [&"pickup_dish", &"pickup_tool", &"pickup_soap", &"toggle_close", &"drop_dish", &"return_tool"]:
			router.command_requested.emit(command, true)
		for input: StringName in [&"game_toggle_close", &"game_tool_none", &"game_tool_sponge", &"game_tool_sprayer", &"game_drop", &"game_return"]:
			tap(input)
		check(carry.held_soap() == original and carry.held_count() == 1 and carry.hands[1] == null and router.hand_mode == GameInput.HandMode.SOAP_BOTTLE, "Held bottle must block other pickup, tools, F, G and ordinary Q.")
	check(snapshot() == unchanged, "Exclusive pickup/tool-selection checks must not change cleaning state; dish pumping is verified separately in step 29.")
	check(not (original.find_child("AnimationPlayer", true, false) as AnimationPlayer).is_playing(), "Non-dish clicks and tool-selection checks must leave the pump idle.")
	print("SOAP_EXCLUSIVE_OK")

func verify_return_guards() -> void:
	await load_game()
	await aim_bottle()
	tap(&"game_interact")
	var original: SoapBottle = bottle()
	var unchanged: Array = snapshot()
	await stand(Vector3(0.535, 0.03, 2.5))
	await aim_bottle()
	tap(&"game_interact")
	check(carry.held_soap() == original and state().soap_bottle_is_held, "Out-of-range return must retain the original held bottle.")
	await capture("out-of-range")
	await stand(Vector3(0, 0.03, 0.8))
	camera.look_at(camera.global_position + Vector3(0, 0, 1))
	await ticks()
	tap(&"game_interact")
	check(carry.held_soap() == original, "A home behind the camera cannot authorize bottle return.")
	await aim_bottle()
	var barrier: StaticBody3D = blocker(camera.global_position.lerp(original.home_point(), 0.5))
	await ticks()
	tap(&"game_interact")
	check(carry.held_soap() == original, "A foreground surface must block return to the bottle home.")
	barrier.free()
	# Obstruct only the lower bottle volume, below the line of sight to its centre.
	barrier = blocker(original.home_pose.origin + Vector3(0, 0.025, 0), Vector3(0.04, 0.04, 0.04))
	await ticks()
	check(original.can_return(camera, targeting.excluded_bodies), "Occupied-home fixture must leave the independent home sight line clear.")
	tap(&"game_interact")
	check(carry.held_soap() == original, "Visible but occupied bottle space must reject return.")
	barrier.free()
	var valve := (game.get_node("FaucetSwitch") as FaucetSwitch).handle.find_child("Handle_Valve_Body", true, false) as MeshInstance3D
	camera.look_at(valve.to_global(valve.get_aabb().get_center()))
	await ticks()
	check(targeting.current_faucet != null, "Bottle E priority fixture must aim at the actual faucet.")
	tap(&"game_interact")
	check(carry.held_soap() == null and not state().faucet_is_on, "Held-bottle E aimed at the faucet returns the bottle without toggling supply.")
	await aim_bottle()
	tap(&"game_interact")
	await aim_bottle()
	button(MOUSE_BUTTON_RIGHT, true)
	check(camera.fov < 40, "Held bottle permits ordinary right-button zoom.")
	tap(&"game_interact")
	check(camera.fov > 40 and carry.held_soap() == null and snapshot() == unchanged, "A successful fresh E return restores zoom, ownership and the unchanged dish/tool state.")
	button(MOUSE_BUTTON_RIGHT, false)
	print("SOAP_RETURN_GUARDS_OK")

func verify_movement_pause() -> void:
	var original_rate: int = Engine.physics_ticks_per_second
	for rate in [30, 120]:
		Engine.physics_ticks_per_second = rate
		await load_game()
		await aim_bottle()
		tap(&"game_interact")
		var original: SoapBottle = bottle()
		await pose_at(Vector3(0, 0.03, 1.2), 180, 0)
		var start: Vector3 = player.global_position
		action(&"game_move_forward", true)
		await ticks(rate / 5)
		action(&"game_move_forward", false)
		check(player.global_position.distance_to(start) > 0.2 and carry.held_soap() == original, "WASD must move with the original exclusive bottle at either physics rate.")
		var view: Transform3D = camera.global_transform
		motion(Vector2(50, 50), Vector2(2, 1))
		motion(Vector2(52, 51), Vector2(2, 1))
		check(not camera.global_transform.is_equal_approx(view), "Held-bottle ordinary mouse motion must still look around.")
		await ticks()
		check_bottle_view()
		button(MOUSE_BUTTON_RIGHT, true)
		open_pause(rate == 120)
		check(camera.fov > 40 and state().soap_bottle_is_held, "Esc/focus restores zoom while preserving shared bottle ownership.")
		await frozen_interval()
		await capture("paused-" + str(rate))
		resume(rate == 120)
		await ticks()
		check(carry.held_soap() == original and router.hand_mode == GameInput.HandMode.SOAP_BOTTLE and state().soap_bottle_is_held, "Explicit Esc/real continue button must preserve bottle mode without replaying old E.")
		check_idle()
		await stand(Vector3(0, 0.03, 0.8))
		await aim_bottle()
		tap(&"game_interact")
		check(carry.held_soap() == null, "Fresh E must still return the bottle after pause/focus.")
	Engine.physics_ticks_per_second = original_rate
	await aim_bottle()
	tap(&"game_interact")
	var old_state: ToolState = state()
	check(old_state.soap_bottle_is_held, "Reload fixture must still hold the original bottle.")
	await load_game()
	check(state() != old_state and not state().soap_bottle_is_held and bottle().global_transform.is_equal_approx(bottle().home_pose), "A new gameplay instance starts with an independent unheld bottle at home, even after held teardown.")
	var viewer := (load("res://Scenes/kitchen-demo.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(viewer)
	check(viewer.get_node("Models/SoapDispenser").get_parent().name == "Models" and viewer.find_child("SoapBottle", true, false) == null, "F6 keeps its original fixed display bottle without gameplay wrappers.")
	viewer.free()
	print("SOAP_MOVEMENT_PAUSE_OK")

func verify() -> void:
	await verify_pickup_return()
	await verify_refusal()
	await verify_exclusive()
	await verify_return_guards()
	await verify_movement_pause()
	game.free()
	if failures == 0:
		print("SOAP_BOTTLE_OK")
	quit(0 if failures == 0 else 1)
