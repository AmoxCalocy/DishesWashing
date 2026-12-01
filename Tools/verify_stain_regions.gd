extends "res://Tools/verify_tool_contact.gd"
## Step 24: godot --headless --path . --script Tools/verify_stain_regions.gd
## Graphics: godot --path . --script Tools/verify_stain_regions.gd -- --capture

func region_sample(dish: DishBody, region: StainRegionConfig) -> Dictionary:
	var faces: PackedVector3Array = dish.stains.surface_faces[region.region_id]
	var best: float = INF
	var sample: Dictionary = {}
	for index in range(0, faces.size(), 3):
		var point: Vector3 = (faces[index] + faces[index + 1] + faces[index + 2]) / 3.0
		var distance: float = point.distance_squared_to(region.surface_position)
		if distance < best:
			best = distance
			var normal: Vector3 = (faces[index + 1] - faces[index]).cross(faces[index + 2] - faces[index]).normalized()
			if normal.dot(region.surface_normal) < 0.0:
				normal = -normal
			sample = {"point": point, "normal": normal}
	return sample

func capture_stains(name: String) -> void:
	if DisplayServer.get_name() == "headless" or not OS.get_cmdline_user_args().has("--capture"):
		return
	await ticks(2)
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png("res://Temp/step24-" + name + ".png") == OK, "A stain preview must save.")

func sample_pixels(point: Vector2) -> PackedColorArray:
	var picture: Image = root.get_texture().get_image()
	var scale: Vector2 = Vector2(picture.get_size()) / root.get_visible_rect().size
	var pixels := PackedColorArray()
	for x in range(-1, 2):
		for y in range(-1, 2):
			pixels.append(picture.get_pixel(clampi(roundi(point.x * scale.x) + x, 0, picture.get_width() - 1), clampi(roundi(point.y * scale.y) + y, 0, picture.get_height() - 1)))
	return pixels

func check_stain_pixels(dish: DishBody, region: StainRegionConfig, cursor: Vector2) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var shown: PackedColorArray = sample_pixels(cursor)
	var patch: MeshInstance3D = dish.stains.patches[region.region_id]
	patch.hide()
	await RenderingServer.frame_post_draw
	var hidden: PackedColorArray = sample_pixels(cursor)
	patch.show()
	var difference: float = 0.0
	for index in shown.size():
		difference += absf(shown[index].r - hidden[index].r) + absf(shown[index].g - hidden[index].g) + absf(shown[index].b - hidden[index].b)
	difference /= float(shown.size())
	print("STAIN_PIXELS: ", dish.dish_type, " ", region.region_id, " difference=", difference)
	check(difference > 0.01, "Every task stain must be visible in native pixels: " + str(region.region_id))

func verify_geometry() -> void:
	await load_game()
	check(carry.dish_states.size() == 3, "Each original dish must have one production state.")
	for name in ["TrayPlate01", "TrayPlate02", "TrayMug01"]:
		var dish := game.get_node("PlayableDishes/" + name) as DishBody
		check(dish.stains != null and dish.stain_config.stain_regions.size() == (8 if dish.dish_type == &"plate" else 6), "Each original dish must own its visible production layout.")
		var kinds_by_surface: Dictionary = {}
		var item := HandItem.new(dish)
		var model_vertex_count: int = 0
		for mesh: MeshInstance3D in dish.get_node("Model").find_children("*", "MeshInstance3D", true, false):
			model_vertex_count += mesh.mesh.get_faces().size()
		check(item.get_placement_faces().size() == model_vertex_count, "Stain overlays must never enter physical clearance or cup-opening geometry.")
		for region: StainRegionConfig in dish.stain_config.stain_regions:
			check(not region.region_id.is_empty() and region.initial_amount > 0.0, "Every task stain needs identity, type and a positive initial amount.")
			if not kinds_by_surface.has(region.surface_id):
				kinds_by_surface[region.surface_id] = []
			kinds_by_surface[region.surface_id].append(region.stain_type)
			var patch: MeshInstance3D = dish.stains.patches[region.region_id]
			check(patch.get_parent() == dish.stains and patch.layers == 1 and patch.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "Each overlay must stay attached, on the ordinary visual layer, without shadow or physics.")
			var faces: PackedVector3Array = dish.stains.surface_faces[region.region_id]
			check(not faces.is_empty(), "A stain must cover original triangles, never a floating billboard.")
			# Independent native rays at every rendered triangle centre certify support.
			for index in range(0, faces.size(), 3):
				var point: Vector3 = dish.to_global((faces[index] + faces[index + 1] + faces[index + 2]) / 3.0)
				var normal: Vector3 = dish.global_basis * region.surface_normal.normalized()
				var query := PhysicsRayQueryParameters3D.create(point + normal * 0.002, point - normal * 0.002, MeshSurfaceCollision.DISH_LAYER)
				query.hit_back_faces = false
				var hit: Dictionary = camera.get_world_3d().direct_space_state.intersect_ray(query)
				if hit.get("collider") != dish or (hit.get("position", Vector3.INF) as Vector3).distance_to(point) >= 0.00015:
					print("STAIN_SUPPORT: ", name, " ", region.region_id, " triangle=", index / 3, " p=", point, " hit=", hit.get("position"), " body=", hit.get("collider"))
				check(hit.get("collider") == dish and (hit.get("position", Vector3.INF) as Vector3).distance_to(point) < 0.00015, "Every visible patch triangle must lie on its actual dish surface.")
			var sample: Dictionary = region_sample(dish, region)
			check(dish.get_stain_region(dish.to_global(sample.point), dish.global_basis * sample.normal) == region, "Surface samples must resolve their exact configuration.")
			check(dish.get_stain_region(dish.to_global(sample.point + sample.normal * 0.002), dish.global_basis * sample.normal) == null, "Points off the real surface cannot identify a stain.")
			check(dish.get_stain_region(dish.to_global(sample.point), -(dish.global_basis * sample.normal)) == null, "The opposite face normal cannot identify this stain.")
			if region.surface_id == &"inside_wall":
				var point: Vector3 = dish.to_global(sample.point)
				var normal: Vector3 = dish.global_basis * sample.normal
				var outside := PhysicsRayQueryParameters3D.create(point - normal * 0.015, point + normal * 0.003, MeshSurfaceCollision.DISH_LAYER)
				outside.hit_back_faces = false
				var hit: Dictionary = camera.get_world_3d().direct_space_state.intersect_ray(outside)
				check(hit.get("collider") == dish and dish.get_stain_region(hit.position, hit.normal) == null, "A ray from outside the cup must stop on clean outer ceramic, never select an inner stain through the wall.")
		for kinds: Array in kinds_by_surface.values():
			check(kinds.has(StainRegionConfig.Kind.FOOD_RESIDUE) and kinds.has(StainRegionConfig.Kind.OIL), "Each task surface must have both residue and oil patches.")
	var first := game.get_node("PlayableDishes/TrayPlate01") as DishBody
	var second := game.get_node("PlayableDishes/TrayPlate02") as DishBody
	check(first.stain_config == second.stain_config and first.stains != second.stains, "Shared immutable layout must retain independent per-dish visuals.")
	for id: StringName in first.stains.patches:
		check(first.stains.patches[id].mesh != second.stains.patches[id].mesh and first.stains.patches[id].material_override != second.stains.patches[id].material_override, "One dish must not own another dish's mutable visual objects.")
	var tray_center: Vector3 = (first.global_position + second.global_position + (game.get_node("PlayableDishes/TrayMug01") as Node3D).global_position) / 3.0
	await stand(Vector3(tray_center.x, 0.03, 0.65))
	camera.look_at(tray_center)
	await ticks()
	await capture_stains("world")

func verify_reachable_regions() -> void:
	for name in ["TrayPlate01", "TrayMug01"]:
		if not await pair(name, ToolState.Tool.SPRAYER, false):
			continue
		var dish: DishBody = carry.held_dish
		for progress: StainRegionState in carry.get_dish_state(dish).stain_regions.values():
			progress.remaining_amount = progress.initial_amount
		await pose_at(Vector3(0, 0.03, 0.9), 0, -15)
		tap(&"game_toggle_close")
		await wait_transition()
		check(router.hand_mode == GameInput.HandMode.CLOSE_UP, "Reachability needs the actual immersive mode.")
		var flipped: bool = false
		for region: StainRegionConfig in dish.stain_config.stain_regions:
			if region.surface_id == &"back" and not flipped:
				# Aim at hidden back patches while still viewing the actual front.
				for hidden: StainRegionConfig in dish.stain_config.stain_regions:
					if hidden.surface_id != &"back":
						continue
					var hidden_sample: Dictionary = region_sample(dish, hidden)
					await use_at(camera.unproject_position(dish.to_global(hidden_sample.point)))
					check(carry.contact_active and carry.contact_normal.dot(dish.global_basis * Vector3.UP) > 0.9 and carry.contact_region != hidden, "A cursor aimed at a hidden back stain must stop on the real front face.")
				button(MOUSE_BUTTON_LEFT, false)
				drag(MOUSE_BUTTON_MIDDLE, Vector2(PI / 0.01, 0))
				await ticks()
				flipped = true
			var sample: Dictionary = region_sample(dish, region)
			var cursor: Vector2 = camera.unproject_position(dish.to_global(sample.point))
			await use_at(cursor)
			print("STAIN_HIT: ", name, " ", region.region_id, " active=", carry.contact_active, " selected=", carry.contact_region.region_id if carry.contact_region != null else &"")
			check(carry.contact_active and carry.contact_dish == dish and carry.contact_region == region, "Actual cursor/tool contact must reach each task stain without a replacement collider: " + str(region.region_id))
			if carry.contact_active:
				check_contact(dish, cursor)
			var patch: MeshInstance3D = dish.stains.patches[region.region_id]
			check(patch.layers == ImmersionFocus.FOREGROUND_LAYER, "Every original stain must join the sharp held foreground.")
			button(MOUSE_BUTTON_LEFT, false)
			motion(Vector2(50, 50))
			await ticks()
			check(carry.contact_region == null, "Inactive contact must not expose a stale region.")
			await check_stain_pixels(dish, region, cursor)
			if region.region_id in [&"front_oil_02", &"back_oil_02", &"inside_bottom_oil", &"inside_wall_oil_02"]:
				await capture_stains(str(dish.dish_type) + "-" + str(region.region_id))
		if dish.dish_type == &"mug":
			drag(MOUSE_BUTTON_MIDDLE, Vector2(0, -28))
			motion(Vector2(50, 50))
			await ticks()
			await capture_stains("mug-tilted")
		tap(&"game_toggle_close")
		await wait_transition()
		for patch: MeshInstance3D in dish.stains.patches.values():
			check(patch.layers == 1, "F exit must restore each original stain's visual layer.")

func verify_world_targeting_and_occlusion() -> void:
	await load_game()
	var dish := game.get_node("PlayableDishes/TrayPlate02") as DishBody
	await stand(Vector3(dish.global_position.x, 0.03, 0.7))
	for region: StainRegionConfig in dish.stain_config.stain_regions:
		var sample: Dictionary = region_sample(dish, region)
		camera.look_at(dish.to_global(sample.point))
		await ticks()
		var selected: StainRegionConfig = targeting.query_stain_region()
		if region.surface_id == &"front":
			check(selected == region, "An ordinary crosshair must identify the actual placed front patch.")
		else:
			check(selected != region, "An ordinary crosshair must not see a back stain through the front.")
	var region: StainRegionConfig = dish.stain_config.stain_regions[0]
	var sample: Dictionary = region_sample(dish, region)
	camera.look_at(dish.to_global(sample.point))
	await ticks()
	var barrier := StaticBody3D.new()
	barrier.collision_layer = MeshSurfaceCollision.ENVIRONMENT_LAYER
	barrier.collision_mask = 0
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.3, 0.3, 0.02)
	shape.shape = box
	barrier.add_child(shape)
	game.add_child(barrier)
	barrier.global_transform = Transform3D(camera.global_basis, camera.global_position - camera.global_basis.z * 0.25)
	await ticks()
	check(targeting.query_stain_region() == null, "A foreground environment surface must block stain selection.")
	barrier.free()
	await ticks()
	check(targeting.query_stain_region() == region, "Removing a foreground obstruction must restore the actual region.")
	await stand(Vector3(dish.global_position.x, 0.03, 2.8))
	camera.look_at(dish.to_global(sample.point))
	await ticks()
	check(targeting.query_stain_region() == null, "Stain selection must retain the existing world range.")

func verify_lifecycle() -> void:
	if not await pair("TrayPlate01", ToolState.Tool.SPONGE, true):
		return
	var dish: DishBody = carry.held_dish
	var original: Dictionary = {}
	for region: StainRegionConfig in dish.stain_config.stain_regions:
		original[region.region_id] = {"amount": region.initial_amount, "pose": dish.stains.patches[region.region_id].transform, "mesh": dish.stains.patches[region.region_id].mesh}
	await pose_at(Vector3(0, 0.03, 0.9), 0, -15)
	tap(&"game_toggle_close")
	await wait_transition()
	drag(MOUSE_BUTTON_MIDDLE, Vector2(35, 24))
	await ticks()
	router.set_interface_open(true)
	await ticks()
	var paused_pose: Transform3D = dish.global_transform
	await ticks(8)
	check(dish.global_transform.is_equal_approx(paused_pose) and carry.contact_region == null, "Pause must retain the original stained dish pose and expose no active region.")
	await capture_stains("paused")
	router.set_interface_open(false)
	await ticks()
	tap(&"game_toggle_close")
	await wait_transition()
	await pose_at(Vector3(0, 0.03, 1.3), 180, 0)
	tap(&"game_drop")
	await ticks(20)
	check(dish.location == DishBody.Location.WORLD, "Lifecycle must include a real G release with the original stained dish.")
	for region: StainRegionConfig in dish.stain_config.stain_regions:
		var patch: MeshInstance3D = dish.stains.patches[region.region_id]
		check(region.initial_amount == original[region.region_id].amount and patch.mesh == original[region.region_id].mesh and patch.transform.is_equal_approx(original[region.region_id].pose), "Rotation/F/pause/gravity must not replace, erase or change the original stain layout.")
		var sample: Dictionary = region_sample(dish, region)
		check(dish.get_stain_region(dish.to_global(sample.point), dish.global_basis * sample.normal) == region, "Region lookup must follow the simulated original full dish pose.")
	var viewer := (load("res://Scenes/kitchen-demo.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(viewer)
	check(viewer.find_children("Stains", "Node3D", true, false).is_empty(), "F6 display dishes must retain their clean original models.")
	viewer.free()

func verify() -> void:
	await verify_geometry()
	await verify_world_targeting_and_occlusion()
	await verify_reachable_regions()
	await verify_lifecycle()
	game.free()
	if failures == 0:
		print("STAIN_REGIONS_OK")
	quit(0 if failures == 0 else 1)
