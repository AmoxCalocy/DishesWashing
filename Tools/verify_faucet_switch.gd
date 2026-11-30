extends "res://Tools/verify_game_pause.gd"
## Step 20: godot --headless --path . --script Tools/verify_faucet_switch.gd
## Graphics: godot --path . --script Tools/verify_faucet_switch.gd -- --capture

func faucet() -> FaucetSwitch:
	return game.get_node("FaucetSwitch") as FaucetSwitch

func key_e(pressed: bool, echo: bool = false) -> void:
	var event := InputEventKey.new()
	event.physical_keycode = KEY_E
	event.pressed = pressed
	event.echo = echo
	root.push_input(event, true)

func aim_switch() -> void:
	var valve := faucet().handle.find_child("Handle_Valve_Body", true, false) as MeshInstance3D
	camera.look_at(valve.to_global(valve.get_aabb().get_center()))
	await ticks()
	check(targeting.current_faucet == faucet() and router.target == GameInput.Target.FAUCET, "The first real handle surface must route to the faucet.")

func check_hint(on: bool) -> void:
	var label := game.get_node("GameHUD/Crosshair/TargetName") as Label
	check(label.is_visible_in_tree() and label.text == ("水龙头 · E 关闭" if on else "水龙头 · E 开启"), "The visible E hint must describe the next action for the actual switch state.")

func capture_switch(name: String) -> void:
	if DisplayServer.get_name() == "headless" or not OS.get_cmdline_user_args().has("--capture"):
		return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png("res://Temp/step20-" + name + ".png") == OK, "The faucet preview must save.")

func check_moving_surfaces() -> void:
	# Probe actual mesh triangles, independently of the production shape transforms.
	for name in ["Handle_Lever", "Handle_Grip"]:
		var mesh := faucet().handle.find_child(name, true, false) as MeshInstance3D
		var faces: PackedVector3Array = mesh.mesh.get_faces()
		for index in range(0, faces.size(), 63):
			var a: Vector3 = mesh.to_global(faces[index])
			var b: Vector3 = mesh.to_global(faces[index + 1])
			var c: Vector3 = mesh.to_global(faces[index + 2])
			var normal: Vector3 = (b - a).cross(c - a).normalized()
			if normal.is_zero_approx():
				continue
			var center: Vector3 = (a + b + c) / 3.0
			var query := PhysicsRayQueryParameters3D.create(center + normal * 0.03, center - normal * 0.03, MeshSurfaceCollision.ENVIRONMENT_LAYER)
			query.hit_back_faces = true
			check(camera.get_world_3d().direct_space_state.intersect_ray(query).get("collider") == faucet(), "Animated lever/grip queries must follow the original visible triangles.")

func verify_switch() -> void:
	await load_game()
	var valve: FaucetSwitch = faucet()
	check(not valve.state.faucet_is_on and is_equal_approx(valve.pivot.rotation_degrees.x, 10.0), "Every gameplay scene must start with its original handle closed at 10 degrees.")
	var independent := ToolState.new()
	var old_body := game.get_node("Models/Faucet/SurfaceCollision") as StaticBody3D
	for mesh: MeshInstance3D in valve.handle.find_children("*", "MeshInstance3D", true, false):
		check(old_body.get_node_or_null(str(mesh.name) + "Surface") == null, "The old environment body must retain no phantom handle shapes.")
	await aim_switch()
	check_hint(false)
	check_moving_surfaces()
	camera.fov = 45
	await ticks()
	await capture_switch("closed")
	var grip := valve.handle.find_child("Handle_Grip", true, false) as Node3D
	var closed: Transform3D = grip.global_transform
	var fixed := valve.handle.find_child("Handle_Base", true, false) as Node3D
	var base_pose: Transform3D = fixed.global_transform
	click()
	check(not valve.state.faucet_is_on and carry.held_count() == 0, "Left click on the handle must neither toggle it nor pick up a dish.")
	key_e(true)
	check(valve.state.faucet_is_on, "One E press must switch on immediately.")
	check_hint(true)
	key_e(true)
	key_e(true, true)
	await ticks(3)
	check_moving_surfaces()
	await ticks(15)
	check(valve.state.faucet_is_on and not independent.faucet_is_on, "Held/echo E must not repeat, and unrelated runtime state must stay fresh.")
	check(is_equal_approx(valve.pivot.rotation_degrees.x, 45.0) and not grip.global_transform.is_equal_approx(closed), "Switching on must animate the same original grip to the documented 45 degree pose.")
	check(fixed.global_transform.is_equal_approx(base_pose), "The fixed valve base must not rotate with the lever.")
	check_moving_surfaces()
	await aim_switch()
	check_hint(true)
	await capture_switch("open")
	key_e(false)
	key_e(true)
	key_e(false)
	await ticks(18)
	check(not valve.state.faucet_is_on and grip.global_transform.is_equal_approx(closed), "A fresh E press must close the original handle at its exact starting pose.")
	await aim_switch()
	check_hint(false)
	# Reverse an unfinished animation with two distinct fresh presses.
	tap(&"game_interact")
	await ticks(2)
	await aim_switch()
	tap(&"game_interact")
	await ticks(18)
	check(not valve.state.faucet_is_on and is_equal_approx(valve.pivot.rotation_degrees.x, 10.0), "Rapid fresh presses must reverse the in-flight handle animation without stale completion.")

func verify_authorization() -> void:
	await load_game()
	await aim_switch()
	# Deliberately keep cached FAUCET while aiming elsewhere before the next tick.
	camera.look_at(Vector3(0, 2, -2))
	tap(&"game_interact")
	check(not faucet().state.faucet_is_on, "A stale faucet intention must be rejected by the fresh surface query.")
	await ticks()
	tap(&"game_interact")
	check(targeting.current_faucet == null and not faucet().state.faucet_is_on, "Looking away must clear the hint and prevent switching.")
	var label := game.get_node("GameHUD/Crosshair/TargetName") as Label
	check(not label.visible, "Looking away must remove the faucet label.")
	await stand(Vector3(0, 0.03, 2.2))
	await aim(faucet().handle.find_child("Handle_Interaction", true, false) as Node3D)
	tap(&"game_interact")
	check(targeting.current_faucet == null and not faucet().state.faucet_is_on, "The normal 2 m interaction range must also apply to the switch.")
	await stand(Vector3(0, 0.03, 0.8))
	await aim_switch()
	var barrier := StaticBody3D.new()
	barrier.collision_layer = MeshSurfaceCollision.ENVIRONMENT_LAYER
	barrier.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.2, 0.2, 0.02)
	shape.shape = box
	barrier.add_child(shape)
	game.add_child(barrier)
	barrier.global_transform = Transform3D(camera.global_basis, camera.global_position - camera.global_basis.z * 0.5)
	await ticks()
	tap(&"game_interact")
	check(targeting.current_faucet == null and not faucet().state.faucet_is_on, "The first foreground surface must block switch routing and operation.")
	barrier.free()
	await aim_switch()
	var dish := game.get_node("PlayableDishes/TrayPlate01") as DishBody
	camera.look_at(dish.global_position)
	tap(&"game_interact")
	check(not faucet().state.faucet_is_on and carry.held_count() == 0 and registry.find_occupied_slot(dish.instance_id) != null, "A cached switch action must not fall through into accidental dish pickup.")
	await ticks()
	check(targeting.current_dish == dish and label.text == dish.display_name, "Changing from the switch to a dish must restore normal target feedback.")

func verify_carrying() -> void:
	# Dish-only, full hands, tool-only and every dish/tool/hand combination.
	for count in [1, 2]:
		await load_game()
		for name in (["TrayPlate01"] if count == 1 else ["TrayPlate01", "TrayMug01"]):
			await aim(game.get_node("PlayableDishes/" + name) as Node3D)
			tap(&"game_interact")
			await ticks()
		await aim_switch()
		tap(&"game_interact")
		check(faucet().state.faucet_is_on and carry.held_count() == count, "E must operate the aimed switch with one or two dishes without altering inventory.")
	for kind in [ToolState.Tool.SPONGE, ToolState.Tool.SPRAYER]:
		await load_game()
		var tool := game.find_child("SpongeTool" if kind == ToolState.Tool.SPONGE else "SprayerTool", true, false) as CleaningTool
		await aim(tool)
		tap(&"game_interact")
		await ticks()
		await aim_switch()
		button(MOUSE_BUTTON_LEFT, true)
		tap(&"game_interact")
		check(faucet().state.faucet_is_on and carry.held_tool() == tool and not carry.get("_using"), "The aimed switch must take E priority over tool return and end old left use.")
		button(MOUSE_BUTTON_LEFT, false)
		for name in ["TrayPlate01", "TrayMug01"]:
			for first in [false, true]:
				if not await pair(name, kind, first):
					return
				var hands: Array = carry.hands.duplicate()
				await aim_switch()
				tap(&"game_interact")
				check(faucet().state.faucet_is_on and carry.hands == hands and carry.held_count() == 2, "Every plate/mug, tool and hand order must keep both original hand items when toggling.")
				check(registry.find_occupied_slot(carry.held_dish.instance_id) == null, "Switching must not restore a held dish's source occupancy.")
				await pose_at(Vector3(0, 0.03, 0.9), 0, -15)
				tap(&"game_toggle_close")
				check(router.hand_mode == GameInput.HandMode.TRANSITION, "A switch operation must preserve normal F entry.")
				tap(&"game_interact")
				router.command_requested.emit(&"toggle_faucet", true)
				await wait_transition()
				check(router.hand_mode == GameInput.HandMode.CLOSE_UP and faucet().state.faucet_is_on and targeting.current_faucet == null, "Transition and immersive mode must never operate the world switch.")
				var before: Basis = carry.held_dish.basis
				action(&"game_interact", true)
				await ticks(4)
				action(&"game_interact", false)
				check(not carry.held_dish.basis.is_equal_approx(before) and faucet().state.faucet_is_on, "Immersive E must remain dish rotation and preserve the world switch state.")
				tap(&"game_toggle_close")
				await wait_transition()
				check(router.hand_mode == GameInput.HandMode.CARRYING and faucet().state.faucet_is_on and carry.hands == hands, "F round trips must retain switch state and the original hand assignments.")

func verify_pause_switch() -> void:
	for focus_loss in [false, true]:
		await load_game()
		await aim_switch()
		key_e(true)
		await ticks(2)
		var angle: float = faucet().pivot.rotation_degrees.x
		check(angle > 10.0 and angle < 45.0, "Pause coverage must interrupt an actual unfinished handle animation.")
		await open_pause(focus_loss)
		key_e(true, true)
		await ticks(15)
		check(faucet().state.faucet_is_on and is_equal_approx(faucet().pivot.rotation_degrees.x, angle), "Esc/focus must freeze the lever tween without changing the switch state.")
		router.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
		await ticks()
		check(paused, "Focus return must require explicit resume.")
		await capture_switch("paused" if not focus_loss else "focus-paused")
		await resume(true)
		key_e(true, true)
		await ticks(18)
		check(faucet().state.faucet_is_on and is_equal_approx(faucet().pivot.rotation_degrees.x, 45.0), "Resume must finish the same handle motion without replaying the old E hold.")
		key_e(false)
		await aim_switch()
		key_e(true)
		key_e(false)
		await ticks(18)
		check(not faucet().state.faucet_is_on, "A fresh E press after resume must operate normally.")

func verify() -> void:
	await verify_switch()
	await verify_authorization()
	await verify_carrying()
	await verify_pause_switch()
	var previous: ToolState = faucet().state
	previous.faucet_is_on = true
	await load_game()
	check(faucet().state != previous and not faucet().state.faucet_is_on, "Reloading gameplay must create an independent initially closed switch.")
	game.free()
	game = null
	var viewer := (load("res://Scenes/kitchen-demo.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(viewer)
	await ticks()
	check(viewer.find_child("FaucetSwitch", true, false) == null and is_equal_approx((viewer.find_child("Handle_Pivot", true, false) as Node3D).rotation_degrees.x, 10.0), "The separate viewer must retain its original closed asset without gameplay switch nodes.")
	viewer.free()
	if failures == 0:
		print("FAUCET_SWITCH_OK")
	quit(0 if failures == 0 else 1)
