extends "res://Tools/verify_dish_manipulation.gd"
## Step 19: godot --headless --path . --script Tools/verify_tool_contact.gd
## Visual cases: godot --path . --script Tools/verify_tool_contact.gd -- --capture
## Contact is observable only; this check never implements water or dirt removal.

func capture_contact(name: String) -> void:
	if DisplayServer.get_name() == "headless" or not OS.get_cmdline_user_args().has("--capture"):
		return
	await ticks(3)
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png("res://Temp/step19-" + name + ".png") == OK, "A rendered contact preview must save.")

func use_at(cursor: Vector2) -> void:
	button(MOUSE_BUTTON_LEFT, false)
	motion(cursor)
	await ticks()
	button(MOUSE_BUTTON_LEFT, true)
	motion(cursor + Vector2(0.01, 0), Vector2(0.01, 0))
	await ticks(1)

func verify_occlusion() -> void:
	if not await pair("TrayPlate01", ToolState.Tool.SPRAYER, false):
		return
	await pose_at(Vector3(0, 0.03, 0.9), 0, -15)
	tap(&"game_toggle_close")
	await wait_transition()
	var cursor: Vector2 = camera.unproject_position(carry.held_dish.global_position) + Vector2(12, -8)
	await use_at(cursor)
	check(carry.contact_active, "Occlusion fixture must first have genuine immersive contact.")
	var barrier := StaticBody3D.new()
	barrier.collision_layer = MeshSurfaceCollision.ENVIRONMENT_LAYER
	barrier.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.16, 0.16, 0.012)
	shape.shape = box
	barrier.add_child(shape)
	var visual := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = box.size
	visual.mesh = mesh
	barrier.add_child(visual)
	game.add_child(barrier)
	barrier.global_transform = Transform3D(camera.global_basis, camera.project_position(cursor, 0.2))
	await ticks()
	check(not carry.contact_active and router.target == GameInput.Target.NONE, "The first real environment surface must occlude immersive contact.")
	await capture_contact("occluded")
	barrier.free()
	await ticks()
	await use_at(cursor)
	check(carry.contact_active, "Removing the obstruction and freshly pressing must restore contact.")
	button(MOUSE_BUTTON_LEFT, false)
	# An original unheld physical tool must occlude; only the held tool is excluded.
	var other := game.find_child("SpongeTool", true, false) as CleaningTool
	var original: Transform3D = other.global_transform
	var bounds: AABB = HandItem.new(other).bounds
	other.global_transform = Transform3D(camera.global_basis, camera.project_position(cursor, 0.2) - camera.global_basis * bounds.get_center())
	await ticks()
	await use_at(cursor)
	check(not carry.contact_active and router.target == GameInput.Target.NONE, "An unheld physical tool in front must block immersive contact.")
	other.global_transform = original
	await ticks()
	await use_at(cursor)
	check(carry.contact_active, "The held tool must not block its own fresh surface ray.")
	button(MOUSE_BUTTON_LEFT, false)

# Independent triangle oracle, without production collision queries or offsets.
func mesh_hit(dish: DishBody, cursor: Vector2) -> Dictionary:
	var origin: Vector3 = camera.project_ray_origin(cursor)
	var direction: Vector3 = camera.project_ray_normal(cursor)
	var closest: float = INF
	var result: Dictionary = {}
	for mesh: MeshInstance3D in dish.find_children("*", "MeshInstance3D", true, false):
		var faces: PackedVector3Array = mesh.mesh.get_faces()
		for i in range(0, faces.size(), 3):
			var a: Vector3 = mesh.to_global(faces[i])
			var e1: Vector3 = mesh.to_global(faces[i + 1]) - a
			var e2: Vector3 = mesh.to_global(faces[i + 2]) - a
			var p: Vector3 = direction.cross(e2)
			var determinant: float = e1.dot(p)
			if absf(determinant) < 0.000000001:
				continue
			var offset: Vector3 = origin - a
			var u: float = offset.dot(p) / determinant
			var q: Vector3 = offset.cross(e1)
			var v: float = direction.dot(q) / determinant
			var distance: float = e2.dot(q) / determinant
			if u < 0.0 or v < 0.0 or u + v > 1.0 or distance < 0.0 or distance >= closest:
				continue
			closest = distance
			var normal: Vector3 = e1.cross(e2).normalized()
			if normal.dot(direction) > 0.0:
				normal = -normal
			result = {"position": origin + direction * distance, "normal": normal}
	return result

func check_contact(dish: DishBody, cursor: Vector2) -> void:
	var expected: Dictionary = mesh_hit(dish, cursor)
	check(not expected.is_empty() and carry.contact_active and carry.contact_dish == dish, "Public contact data must identify the actual first visible dish surface.")
	if expected.is_empty() or not carry.contact_active:
		return
	if carry.contact_assisted:
		check(carry.held_tool().tool_kind == ToolState.Tool.SPONGE and carry.contact_point.distance_to(expected.position) <= 0.0085, "Only the immersive sponge may assist within its small visible-surface footprint.")
		expected = mesh_hit(dish, camera.unproject_position(carry.contact_point))
		check(not expected.is_empty(), "An assisted point must still independently reach an actual original model triangle.")
		if expected.is_empty():
			return
	check(carry.contact_point.distance_to(expected.position) < 0.0006, "Contact must match the nearest model triangle, never a hidden back surface.")
	check(carry.contact_normal.dot(expected.normal) > 0.99, "Contact normal must agree with the visible model triangle.")
	var tool: CleaningTool = carry.held_tool()
	if tool.tool_kind == ToolState.Tool.SPRAYER:
		var nozzle := tool.find_child("Spray_Nozzle_Point", true, false) as Node3D
		check(nozzle.global_basis.y.dot((carry.contact_point - nozzle.global_position).normalized()) > 0.999, "The real nozzle must point at the same public contact point used by future washing.")
	else:
		check(tool.global_basis.y.dot(carry.contact_normal) > 0.99, "The sponge must align with that same real surface normal.")
	check_near(tool)

func check_self_exclusion(dish: DishBody, tool: CleaningTool, cursor: Vector2) -> void:
	# Freeze only the carry solver long enough to synchronize an original held
	# query body directly across the ray, rather than relying on a side pose.
	carry.set_physics_process(false)
	var bounds: AABB = carry.hands[0 if carry.hands[0].node == tool else 1].bounds
	tool.global_transform = Transform3D(camera.global_basis, camera.project_position(cursor, 0.2) - camera.global_basis * bounds.get_center())
	await ticks()
	var origin: Vector3 = camera.project_ray_origin(cursor)
	var query := PhysicsRayQueryParameters3D.create(origin, origin + camera.project_ray_normal(cursor), MeshSurfaceCollision.QUERY_MASK)
	query.hit_back_faces = false
	var hit: Dictionary = camera.get_world_3d().direct_space_state.intersect_ray(query)
	check(hit.get("collider") == tool, "The self-exclusion fixture must actually put the original held tool across the ray.")
	motion(cursor + Vector2(0.02, 0), Vector2(0.02, 0))
	carry.set_physics_process(true)
	await ticks(1)
	check_contact(dish, cursor)

func verify_pair(dish_name: String, kind: ToolState.Tool, tool_first: bool) -> void:
	await load_game()
	var dish := game.get_node("PlayableDishes/" + dish_name) as DishBody
	var tool := game.find_child("SpongeTool" if kind == ToolState.Tool.SPONGE else "SprayerTool", true, false) as CleaningTool
	var tool_id: int = tool.get_instance_id()
	var dish_id: int = dish.get_instance_id()
	# Obtain either tool hand through actual pickups, then free the other hand.
	if not tool_first:
		await aim(game.get_node("PlayableDishes/TrayPlate01"))
		click()
	await aim(tool)
	tap(&"game_interact")
	await ticks()
	if not tool_first:
		await pose_at(Vector3(0, 0.03, 1.2), 180, 0)
		tap(&"game_drop")
		await ticks(8)
	await stand(Vector3(0, 0.03, 0.8))
	await aim(dish)
	var slot: KitchenSlot = registry.find_occupied_slot(dish.instance_id)
	check(slot != null, "The placed target must retain its registered source.")
	var center: Vector2 = root.get_visible_rect().size * 0.5
	button(MOUSE_BUTTON_LEFT, true)
	await ticks(4)
	check_contact(dish, center)
	check(slot.state.occupant_id == dish.instance_id and carry.held_dish == null, "Ordinary use must never pick up its target or change occupancy.")
	await capture_contact("world-%s-%s-%s" % [dish.dish_type, kind, tool_first])
	button(MOUSE_BUTTON_LEFT, false)
	await ticks()
	var tool_side: int = 0 if tool_first else 1
	check(tool.global_transform.is_equal_approx(carry.hands[tool_side].safe_pose), "Ordinary release must return the original tool to its own safe hand pose.")
	# E while using takes the original target into the free hand, never the tool home.
	button(MOUSE_BUTTON_LEFT, true)
	await ticks(2)
	tap(&"game_interact")
	await ticks()
	check(carry.hands[tool_side].node == tool and carry.hands[1 - tool_side].node == dish and slot.is_empty(), "E must prioritize dish pickup during ordinary use and retain the tool hand.")
	button(MOUSE_BUTTON_LEFT, false)
	await pose_at(Vector3(0, 0.03, 0.9), 0, -15)
	tap(&"game_toggle_close")
	await wait_transition()
	check(router.hand_mode == GameInput.HandMode.CLOSE_UP and not carry.contact_active, "F must retain original items while clearing old use.")
	var distance: float = carry.get_selected_dish_item().close_distance
	for back in [false, true]:
		if back:
			drag(MOUSE_BUTTON_MIDDLE, Vector2(PI / 0.01, 0))
			await ticks()
		var cursor: Vector2 = camera.unproject_position(dish.global_position) + Vector2(12, -8)
		await use_at(cursor)
		check_contact(dish, cursor)
		if not back:
			await check_self_exclusion(dish, tool, cursor)
		check(carry.contact_normal.dot(dish.global_basis.y) < -0.8 if back else carry.contact_normal.dot(dish.global_basis.y) > 0.8, "Turning the dish must change contact from front/interior to the real outer back.")
		await capture_contact("close-%s-%s-%s-%s" % [dish.dish_type, kind, tool_first, back])
		if kind == ToolState.Tool.SPONGE:
			await ticks(3)
			check(not carry.contact_active, "Holding a stationary immersive sponge must not report continuous scrubbing.")
		button(MOUSE_BUTTON_LEFT, false)
		var off_surface: Vector2 = root.get_visible_rect().size * Vector2(0.2, 0.3)
		motion(off_surface)
		await ticks()
		var free_pose: Transform3D = tool.global_transform
		check(not carry.contact_active, "Immersive release/off-surface motion must end contact.")
		motion(center)
		await ticks()
		check(not carry.contact_active and not tool.global_transform.is_equal_approx(free_pose), "Idle tools must keep following the cursor without snapping onto the dish.")
		await use_at(cursor)
		button(MOUSE_BUTTON_RIGHT, true)
		button(MOUSE_BUTTON_RIGHT, false)
		check(carry.get("_using") and not carry.get("_rotating"), "Immersive right mouse must not rotate or cancel active use.")
		for key: StringName in [&"game_return", &"game_interact"]:
			await use_at(cursor)
			action(key, true)
			await ticks(2)
			action(key, false)
			check(not carry.contact_active and not carry.get("_using"), "Both Q and E rotation must interrupt use and require a fresh left press.")
		await use_at(cursor)
		button(MOUSE_BUTTON_MIDDLE, true)
		motion(cursor + Vector2(3, 2), Vector2(3, 2))
		button(MOUSE_BUTTON_MIDDLE, false)
		check(not carry.contact_active and not carry.get("_using"), "Middle drag must also interrupt active tool use without returning the tool.")
		button(MOUSE_BUTTON_LEFT, false)
		if not back:
			# Restore the angle before the explicit half-turn case.
			carry.get_selected_dish_item().rotation = Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN)
			dish.basis = carry.get_selected_dish_item().rotation
	# Digit intentions never change physical tools; F alone returns the pair.
	for key: StringName in [&"game_tool_none", &"game_tool_sponge", &"game_tool_sprayer"]:
		tap(key)
	check(carry.held_tool() == tool and tool.get_instance_id() == tool_id and dish.get_instance_id() == dish_id, "Digits must neither generate, exchange nor return physical tool identities.")
	tap(&"game_toggle_close")
	await wait_transition()
	check(router.hand_mode == GameInput.HandMode.CARRYING and is_equal_approx(carry.get_selected_dish_item().close_distance, distance), "Only F must return both original hand assignments and retain close distance.")
	check(carry.hands[tool_side].node == tool and carry.hands[1 - tool_side].node == dish, "Round trips must preserve both original stable hands.")
	var home_point: Vector3 = tool.home_pose.origin + Vector3.UP * (0.02 if kind == ToolState.Tool.SPONGE else -0.04)
	var obstruction: StaticBody3D = blocker(camera.to_local(camera.global_position.lerp(home_point, 0.5)), Vector3.ONE * 0.12)
	await ticks()
	tap(&"game_interact")
	check(carry.held_tool() == tool, "An occluded home must reject E return without losing either hand.")
	obstruction.free()
	await ticks()
	await pose_at(Vector3(0, 0.03, 2.2), 180, 0)
	tap(&"game_interact")
	check(carry.held_tool() == tool, "Out-of-range E return must retain the original tool and dish.")
	await pose_at(Vector3(0, 0.03, 0.9), 0, -15)
	tap(&"game_interact")
	await ticks()
	check(carry.held_tool() == null and tool.get_parent() == tool.home_parent and tool.global_transform.is_equal_approx(tool.home_pose) and carry.hands[1 - tool_side].node == dish, "Ordinary E must return only the original tool and preserve the retained dish hand.")
	check(carry.get_dish_state(dish).get_cleanliness() == 0.0, "Contact alone must not clean the production dish.")
	print("TOOL_CONTACT_CASE_OK: ", dish_name, " tool=", kind, " tool_first=", tool_first)

func verify() -> void:
	await verify_occlusion()
	if failures == 0:
		for dish_name in ["TrayPlate02", "TrayMug01"]:
			for kind in [ToolState.Tool.SPONGE, ToolState.Tool.SPRAYER]:
				for tool_first in [false, true]:
					await verify_pair(dish_name, kind, tool_first)
	game.free()
	if failures == 0:
		print("TOOL_CONTACT_OK: original tools/hands, first surfaces, model-triangle contact, free motion and input routing.")
		quit(0)
	else:
		push_error("TOOL_CONTACT_FAILED: %d check(s) failed." % failures)
		quit(1)
