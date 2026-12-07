extends "res://Tools/verify_soap_bottle.gd"
## Step 29: real original pump animation, nozzle path and per-dish detergent.
## godot --headless --path . --script Tools/verify_soap_application.gd
## godot --path . --script Tools/verify_soap_application.gd -- --capture

const SoapApplication = preload("res://Scripts/Tools/soap_application.gd")
const SoapHUD = preload("res://Tools/hud_progress_probe.gd")

func application() -> SoapApplication:
	return game.get_node("SoapApplication") as SoapApplication

func capture(name: String) -> void:
	if DisplayServer.get_name() == "headless" or not OS.get_cmdline_user_args().has("--capture"):
		return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png("res://Temp/step29-" + name + ".png") == OK, "Soap application capture must save.")

func prepare(name: String = "TrayPlate01") -> DishBody:
	await load_game()
	await aim_bottle()
	tap(&"game_interact")
	check(carry.held_soap() == bottle(), "Application fixture must pick up the original physical bottle with E.")
	var dish := game.get_node("PlayableDishes/" + name) as DishBody
	await aim(dish)
	check(targeting.query_dish() == dish, "Application fixture must aim at an actual visible placed dish.")
	return dish

func cleaning_snapshot() -> Array:
	var values: Array = [state().faucet_is_on, state().sponge_is_wet]
	for slot: KitchenSlot in registry.slots.values():
		values.append(slot.state.occupant_id)
	for dish: DishState in carry.dish_states.values():
		values.append([dish.instance_id, dish.dish_type, dish.is_held, dish.current_slot_id, dish.get_cleanliness()])
		for region: StainRegionState in dish.stain_regions.values():
			values.append([region.region_id, region.initial_amount, region.remaining_amount, region.foam_amount])
	for dish: DishBody in game.get_node("PlayableDishes").get_children():
		for config: StainRegionConfig in dish.stain_config.stain_regions:
			values.append([config.initial_amount, config.stain_type, config.foam_weight])
	return values

func wait_dose() -> bool:
	var deadline: int = Time.get_ticks_msec() + 2500
	while application().active and not application().stream.visible and Time.get_ticks_msec() < deadline:
		await ticks(1)
	check(application().active and application().stream.visible, "A valid stroke must reach its real dispensing window.")
	return application().active and application().stream.visible

func wait_pump_end() -> void:
	var deadline: int = Time.get_ticks_msec() + 2500
	while application().active and Time.get_ticks_msec() < deadline:
		await ticks(1)
	check(not application().active and not application().stream.visible and not bottle().animation.is_playing(), "One imported pump stroke must finish without queuing another.")
	await ticks()
	check(is_equal_approx(bottle().pump.position.y, 0.212), "The original actuator must return to its original rest height.")

func check_native_path(dish: DishBody) -> void:
	var app: SoapApplication = application()
	var start: Vector3 = bottle().nozzle.global_position
	var direction: Vector3 = bottle().nozzle.global_basis.y.normalized()
	var query := PhysicsRayQueryParameters3D.create(start, start + direction * 0.6, MeshSurfaceCollision.QUERY_MASK, [bottle().get_rid()])
	query.hit_back_faces = false
	var hit: Dictionary = camera.get_world_3d().direct_space_state.intersect_ray(query)
	check(hit.get("collider") == dish and (hit.position as Vector3).distance_to(app.stream_end) < 0.0002, "Independent native nozzle ray must hit the same first dish surface as the actual liquid endpoint.")
	check(app.stream_start.distance_to(start) < 0.00001 and direction.dot((app.stream_end - start).normalized()) > 0.99999, "Liquid must start at the original moving nozzle and follow its actual direction.")
	check((app.stream.global_position - app.stream.global_basis.y * 0.5).distance_to(start) < 0.00001 and (app.stream.global_position + app.stream.global_basis.y * 0.5).distance_to(app.stream_end) < 0.00001, "The drawn cylinder endpoints must match the native nozzle and recipient hit.")
	check(PlacementRules._has_space(carry.hands[0], bottle().global_transform, camera), "The aimed original bottle must clear the recipient and environment.")
	check_near(bottle())
	# Independent short ray to the moved head top, rather than comparing cached transforms.
	var head := bottle().find_child("Pump_Head", true, false) as MeshInstance3D
	var box: AABB = head.mesh.get_aabb()
	var top: Vector3 = head.to_global(Vector3(box.get_center().x + 0.002, box.end.y, box.get_center().z + 0.001))
	var normal: Vector3 = head.global_basis.y.normalized()
	query = PhysicsRayQueryParameters3D.create(top + normal * 0.003, top - normal * 0.003, MeshSurfaceCollision.TOOL_LAYER)
	query.hit_back_faces = false
	hit = camera.get_world_3d().direct_space_state.intersect_ray(query)
	check(hit.get("collider") == bottle() and (hit.position as Vector3).distance_to(top) < 0.0005, "Animated pump-head collision must follow the original moving head surface.")

func check_native_liquid() -> void:
	if DisplayServer.get_name() == "headless":
		return
	paused = true
	await RenderingServer.frame_post_draw
	var shown: Image = root.get_texture().get_image()
	application().stream.hide()
	await RenderingServer.frame_post_draw
	var hidden: Image = root.get_texture().get_image()
	application().stream.show()
	paused = false
	var changed: int = 0
	for y in range(0, shown.get_height(), 2):
		for x in range(0, shown.get_width(), 2):
			var a: Color = shown.get_pixel(x, y)
			var b: Color = hidden.get_pixel(x, y)
			if absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) > 0.04:
				changed += 1
	check(changed > 8, "Native pixels must visibly contain the actual soap stream, independently of pump movement.")

func verify_application() -> void:
	var original_rate: int = Engine.physics_ticks_per_second
	for rate in [30, 120]:
		Engine.physics_ticks_per_second = rate
		for name in ["TrayPlate01", "TrayPlate02", "TrayMug01"]:
			var dish: DishBody = await prepare(name)
			var original: SoapBottle = bottle()
			var identity: int = original.get_instance_id()
			var clip: Animation = original.animation.get_animation(&"Pump_Press")
			var untouched: Array = cleaning_snapshot()
			var messages: Array[String] = []
			carry.message_requested.connect(func(message: String): messages.append(message))
			button(MOUSE_BUTTON_LEFT, true)
			check(application().active and not carry.get_dish_state(dish).detergent_applied, "A fresh left press starts the imported animation without granting detergent before liquid contact.")
			if not await wait_dose():
				continue
			check(original.pump.position.y < 0.204 and original.animation.is_playing(), "The dispensing window must use the original visibly depressed pump.")
			check_native_path(dish)
			for candidate: DishBody in game.get_node("PlayableDishes").get_children():
				check(carry.get_dish_state(candidate).detergent_applied == (candidate == dish), "Only the actually dosed original dish may gain whole-dish detergent eligibility.")
			check(cleaning_snapshot() == untouched, "Pumping must leave all dirt, foam, initial configuration, cleanliness, wetness, supply and occupancy unchanged.")
			await check_native_liquid()
			await capture(name + "-dose-" + str(rate))
			# Distinct rapid clicks during the animation must neither restart nor queue a stroke.
			var at: float = application().elapsed
			for click_index in 6:
				click()
			check(application().elapsed == at, "Clicks during a running pump must not restart its original timeline.")
			button(MOUSE_BUTTON_LEFT, true)
			await wait_pump_end()
			await ticks(rate / 4)
			var doses: int = 0
			for message in messages:
				doses += int(message.begins_with("已向"))
			check(doses == 1 and not application().active, "Holding left past completion and rapid in-animation clicks must result in exactly one dose.")
			check(carry.held_soap() == original and original.get_instance_id() == identity and original.animation.get_animation(&"Pump_Press") == clip, "Pumping must preserve original inventory, bottle identity and imported animation.")
			button(MOUSE_BUTTON_LEFT, false)
			await capture(name + "-applied-" + str(rate))
			var card: Node = SoapHUD.status_card(game, dish)
			check(card != null and card.dose.text == "已施液" and card.clean_bar.value == 0.0, "HUD must expose the same authoritative eligibility without increasing cleanliness.")
			click()
			await wait_pump_end()
			check(cleaning_snapshot() == untouched, "A fresh repeat stroke on an eligible dish cannot directly clean dirt or create foam.")
			await aim_bottle()
			tap(&"game_interact")
			check(carry.held_soap() == null and carry.get_dish_state(dish).detergent_applied, "Returning the bottle must preserve the target dish's eligibility.")
			print("SOAP_APPLIED: ", name, " hz=", rate)
	Engine.physics_ticks_per_second = original_rate

func verify_refusals() -> void:
	var dish: DishBody = await prepare()
	var untouched: Array = snapshot()
	camera.look_at(Vector3(0, 2, -2))
	click()
	check(not application().active and snapshot() == untouched, "A stale cached dish target cannot authorize a pump.")
	await ticks()
	click()
	check(not application().active, "Empty space cannot trigger dosing.")
	await stand(Vector3(0, 0.03, 3.0))
	await aim(dish)
	router.command_requested.emit(&"pump_soap", true)
	check(not application().active and snapshot() == untouched, "A dish beyond the actual 2 m range cannot be dosed.")
	await stand(Vector3(0, 0.03, 0.8))
	await aim(dish)
	var barrier: StaticBody3D = blocker(camera.global_position.lerp(dish.global_position, 0.5))
	await ticks()
	router.command_requested.emit(&"pump_soap", true)
	check(not application().active and snapshot() == untouched, "A foreground solid must block even a forged pump intention.")
	barrier.free()
	await aim(dish)
	var progress: DishState = carry.get_dish_state(dish)
	progress.instance_id = &"wrong_instance"
	click()
	check(not application().active and not progress.detergent_applied, "Unknown or mismatched authoritative dish state must refuse application.")
	progress.instance_id = dish.instance_id
	var hit: Dictionary = targeting.query_surface()
	barrier = blocker((hit.position as Vector3) + (hit.normal as Vector3) * 0.075, Vector3(0.018, 0.018, 0.018))
	await ticks()
	check(targeting.query_dish() == dish, "Nozzle-only occlusion fixture must leave the independent camera-to-dish ray clear.")
	check(carry.position_soap_for_pump(hit.position, hit.normal), "Nozzle-only fixture must still permit a collision-safe original bottle pose.")
	click()
	check(not application().active and snapshot() == untouched, "A blocked actual nozzle-to-dish path must reject application despite a valid camera hit.")
	await capture("blocked-nozzle")
	barrier.free()
	await aim(dish)
	click()
	await ticks(3)
	check(application().active, "Interruption fixture must begin a valid pump.")
	hit = targeting.query_surface()
	barrier = blocker((hit.position as Vector3) + (hit.normal as Vector3) * 0.075, Vector3(0.018, 0.018, 0.018))
	await ticks(20)
	check(not application().active and snapshot() == untouched, "A newly blocked nozzle before dispensing must cancel without granting eligibility.")
	barrier.free()
	await aim(dish)
	click()
	await ticks(3)
	await aim(game.get_node("PlayableDishes/TrayPlate02"))
	await ticks(20)
	check(not application().active and snapshot() == untouched, "Changing recipient during a stroke must cancel, without transferring eligibility to either dish.")
	await aim_bottle()
	tap(&"game_interact")
	await aim(dish)
	router.command_requested.emit(&"pump_soap", true)
	check(not application().active and snapshot() == untouched, "A docked bottle cannot pump through a forged input command.")
	print("SOAP_APPLICATION_REFUSAL_OK")

func verify_pause_return() -> void:
	for during_dose in [false, true]:
		for focus_loss in [false, true]:
			var dish: DishBody = await prepare()
			click()
			if during_dose:
				await wait_dose()
			else:
				await ticks(5)
			var app: SoapApplication = application()
			var at: float = app.elapsed
			var applied: bool = carry.get_dish_state(dish).detergent_applied
			var visible: bool = app.stream.visible
			open_pause(focus_loss)
			await frozen_interval()
			check(app.elapsed == at and app.stream.visible == visible and carry.get_dish_state(dish).detergent_applied == applied, "Pause must freeze the exact original pump/jet/time and retain any already committed eligibility.")
			await capture("paused-" + str(during_dose) + "-" + str(focus_loss))
			resume(focus_loss)
			await ticks(25)
			check(not app.active and not app.stream.visible and carry.get_dish_state(dish).detergent_applied == applied, "Resume must discard the interrupted old stroke without auto-dosing or erasing earlier eligibility.")
			check(is_equal_approx(bottle().pump.position.y, 0.212), "Resume cancellation must restore original head and query surfaces.")
			await aim(dish)
			click()
			await wait_pump_end()
			check(carry.get_dish_state(dish).detergent_applied, "A fresh press after explicit resume must work.")
	var dish: DishBody = await prepare()
	click()
	await ticks(3)
	await aim_bottle()
	tap(&"game_interact")
	await ticks(25)
	check(carry.held_soap() == null and not application().active and not bottle().animation.is_playing() and not carry.get_dish_state(dish).detergent_applied, "E return before dispensing cancels the old stroke without automatic detergent.")
	await capture("returned")
	# Turn to home and return before the next target physics tick: the cached
	# dish hint must follow the new inventory rather than keep its old action.
	dish = await prepare("TrayPlate02")
	click()
	await wait_pump_end()
	camera.look_at(bottle().home_point())
	check(targeting.current_dish == dish, "Return hint fixture must retain the last dish target until the next physics update.")
	check(bottle().can_return(camera, targeting.excluded_bodies), "Same-target return fixture must keep the bottle home visibly within range.")
	tap(&"game_interact")
	var label := game.get_node("GameHUD/Crosshair/TargetName") as Label
	check(carry.held_soap() == null and not label.text.contains("施液"), "Returning with an unchanged dish target must clear the old bottle-only pump hint immediately.")
	print("SOAP_APPLICATION_PAUSE_RETURN_OK")

func verify_return_head_space() -> void:
	var dish: DishBody = await prepare()
	var head := bottle().find_child("Pump_Head", true, false) as MeshInstance3D
	var box: AABB = head.mesh.get_aabb()
	var top: Vector3 = bottle().to_local(head.to_global(Vector3(box.get_center().x + 0.002, box.end.y, box.get_center().z + 0.001)))
	var barrier: StaticBody3D = blocker(bottle().home_pose * top, Vector3(0.006, 0.003, 0.006))
	barrier.global_basis = Basis.IDENTITY
	await ticks()
	click()
	var deadline: int = Time.get_ticks_msec() + 2000
	while application().active and bottle().pump.position.y > 0.204 and Time.get_ticks_msec() < deadline:
		await ticks(1)
	check(application().active and bottle().pump.position.y < 0.204 and not carry.get_dish_state(dish).detergent_applied, "Home-head fixture must first have an actually depressed pump before dispensing.")
	camera.look_at(bottle().home_point())
	check(bottle().can_return(camera, targeting.excluded_bodies), "A head-top obstacle must leave the independent original-home line of sight clear.")
	tap(&"game_interact")
	check(carry.held_soap() == bottle() and not application().active and is_equal_approx(bottle().pump.position.y, 0.212), "E must cancel the stroke and check the full restored head volume, retaining the bottle when that volume is occupied.")
	check(not carry.get_dish_state(dish).detergent_applied, "Rejected mid-stroke return must not grant detergent.")
	barrier.free()
	await ticks()
	tap(&"game_interact")
	check(carry.held_soap() == null, "Removing the real head-top obstacle must permit a fresh E return.")
	print("SOAP_RETURN_HEAD_SPACE_OK")

func verify_retention() -> void:
	var dish: DishBody = await prepare()
	click()
	await wait_pump_end()
	await aim_bottle()
	tap(&"game_interact")
	await aim(dish)
	click()
	await ticks()
	check(carry.held_dish == dish and carry.get_dish_state(dish).detergent_applied, "Actual dish pickup must retain applied eligibility.")
	await aim(game.find_child("SpongeTool", true, false))
	tap(&"game_interact")
	await pose_at(Vector3(0, 0.03, 0.9), 0, -15)
	tap(&"game_toggle_close")
	await wait_transition()
	check(router.hand_mode == GameInput.HandMode.CLOSE_UP and carry.get_dish_state(dish).detergent_applied, "The same applied dish must retain its qualification through F with the original sponge.")
	tap(&"game_toggle_close")
	await wait_transition()
	await pose_at(Vector3(0, 0.03, 1.4), 180, 0)
	tap(&"game_drop")
	await ticks(12)
	check(dish.location == DishBody.Location.WORLD and carry.get_dish_state(dish).detergent_applied, "G free fall must retain the original authoritative detergent eligibility.")
	await aim(dish)
	tap(&"game_interact")
	check(carry.held_dish == dish and carry.get_dish_state(dish).detergent_applied, "Repicking the same free dish must retain eligibility.")
	await load_game()
	for progress: DishState in carry.dish_states.values():
		check(not progress.detergent_applied, "A fresh gameplay instance must start without detergent qualification.")
	var viewer := (load("res://Scenes/kitchen-demo.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(viewer)
	check(viewer.find_child("SoapApplication", true, false) == null and not (viewer.find_child("AnimationPlayer", true, false) as AnimationPlayer).is_playing(), "F6 keeps the original stationary display without pumping gameplay.")
	viewer.free()
	print("SOAP_APPLICATION_RETENTION_OK")

func verify() -> void:
	await verify_application()
	await verify_refusals()
	await verify_pause_return()
	await verify_return_head_space()
	await verify_retention()
	game.free()
	if failures == 0:
		print("SOAP_APPLICATION_OK")
	quit(0 if failures == 0 else 1)
