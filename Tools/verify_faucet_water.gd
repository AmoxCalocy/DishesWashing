extends "res://Tools/verify_faucet_switch.gd"
## Step 21: godot --headless --path . --script Tools/verify_faucet_water.gd
## Graphics: godot --path . --script Tools/verify_faucet_water.gd -- --capture

func water() -> FaucetWater:
	return game.get_node("FaucetWater") as FaucetWater

func capture_water(name: String) -> void:
	if DisplayServer.get_name() == "headless" or not OS.get_cmdline_user_args().has("--capture"):
		return
	await ticks()
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png("res://Temp/step21-" + name + ".png") == OK, "The rendered water preview must save.")

func check_stream() -> void:
	var source: FaucetWater = water()
	check(source.flowing and source.stream.is_visible_in_tree() and source.is_docked(), "Only an on switch and actually docked sprayer may supply the fixed stream.")
	check(source.stream_start.distance_to(source.nozzle.global_position) < 0.00001, "Water must start at the original actual nozzle marker.")
	var direction: Vector3 = source.nozzle.global_basis.y.normalized()
	check(direction.dot((source.stream_end - source.stream_start).normalized()) > 0.99999, "Docked water must leave along the actual nozzle's +Y, never a world-axis placeholder.")
	var lower: Vector3 = source.stream.global_position - source.stream.global_basis.y * 0.5
	var upper: Vector3 = source.stream.global_position + source.stream.global_basis.y * 0.5
	check(lower.distance_to(source.stream_start) < 0.00001 and upper.distance_to(source.stream_end) < 0.00001, "The single original water mesh must join the actual nozzle and first hit without gaps.")
	check(is_equal_approx(source.stream.global_basis.x.length(), 1.0) and is_equal_approx(source.stream.global_basis.z.length(), 1.0), "Stream length must scale local Y while retaining its round cross section.")
	var query := PhysicsRayQueryParameters3D.create(source.stream_start, source.stream_end + direction * 0.05, MeshSurfaceCollision.QUERY_MASK)
	query.exclude = [source.sprayer.get_rid()]
	var hit: Dictionary = camera.get_world_3d().direct_space_state.intersect_ray(query)
	check(not hit.is_empty() and (hit.position as Vector3).distance_to(source.stream_end) < 0.0001 and source.impact.visible, "Water and its impact must stop at the first real surface.")
	check(source.stream.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "Transparent water must not cast an opaque tube shadow.")

func check_stopped() -> void:
	check(not water().flowing and not water().stream.visible and not water().impact.visible, "Stopped fixed water must leave neither a column nor a splash behind.")

func verify_docked_water() -> void:
	await load_game()
	var source: FaucetWater = water()
	var tool: CleaningTool = source.sprayer
	var rid: RID = tool.get_rid()
	var identity: int = tool.get_instance_id()
	check_stopped()
	await aim_switch()
	camera.fov = 45
	await capture_water("off")
	tap(&"game_interact")
	check_stream()
	await ticks(18)
	check(is_equal_approx(faucet().pivot.rotation_degrees.x, 45.0), "An active docked stream must agree with the actual open handle.")
	check(source.stream_end.y > 0.5 and source.stream_end.y < 0.9 and absf(source.stream_end.x) < 0.6 and absf(source.stream_end.z) < 0.4, "The default nozzle must land inside the actual sink basin above its floor, never through it.")
	var phase: float = source.flow_time
	await ticks(4)
	check(source.flow_time > phase, "An active stream and impact must visibly animate with physics time.")
	await capture_water("on")
	var first_stream: int = source.stream.get_instance_id()
	var first_impact: int = source.impact.get_instance_id()
	for count in 3:
		await aim_switch()
		tap(&"game_interact")
		check_stopped()
		phase = source.flow_time
		await ticks(3)
		check(source.flow_time == phase, "Closing the faucet must stop the animation clock as well as the visuals.")
		tap(&"game_interact")
		check_stream()
	check(source.stream.get_instance_id() == first_stream and source.impact.get_instance_id() == first_impact and source.find_children("*", "MeshInstance3D", false, false).size() == 2, "Repeated switching must reuse one stream and one impact, without accumulating nodes.")
	check(tool.get_instance_id() == identity and tool.get_rid() == rid and game.find_children("SprayerTool", "", true, false).size() == 1, "Water must reuse the one original sprayer and query identity.")
	# Geometry may change beneath water; never draw through a foreground surface.
	var barrier := StaticBody3D.new()
	barrier.collision_layer = MeshSurfaceCollision.ENVIRONMENT_LAYER
	barrier.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.08, 0.02, 0.08)
	shape.shape = box
	barrier.add_child(shape)
	game.add_child(barrier)
	var old_end: Vector3 = source.stream_end
	barrier.global_position = source.stream_start.lerp(old_end, 0.5)
	await ticks()
	check_stream()
	check(source.stream_end.y > old_end.y + 0.1, "A new first surface must shorten the stream instead of retaining a stale sink endpoint.")
	barrier.free()
	await ticks()
	check(source.stream_end.distance_to(old_end) < 0.0001, "Removing the foreground surface must restore the real basin endpoint.")
	# Parent alone cannot authorize water from an offset or rotated head.
	tool.position.x += 0.05
	await ticks()
	check_stopped()
	check(faucet().state.faucet_is_on, "An undocked sprayer must not change the independent faucet switch.")
	tool.global_transform = tool.home_pose
	await ticks()
	check_stream()

func verify_pickup_and_return() -> void:
	for first in [false, true]:
		for on in [false, true]:
			await load_game()
			if on:
				await aim_switch()
				tap(&"game_interact")
			var tool: CleaningTool = water().sprayer
			var dish := game.get_node("PlayableDishes/TrayMug01") as DishBody
			for item: Node3D in ([tool, dish] if first else [dish, tool]):
				await aim(item)
				tap(&"game_interact")
				await ticks()
			check(carry.held_tool() == tool and carry.held_dish == dish, "Actual E pickup must provide both original hand items for water checks.")
			check_stopped()
			check(faucet().state.faucet_is_on == on, "Picking up the sprayer must stop fixed water without changing its supply switch.")
			button(MOUSE_BUTTON_LEFT, true)
			await ticks(3)
			check_stopped()
			button(MOUSE_BUTTON_LEFT, false)
			var dish_hand: int = 1 if first else 0
			# Aim away from the faucet so ordinary E keeps its tool-return action.
			await pose_at(Vector3(0, 0.03, 0.8), 0, -15)
			tap(&"game_interact")
			check(carry.held_tool() == null and tool.get_parent() == tool.home_parent and carry.hands[dish_hand].node == dish, "A valid E return must restore the original head and retain the other hand.")
			if on:
				check_stream()
			else:
				check_stopped()
			await capture_water("returned-on" if on else "returned-off")
	# Opening while the head is held is a supply change, not fixed or held water.
	await load_game()
	await aim(water().sprayer)
	tap(&"game_interact")
	await ticks()
	await aim_switch()
	tap(&"game_interact")
	check(faucet().state.faucet_is_on and carry.held_tool() == water().sprayer, "A held sprayer must preserve the aimed switch's E priority.")
	check_stopped()
	await stand(Vector3(0, 0.03, 2.1))
	tap(&"game_interact")
	check(carry.held_tool() == water().sprayer and faucet().state.faucet_is_on, "A rejected out-of-range return must not restore fixed water or change supply.")
	check_stopped()

func verify_water_pause() -> void:
	for focus_loss in [false, true]:
		await load_game()
		await aim_switch()
		tap(&"game_interact")
		await ticks(3)
		var phase: float = water().flow_time
		var pose: Transform3D = water().stream.global_transform
		var impact_pose: Transform3D = water().impact.global_transform
		await open_pause(focus_loss)
		await ticks(15)
		router.notification(Node.NOTIFICATION_APPLICATION_FOCUS_IN)
		await ticks()
		check(paused and water().flow_time == phase and faucet().state.faucet_is_on, "Pause/focus return must freeze water time and preserve its switch until explicit resume.")
		check(water().stream.global_transform.is_equal_approx(pose) and water().impact.global_transform.is_equal_approx(impact_pose), "The frozen stream and splash must retain their exact surface poses.")
		for visual in [water().stream, water().impact]:
			check(is_equal_approx((visual.material_override as ShaderMaterial).get_shader_parameter("flow_time"), phase), "Every water shader must use the same pausable animation clock.")
		await capture_water("focus-paused" if focus_loss else "paused")
		await resume(true)
		await ticks(4)
		check(water().flow_time > phase and faucet().state.faucet_is_on, "Explicit resume must continue water animation without resetting supply.")
		check_stream()
	# Pickup immediately before Esc must not freeze an obsolete docked column.
	await load_game()
	await aim_switch()
	tap(&"game_interact")
	await aim(water().sprayer)
	tap(&"game_interact")
	esc()
	check_stopped()
	await ticks()
	check_stopped()
	await resume(false)

func verify_water_immersion() -> void:
	for kind in [ToolState.Tool.SPONGE, ToolState.Tool.SPRAYER]:
		if not await pair("TrayPlate01", kind, false):
			return
		await aim_switch()
		tap(&"game_interact")
		await pose_at(Vector3(0, 0.03, 0.9), 0, -15)
		tap(&"game_toggle_close")
		await wait_transition()
		check(router.hand_mode == GameInput.HandMode.CLOSE_UP and faucet().state.faucet_is_on, "Water must coexist with the unchanged F transition and supply state.")
		if kind == ToolState.Tool.SPONGE:
			check_stream()
			check(water().stream.layers == 1, "Docked water must remain in the blurred world, outside held foreground layer 20.")
		else:
			check_stopped()
		await capture_water("close-sponge" if kind == ToolState.Tool.SPONGE else "close-sprayer")
		tap(&"game_toggle_close")
		await wait_transition()
		check(router.hand_mode == GameInput.HandMode.CARRYING and faucet().state.faucet_is_on, "Exiting immersion must not reset supply or duplicate water.")

func water_pixels(picture: Image) -> PackedColorArray:
	var colors := PackedColorArray()
	for index in range(2, 19):
		var point: Vector2 = camera.unproject_position(water().stream_start.lerp(water().stream_end, index / 20.0))
		point *= Vector2(picture.get_size()) / camera.get_viewport().get_visible_rect().size
		for offset in range(-2, 3):
			colors.append(picture.get_pixel(clampi(roundi(point.x) + offset, 0, picture.get_width() - 1), clampi(roundi(point.y), 0, picture.get_height() - 1)))
	return colors

func pixel_difference(first: PackedColorArray, second: PackedColorArray) -> float:
	var total: float = 0.0
	for index in first.size():
		total += absf(first[index].r - second[index].r) + absf(first[index].g - second[index].g) + absf(first[index].b - second[index].b)
	return total / first.size()

func verify_water_pixels() -> void:
	if DisplayServer.get_name() == "headless":
		return
	await load_game()
	await aim_switch()
	camera.fov = 45
	tap(&"game_interact")
	await ticks(18)
	await RenderingServer.frame_post_draw
	var active: PackedColorArray = water_pixels(root.get_texture().get_image())
	water().visible = false
	await RenderingServer.frame_post_draw
	var hidden: PackedColorArray = water_pixels(root.get_texture().get_image())
	var visible_difference: float = pixel_difference(active, hidden)
	check(visible_difference > 0.01, "Native rendered pixels must visibly contain water, not only an active node or shader uniform.")
	water().visible = true
	await ticks(3)
	await RenderingServer.frame_post_draw
	active = water_pixels(root.get_texture().get_image())
	await ticks(8)
	await RenderingServer.frame_post_draw
	var moving: PackedColorArray = water_pixels(root.get_texture().get_image())
	var motion_difference: float = pixel_difference(active, moving)
	check(motion_difference > 0.001, "Real rendered stream pixels must change over time while flowing.")
	esc()
	await ticks(3)
	await RenderingServer.frame_post_draw
	var frozen: PackedColorArray = water_pixels(root.get_texture().get_image())
	await ticks(10)
	await RenderingServer.frame_post_draw
	var pause_difference: float = pixel_difference(frozen, water_pixels(root.get_texture().get_image()))
	check(pause_difference < 0.0001, "Rendered water must stay frozen through pause, including shader animation.")
	print("WATER_PIXELS: visible=", visible_difference, " moving=", motion_difference, " paused=", pause_difference)
	await resume(true)

func verify() -> void:
	await verify_docked_water()
	await verify_pickup_and_return()
	await verify_water_pause()
	await verify_water_immersion()
	await verify_water_pixels()
	await load_game()
	check_stopped()
	check(not faucet().state.faucet_is_on and water().flow_time == 0.0, "Fresh gameplay must reset water and its independent switch, not inherit the last scene.")
	game.free()
	game = null
	var viewer := (load("res://Scenes/kitchen-demo.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(viewer)
	await ticks()
	check(viewer.find_child("FaucetWater", true, false) == null, "The separate F6 asset viewer must never create gameplay water.")
	viewer.free()
	if failures == 0:
		print("FAUCET_WATER_OK")
	quit(0 if failures == 0 else 1)
