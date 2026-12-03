extends "res://Tools/verify_oil_cleaning.gd"
## Immersive sponge aim assistance, visible hit point and low-packet-rate motion.
## godot --headless --path . --script Tools/verify_sponge_aim.gd
## godot --path . --script Tools/verify_sponge_aim.gd -- --capture

class SlowDriver extends StrokeDriver:
	func _physics_process(delta: float) -> void:
		if not enabled:
			return
		interval += delta
		while interval + 1e-9 >= 0.1:
			interval -= 0.1
			packets += 1
			var event := InputEventMouseMotion.new()
			event.position = center + Vector2(0.8 if packets % 2 == 0 else -0.8, 0)
			event.relative = Vector2(1.6 if packets % 2 == 0 else -1.6, 0)
			viewport.push_input(event, true)

func surface_at(cursor: Vector2) -> Dictionary:
	var excludes: Array[RID] = targeting.excluded_bodies.duplicate()
	excludes.erase(carry.held_dish.get_rid())
	var origin: Vector3 = camera.project_ray_origin(cursor)
	var query := PhysicsRayQueryParameters3D.create(origin, origin + camera.project_ray_normal(cursor) * 1.5, MeshSurfaceCollision.QUERY_MASK, excludes)
	query.hit_back_faces = false
	return camera.get_world_3d().direct_space_state.intersect_ray(query)

func outside_cursor(dish: DishBody, region: StainRegionConfig, margin: float) -> Vector2:
	var normal: Vector3 = (dish.global_basis * region.surface_normal).normalized()
	var faces: PackedVector3Array = dish.stains.surface_faces[region.region_id]
	for axis: Vector3 in [camera.global_basis.x, -camera.global_basis.x, camera.global_basis.y, -camera.global_basis.y]:
		var direction: Vector3 = axis.slide(normal).normalized()
		if direction.length_squared() < 0.1:
			continue
		var furthest: float = -INF
		var edge: Vector3
		for local: Vector3 in faces:
			var world: Vector3 = dish.to_global(local)
			if world.dot(direction) > furthest:
				furthest = world.dot(direction)
				edge = world
		var cursor: Vector2 = camera.unproject_position(edge + direction * margin)
		var hit: Dictionary = surface_at(cursor)
		if hit.get("collider") == dish and dish.get_stain_region(hit.position, hit.normal) == null and ((hit.position as Vector3) - edge).dot(direction) >= margin * 0.8:
			return cursor
	check(false, "Fixture must find real visible ceramic just outside the stain, without bypassing the rim.")
	return camera.unproject_position(surface_sample(dish, region))

func capture_aim(name: String) -> void:
	if DisplayServer.get_name() == "headless" or not OS.get_cmdline_user_args().has("--capture"):
		return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png("res://Temp/step31-sponge-aim-" + name + ".png") == OK, "A real sponge aim preview must save.")

func verify_aim_case(name: String, rate: int, right: bool) -> void:
	Engine.physics_ticks_per_second = rate
	var dish: DishBody = await prepare_oil(name, true, right)
	var region: StainRegionConfig = oil_region(dish)
	var cursor: Vector2 = await outside_cursor(dish, region, 0.004)
	motion(cursor)
	await ticks(3)
	var marker := game.get_node("GameHUD/ToolAim") as Control
	check(marker.visible and carry.contact_dish == null and not carry.is_using_tool(), "Idle sponge must stay free while displaying its actual cursor aim point.")
	check(marker.get_global_rect().get_center().distance_to(cursor) < 1.0, "Idle marker must identify the cursor position rather than the broad sponge visual.")
	var central: Dictionary = surface_at(cursor)
	check(central.get("collider") == dish and dish.get_stain_region(central.position, central.normal) == null, "The central first hit must be visible ceramic outside every exact stain footprint.")
	var before: Dictionary = amounts()
	button(MOUSE_BUTTON_LEFT, true)
	await ticks(5)
	unchanged(before)
	stroke = SlowDriver.new()
	stroke.viewport = root
	stroke.center = cursor
	game.add_child(stroke)
	stroke.enabled = true
	await ticks(ceili(float(rate) * 0.2))
	var progress: StainRegionState = carry.get_dish_state(dish).stain_regions[region.region_id]
	var start: float = progress.remaining_amount
	var frame: int = Engine.get_physics_frames()
	await ticks(rate / 2)
	var seconds: float = float(Engine.get_physics_frames() - frame) / float(rate)
	var removed: float = start - progress.remaining_amount
	check(absf(removed - seconds * 0.5) <= 0.06 + 1e-6, "Slow 10 Hz small movements must retain the normal time-based rate, without requiring rapid rubbing.")
	check(carry.contact_assisted and carry.contact_dish == dish and dish.get_stain_region(carry.contact_point, carry.contact_normal) == region, "Nearby visible stain must receive an actual same-frame first-hit contact within the sponge footprint.")
	check(carry.contact_point.distance_to(central.position) <= 0.0085, "Assistance must remain within 8 mm of the original first surface.")
	var actual: Dictionary = surface_at(camera.unproject_position(carry.contact_point))
	check(actual.get("collider") == dish and (actual.position as Vector3).distance_to(carry.contact_point) < 0.0006 and (actual.normal as Vector3).dot(carry.contact_normal) > 0.99, "Independent first-solid ray must certify the real assisted contact and normal.")
	# ticks() resumes before HUD _process; inspect the point after idle UI work.
	await create_timer(0.0).timeout
	check(marker.visible and marker.get_global_rect().get_center().distance_to(camera.unproject_position(carry.contact_point)) < 1.0, "Visible marker must show the actual assisted contact, even while hidden by the sponge mesh.")
	unchanged(before, dish, region.region_id)
	if rate == 120 and not right:
		await capture_aim(name + "-assisted")
	stroke.enabled = false
	await ticks(3)
	before = amounts()
	await ticks(rate / 3)
	unchanged(before)
	check(not carry.contact_active and carry.sponge_scrub_delta == 0.0, "Keeping left held while stationary must still produce no cleaning.")
	var at: float = progress.remaining_amount
	motion(cursor + Vector2(0.01, 0.01))
	await ticks(2)
	check(at - progress.remaining_amount <= 0.06001, "One movement after a long idle must grant at most 120 ms, never the entire idle interval.")
	# Leave the dish without releasing left, then return using fresh motion.
	motion(Vector2.ONE)
	await ticks(3)
	before = amounts()
	await ticks(rate / 4)
	unchanged(before)
	check(carry.is_using_tool() and carry.contact_dish == null, "Leaving the dish must stop all progress while retaining the held sponge intention.")
	at = progress.remaining_amount
	motion(cursor)
	await ticks(2)
	check(carry.is_using_tool() and carry.contact_dish == dish and progress.remaining_amount < at, "Fresh motion back onto the visible dish must resume scrubbing without another left press.")
	await ticks(2)
	before = amounts()
	await ticks(rate / 4)
	unchanged(before)
	await stop_wiping()
	motion(Vector2.ONE)
	await ticks(3)
	before = amounts()
	button(MOUSE_BUTTON_LEFT, true)
	await ticks(3)
	unchanged(before)
	check(carry.is_using_tool() and carry.contact_dish == null, "An immersive sponge press may start off the dish, but cannot grant contact or progress there.")
	at = progress.remaining_amount
	motion(cursor)
	await ticks(2)
	check(progress.remaining_amount < at and carry.contact_dish == dish, "Holding left from outside and moving onto the visible stain must start a genuine scrub without another press.")
	await stop_wiping()
	var far: Vector2 = await outside_cursor(dish, region, 0.014)
	motion(far)
	await ticks()
	before = amounts()
	button(MOUSE_BUTTON_LEFT, true)
	motion(far + Vector2(0.01, 0))
	await ticks(5)
	unchanged(before)
	check(not carry.contact_assisted and carry.contact_region == null, "Visible ceramic beyond the small footprint must not select a nearby stain.")
	await stop_wiping()
	motion(cursor)
	await ticks()
	central = surface_at(cursor)
	var barrier: StaticBody3D = blocker(camera.to_local(camera.global_position.lerp(central.position, 0.5)), Vector3.ONE * 0.002)
	await ticks(3)
	before = amounts()
	button(MOUSE_BUTTON_LEFT, true)
	motion(cursor + Vector2(0.01, 0))
	await ticks(5)
	unchanged(before)
	check(carry.contact_dish == null and not carry.contact_assisted, "A tiny foreground covering only the central ray must block assistance even when nearby rays remain clear.")
	barrier.free()
	at = progress.remaining_amount
	motion(cursor - Vector2(0.01, 0))
	await ticks(3)
	check(carry.is_using_tool() and carry.contact_dish == dish and progress.remaining_amount < at, "Clearing a foreground and making fresh motion must resume the same held stroke, without progress through the blocker.")
	await stop_wiping()
	if rate == 30 and not right:
		await start_wiping(dish, region)
		open_pause(false)
		check(not marker.visible, "Pause must hide the immersive aim indicator immediately.")
		resume(true)
		await ticks(3)
		check(marker.visible and not carry.is_using_tool(), "Resume may restore the idle indicator but never replay old washing.")
		await stop_wiping()
		tap(&"game_toggle_close")
		await wait_transition()
		check(not marker.visible, "F exit must remove the immersive-only marker.")
	print("SPONGE_AIM_CASE_OK: ", name, " hz=", rate, " right=", right, " seconds=", seconds, " removed=", removed)

func verify() -> void:
	var original_rate: int = Engine.physics_ticks_per_second
	for rate in [30, 120]:
		for name in ["TrayPlate01", "TrayMug01"]:
			for right in [false, true]:
				await verify_aim_case(name, rate, right)
	Engine.physics_ticks_per_second = original_rate
	game.free()
	if failures == 0:
		print("SPONGE_AIM_OK")
	quit(0 if failures == 0 else 1)
