extends "res://Tools/verify_faucet_water.gd"
## Step 22: godot --headless --path . --script Tools/verify_sponge_wetting.gd
## Graphics: godot --path . --script Tools/verify_sponge_wetting.gd -- --capture

func sponge() -> CleaningTool:
	return game.find_child("SpongeTool", true, false) as CleaningTool

func aim_water(fraction: float = 0.35) -> void:
	await ticks()
	camera.look_at(water().stream_start.lerp(water().stream_end, fraction))
	await ticks()
	check(targeting.current_water == water() and router.target == GameInput.Target.WATER_STREAM, "The actual visible water volume must be a first-hit WATER_STREAM target.")

func prepare_sponge(right_hand: bool = false) -> void:
	await load_game()
	await aim_switch()
	tap(&"game_interact")
	await ticks()
	if right_hand:
		await aim(game.get_node("PlayableDishes/TrayPlate01") as Node3D)
		tap(&"game_interact")
		await ticks()
	await aim(sponge())
	tap(&"game_interact")
	await ticks()
	check(carry.held_tool() == sponge() and not faucet().state.sponge_is_wet, "The original physical sponge must start dry in its stable hand.")

func capture_wetting(name: String) -> void:
	if DisplayServer.get_name() == "headless" or not OS.get_cmdline_user_args().has("--capture"):
		return
	await ticks()
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png("res://Temp/step22-" + name + ".png") == OK, "The wetting preview must save.")

func verify_real_wetting() -> void:
	var rate: int = Engine.physics_ticks_per_second
	for side in [0, 1]:
		Engine.physics_ticks_per_second = 30 if side == 0 else 120
		await prepare_sponge(side == 1)
		await aim_water()
		var tool: CleaningTool = sponge()
		var rid: RID = tool.get_rid()
		var item: HandItem = carry.hands[side]
		var source: Transform3D = item.origin_pose
		var player_pose: Transform3D = player.global_transform
		var view: Transform3D = camera.global_transform
		var count: int = carry.held_count()
		await ticks(8)
		check(not faucet().state.sponge_is_wet and not carry.wetting_contact_active, "Aiming and waiting without explicit wetting must leave the sponge dry.")
		check((game.get_node("GameHUD/HandStatus") as Label).text.contains("海绵（干燥）"), "A new held sponge must visibly report dry state.")
		await capture_wetting("dry-left" if side == 0 else "dry-right")
		button(MOUSE_BUTTON_LEFT, true)
		await ticks(10)
		check(faucet().state.sponge_is_wet and carry.wetting_contact_active and not carry.contact_active, "Held left use must produce real water contact, wet state and no dish-cleaning contact.")
		var query := PhysicsRayQueryParameters3D.create(water().stream_start, water().stream_end + Vector3.DOWN * 0.002, MeshSurfaceCollision.QUERY_MASK)
		query.exclude = [water().sprayer.get_rid()]
		check(camera.get_world_3d().direct_space_state.intersect_ray(query).get("collider") == tool, "An independent first-surface ray must certify that the drawn water actually lands on the original sponge.")
		check(carry.hands[side] == item and tool.get_rid() == rid and item.origin_pose == source and carry.held_count() == count, "Wetting must retain original tool identity, hand, source and every other held item.")
		check(player.global_transform.is_equal_approx(player_pose) and camera.global_transform.is_equal_approx(view), "Wetting must move the sponge without moving the player or camera.")
		check((game.get_node("GameHUD/HandStatus") as Label).text.contains("海绵（湿润）"), "Genuine contact must visibly update persistent wet state.")
		check_near(tool)
		await capture_wetting("wet-left" if side == 0 else "wet-right")
		button(MOUSE_BUTTON_LEFT, false)
		await ticks()
		check(not carry.wetting_contact_active and faucet().state.sponge_is_wet and tool.global_transform.is_equal_approx(item.safe_pose), "Release must restore safe hand pose and retain wetness.")
	Engine.physics_ticks_per_second = rate

func verify_dry_boundaries() -> void:
	await prepare_sponge()
	var tool: CleaningTool = sponge()
	# Physical contact without the wetting intention must not grant wetness.
	var body: AABB = carry.hands[0].bounds
	carry.set_physics_process(false)
	tool.global_transform = Transform3D(Basis.IDENTITY, water().stream_start.lerp(water().stream_end, 0.35) - body.get_center())
	await ticks()
	check(water().touches_tool(tool) and not faucet().state.sponge_is_wet, "Even actual incidental contact without active wetting must remain dry.")
	carry.set_physics_process(true)
	await ticks()
	await aim_water()
	var stale_point: Vector3 = water().stream_start.lerp(water().stream_end, 0.35)
	await aim_switch()
	tap(&"game_interact")
	await ticks()
	camera.look_at(stale_point)
	router.set_context(GameInput.HandMode.CARRYING, GameInput.Target.WATER_STREAM, ToolState.Tool.SPONGE)
	button(MOUSE_BUTTON_LEFT, true)
	await ticks(8)
	check(not faucet().state.sponge_is_wet and not carry.wetting_contact_active and targeting.current_water == null, "Closed water and a stale WATER_STREAM intention must not wet the sponge.")
	button(MOUSE_BUTTON_LEFT, false)
	await aim_switch()
	tap(&"game_interact")
	await aim_water()
	var dish := game.get_node("PlayableDishes/TrayPlate01") as DishBody
	camera.look_at(dish.global_position)
	button(MOUSE_BUTTON_LEFT, true)
	await ticks(5)
	check(not faucet().state.sponge_is_wet, "The wetting consumer must requery aim rather than trust a cached water target.")
	check(carry.held_count() == 1 and registry.find_occupied_slot(dish.instance_id) != null, "A stale wetting action must never fall through into picking up the dish now under the crosshair.")
	button(MOUSE_BUTTON_LEFT, false)
	await aim_water()
	# Cover the camera-to-water path while leaving the actual nozzle stream on.
	var barrier := StaticBody3D.new()
	barrier.collision_layer = MeshSurfaceCollision.ENVIRONMENT_LAYER
	barrier.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.2, 0.2, 0.025)
	shape.shape = box
	barrier.add_child(shape)
	game.add_child(barrier)
	barrier.global_transform = Transform3D(camera.global_basis, camera.global_position - camera.global_basis.z * 0.5)
	await ticks()
	button(MOUSE_BUTTON_LEFT, true)
	await ticks(5)
	check(targeting.current_water == null and not faucet().state.sponge_is_wet and water().flowing, "A foreground object must occlude wetting even while the docked stream keeps flowing.")
	button(MOUSE_BUTTON_LEFT, false)
	barrier.free()
	await stand(Vector3(0, 0.03, 2.2))
	camera.look_at(stale_point)
	await ticks()
	button(MOUSE_BUTTON_LEFT, true)
	await ticks(4)
	check(targeting.current_water == null and not faucet().state.sponge_is_wet, "Water beyond the normal interaction range must not authorize wetting.")
	button(MOUSE_BUTTON_LEFT, false)
	await stand(Vector3(0, 0.03, 0.8))
	# The base of the stream has insufficient room for the sponge volume.
	await aim_water(0.99)
	button(MOUSE_BUTTON_LEFT, true)
	await ticks(5)
	check(not faucet().state.sponge_is_wet and not carry.wetting_contact_active, "An aimed stream must not grant wetness when the actual sponge cannot fit above the basin floor.")
	button(MOUSE_BUTTON_LEFT, false)
	for state: DishState in carry.dish_states.values():
		check(state.get_cleanliness() == 0.0 and not state.detergent_applied, "Wetting must not clean dishes or grant detergent.")

func verify_wet_persistence() -> void:
	await prepare_sponge()
	await aim_water()
	button(MOUSE_BUTTON_LEFT, true)
	await ticks(8)
	button(MOUSE_BUTTON_LEFT, false)
	check(faucet().state.sponge_is_wet, "Persistence coverage must first wet through actual input and contact.")
	await pose_at(Vector3(0, 0.03, 0.8), 0, -15)
	tap(&"game_interact")
	await ticks()
	check(carry.held_tool() == null and faucet().state.sponge_is_wet, "Returning the sponge must preserve this session's wetness.")
	await aim(water().sprayer)
	tap(&"game_interact")
	await ticks()
	check(carry.held_tool() == water().sprayer and faucet().state.sponge_is_wet, "Changing physical tools must not reset the sponge.")
	await pose_at(Vector3(0, 0.03, 0.8), 0, -15)
	tap(&"game_interact")
	await ticks()
	await aim(sponge())
	tap(&"game_interact")
	await ticks()
	await aim(game.get_node("PlayableDishes/TrayMug01") as Node3D)
	tap(&"game_interact")
	await ticks()
	check(carry.held_tool() == sponge() and carry.held_dish != null and faucet().state.sponge_is_wet, "Regrabbing the sponge and picking up a dish must preserve wetness and normal E priority.")
	await pose_at(Vector3(0, 0.03, 0.9), 0, -15)
	tap(&"game_toggle_close")
	await wait_transition()
	check(router.hand_mode == GameInput.HandMode.CLOSE_UP and faucet().state.sponge_is_wet, "Immersion must preserve wetness without executing world wetting.")
	var pose: Transform3D = sponge().global_transform
	router.command_requested.emit(&"wet_sponge", true)
	check(not carry.get("_wetting") and sponge().global_transform.is_equal_approx(pose), "A wetting command in immersion must not move a world sponge.")
	tap(&"game_toggle_close")
	await wait_transition()
	for focus_loss in [false, true]:
		await open_pause(focus_loss)
		await ticks(8)
		check(faucet().state.sponge_is_wet, "Esc/focus pause must retain wetness.")
		await resume(true)
		await ticks()
		check(faucet().state.sponge_is_wet and not carry.wetting_contact_active, "Resume must retain wetness and require a fresh wetting intention.")
	await capture_wetting("retained")

func verify_wetting_interruptions() -> void:
	for focus_loss in [false, true]:
		await prepare_sponge()
		await aim_water()
		button(MOUSE_BUTTON_LEFT, true)
		# Interrupt before any physics update can put the sponge in water.
		await open_pause(focus_loss)
		await ticks(8)
		check(not faucet().state.sponge_is_wet and not carry.get("_wetting"), "Pause before contact must leave the sponge dry and clear old wetting input.")
		await resume(true)
		await ticks(5)
		check(not faucet().state.sponge_is_wet, "Resume must not replay the old left hold into wetness.")
		button(MOUSE_BUTTON_LEFT, false)
		await aim_water()
		button(MOUSE_BUTTON_LEFT, true)
		await ticks(8)
		check(faucet().state.sponge_is_wet, "A fresh left press after explicit resume must allow real wetting.")
		var pose: Transform3D = sponge().global_transform
		await open_pause(focus_loss)
		await ticks(8)
		check(sponge().global_transform.is_equal_approx(pose) and faucet().state.sponge_is_wet, "Pausing actual contact must freeze the original wet sponge at its current pose.")
		await capture_wetting("paused" if not focus_loss else "focus-paused")
		await resume(true)
		button(MOUSE_BUTTON_LEFT, false)

func verify() -> void:
	await verify_real_wetting()
	await verify_dry_boundaries()
	await verify_wet_persistence()
	await verify_wetting_interruptions()
	var previous: ToolState = faucet().state
	await load_game()
	check(not faucet().state.sponge_is_wet and faucet().state != previous, "A fresh gameplay session must own a new dry sponge state.")
	game.free()
	game = null
	var viewer := (load("res://Scenes/kitchen-demo.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(viewer)
	await ticks()
	check(viewer.find_child("FaucetWater", true, false) == null, "The independent F6 asset viewer must not acquire water/wetting gameplay.")
	viewer.free()
	if failures == 0:
		print("SPONGE_WETTING_OK")
	quit(0 if failures == 0 else 1)
