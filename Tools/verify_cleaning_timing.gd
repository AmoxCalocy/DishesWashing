extends "res://Tools/verify_foam_rinsing.gd"
## Step 34: independent timing, actual input and complete original plate/mug cleaning.
## godot --headless --path . --script Tools/verify_cleaning_timing.gd
## godot --path . --script Tools/verify_cleaning_timing.gd -- --capture

class ReplayGate extends Node:
	var replaying: bool = false
	var external_motion_count: int = 0
	func _input(event: InputEvent) -> void:
		# OS cursor/warp events must not replace a scripted first-surface aim.
		# Replayed events still traverse the unchanged production input router.
		if event is InputEventMouseMotion and not replaying:
			external_motion_count += 1
			get_viewport().set_input_as_handled()

class TimingStroke extends StrokeDriver:
	var packet_hz: float = 60.0
	var gate: ReplayGate
	func _physics_process(delta: float) -> void:
		if not enabled:
			return
		interval += delta
		while interval + 1e-9 >= 1.0 / packet_hz:
			interval -= 1.0 / packet_hz
			packets += 1
			var event := InputEventMouseMotion.new()
			event.position = center + Vector2(0.8 if packets % 2 == 0 else -0.8, 0)
			event.relative = Vector2(1.6 if packets % 2 == 0 else -1.6, 0)
			gate.replaying = true
			viewport.push_input(event, true)
			gate.replaying = false

class TimingObserver extends Node:
	var carry_ref: DishCarry
	var water_ref: FaucetWater
	var dish_ref: DishBody
	var driver: TimingStroke
	var started_usec: int = Time.get_ticks_usec()
	var seconds: float = 0.0
	var process_count: int = 0
	var probe_region: StainRegionConfig
	var samples: Array[Dictionary] = []
	var last_packet: int = -1
	var full_run: bool = false
	var previous_dirt: Dictionary[StringName, float] = {}
	var previous_foam: Dictionary[StringName, float] = {}
	var wipe_residue_seconds: float = 0.0
	var wipe_oil_seconds: float = 0.0
	var rinse_seconds: float = 0.0
	var bad_contact_frames: int = 0
	func _ready() -> void:
		process_physics_priority = 6
	func _process(_delta: float) -> void:
		process_count += 1
	func _physics_process(delta: float) -> void:
		seconds += delta
		if dish_ref == null:
			return
		var state: DishState = carry_ref.get_dish_state(dish_ref)
		var region: StainRegionConfig
		if carry_ref.is_using_tool() and carry_ref.contact_dish == dish_ref:
			region = dish_ref.get_stain_region(carry_ref.contact_point, carry_ref.contact_normal)
		if probe_region != null:
			if region != probe_region:
				bad_contact_frames += 1
			var on_packet: bool = driver != null and driver.enabled
			if not on_packet or driver.packets != last_packet:
				var progress: StainRegionState = state.stain_regions[probe_region.region_id]
				samples.append({"seconds": seconds, "wall_usec": Time.get_ticks_usec(), "process_count": process_count, "dirt": progress.remaining_amount, "foam": progress.foam_amount})
				if on_packet:
					last_packet = driver.packets
		if full_run and region != null:
			var progress: StainRegionState = state.stain_regions[region.region_id]
			# Independent continuous first-surface time, not sponge_scrub_delta.
			# Count the last clamped tick, but no later idle ticks on a clean region.
			if carry_ref.held_tool() == water_ref.sprayer:
				if water_ref.flow_mode == FaucetWater.FlowMode.HELD and previous_foam.get(region.region_id, 0.0) > 0.0:
					rinse_seconds += delta
			elif previous_dirt.get(region.region_id, 0.0) > 0.0:
				if progress.stain_type == StainRegionConfig.Kind.FOOD_RESIDUE:
					wipe_residue_seconds += delta
				else:
					wipe_oil_seconds += delta
		for id: StringName in state.stain_regions:
			previous_dirt[id] = state.stain_regions[id].remaining_amount
			previous_foam[id] = state.stain_regions[id].foam_amount

var observer: TimingObserver
var rate_rows: Array[Dictionary] = []
var complete_rows: Array[Dictionary] = []
var timing_config: Dictionary
var replay_gate: ReplayGate

func motion(position: Vector2, relative: Vector2 = Vector2(10, 0)) -> void:
	replay_gate.replaying = true
	super.motion(position, relative)
	replay_gate.replaying = false

func load_game() -> void:
	await super.load_game()
	observer = TimingObserver.new()
	observer.carry_ref = carry
	observer.water_ref = water()
	game.add_child(observer)

func set_timing_config(config: Dictionary) -> void:
	timing_config = config
	Engine.physics_ticks_per_second = config.physics_hz
	Engine.max_fps = config.process_cap

func install_timing_stroke() -> void:
	var driver := TimingStroke.new()
	driver.viewport = root
	driver.packet_hz = timing_config.mouse_hz
	driver.gate = replay_gate
	game.add_child(driver)
	stroke = driver
	observer.driver = driver

func collect_rate(dish: DishBody, region: StainRegionConfig, kind: String, expected: float, spraying: bool) -> void:
	observer.dish_ref = dish
	if spraying:
		await start_spray(dish, region)
	else:
		await start_wiping(dish, region)
	# Stabilize the real packet cadence before taking aligned samples.
	var warmup_start: float = observer.seconds
	var warmup_seconds: float = 0.05 if kind == "foam_rinse" else 0.2
	while observer.seconds - warmup_start + 1e-8 < warmup_seconds:
		await ticks(1)
	observer.samples.clear()
	observer.bad_contact_frames = 0
	observer.last_packet = observer.driver.packets if observer.driver != null else -1
	observer.probe_region = region
	var budget: int = timing_config.physics_hz * 3
	while observer.samples.size() < 2 and budget > 0:
		await ticks(1)
		budget -= 1
	check(observer.samples.size() >= 2, "A timing window must obtain actual independent physics/packet samples.")
	if observer.samples.size() < 2:
		observer.probe_region = null
		return
	var first: Dictionary = observer.samples[0]
	var duration: float = 0.2 if kind == "foam_rinse" else 0.8
	while float(observer.samples.back().seconds) - float(first.seconds) + 1e-8 < duration and budget > 0:
		await ticks(1)
		budget -= 1
	var last: Dictionary = observer.samples.back()
	observer.probe_region = null
	var elapsed: float = float(last.seconds) - float(first.seconds)
	var removed: float = float(first.foam if kind == "foam_rinse" else first.dirt) - float(last.foam if kind == "foam_rinse" else last.dirt)
	var measured: float = removed / elapsed
	check(elapsed + 1e-8 >= duration and observer.bad_contact_frames == 0, "A rate sample must retain continuous actual first-surface contact for the measured duration.")
	check(absf(measured - expected) <= 0.0001, "Equal measured contact time must retain the accepted rate independent of physics, process cap or mouse frequency: " + kind)
	if kind == "foam_rinse":
		check(first.dirt == last.dirt, "Oil must remain unchanged during an independently timed foam rinse.")
	var row: Dictionary = timing_config.duplicate()
	row.merge({"kind": kind, "close": router.hand_mode == GameInput.HandMode.CLOSE_UP, "tool_hand": carry.hands.find(carry.hands[0] if carry.hands[0] != null and carry.hands[0].node == carry.held_tool() else carry.hands[1]), "contact_seconds": elapsed, "removed": removed, "expected_per_second": expected, "measured_per_second": measured, "observed_process_fps": float(int(last.process_count) - int(first.process_count)) / (float(int(last.wall_usec) - int(first.wall_usec)) / 1000000.0)})
	rate_rows.append(row)
	print("CLEANING_RATE: ", JSON.stringify(row))
	await stop_wiping()

func verify_rate_matrix(configs: Array[Dictionary]) -> void:
	for config: Dictionary in configs:
		set_timing_config(config)
		for close: bool in [false, true]:
			var right: bool = config.mouse_hz == 60
			var dish: DishBody = await prepare_wiping("TrayPlate01", close, right)
			install_timing_stroke()
			await collect_rate(dish, dish.stain_config.stain_regions[0], "plain_wet_residue", 0.5, false)
			dish = await prepare_oil("TrayPlate01", close, right)
			install_timing_stroke()
			await collect_rate(dish, dish.stain_config.stain_regions[0], "dosed_wet_residue", 0.75, false)
			var oil: StainRegionConfig = oil_region(dish)
			await collect_rate(dish, oil, "dosed_wet_oil", 0.5, false)
			await change_to_sprayer(close)
			await collect_rate(dish, oil, "foam_rinse", EXPECTED_RINSE_PER_SECOND, true)
			await collect_rate(dish, dish.stain_config.stain_regions[0], "spray_residue", 0.3, true)
	print("CLEANING_RATE_MATRIX_OK: rows=", rate_rows.size())

func capture_timing(label: String) -> void:
	if DisplayServer.get_name() == "headless" or not OS.get_cmdline_user_args().has("--capture"):
		return
	await RenderingServer.frame_post_draw
	check(root.get_texture().get_image().save_png("res://Temp/step34-" + label + ".png") == OK, "A real completed cleaning preview must save.")

func complete_original_dish(name: String, config: Dictionary) -> void:
	set_timing_config(config)
	var dish: DishBody = await prepare_oil(name, true, config.mouse_hz == 60)
	observer.dish_ref = dish
	observer.full_run = true
	install_timing_stroke()
	var state: DishState = carry.get_dish_state(dish)
	var expected_residue: float = 0.0
	var expected_oil: float = 0.0
	var residue_count: int = 0
	var oil_count: int = 0
	for region: StainRegionConfig in dish.stain_config.stain_regions:
		if region.stain_type == StainRegionConfig.Kind.FOOD_RESIDUE:
			expected_residue += region.initial_amount / 0.75
			residue_count += 1
		else:
			expected_oil += region.initial_amount / 0.5
			oil_count += 1
	var flipped: bool = false
	for region: StainRegionConfig in dish.stain_config.stain_regions:
		if region.surface_id == &"back" and not flipped:
			drag(MOUSE_BUTTON_MIDDLE, Vector2(PI / 0.01, 0))
			await ticks()
			flipped = true
		await start_wiping(dish, region)
		await wait_wiped_amount(dish, region, 0.0)
		await stop_wiping()
	check(state.get_cleanliness() == 1.0 and state.get_foam_fraction() == 1.0, "Actual wiping must clean every original region and generate full fixed-cap foam before rinsing.")
	if flipped:
		drag(MOUSE_BUTTON_MIDDLE, Vector2(PI / 0.01, 0))
		await ticks()
	await change_to_sprayer(true)
	flipped = false
	for region: StainRegionConfig in dish.stain_config.stain_regions:
		if region.surface_id == &"back" and not flipped:
			drag(MOUSE_BUTTON_MIDDLE, Vector2(PI / 0.01, 0))
			await ticks()
			flipped = true
		await start_spray(dish, region)
		await wait_rinsed(dish, region, 0.0)
		await stop_spray()
	observer.full_run = false
	check(state.get_cleanliness() == 1.0 and state.get_foam_fraction() == 0.0 and state.detergent_applied and state.meets_cleanliness_requirement(), "The original plate/mug must actually finish at exact 100% dirt cleanliness and zero foam, preserving qualification.")
	var quantum: float = 1.0 / float(config.mouse_hz) + 1.0 / float(config.physics_hz)
	check(observer.wipe_residue_seconds + 1e-6 >= expected_residue and observer.wipe_residue_seconds <= expected_residue + float(residue_count) * quantum + 0.05, "Full residue time may differ only by real packet/physics boundary rounding, not by a frame-rate factor.")
	check(observer.wipe_oil_seconds + 1e-6 >= expected_oil and observer.wipe_oil_seconds <= expected_oil + float(oil_count) * quantum + 0.05, "Full oil time must retain the same independent contact-time budget.")
	var region_count: int = dish.stain_config.stain_regions.size()
	var expected_rinse: float = float(region_count) * RegionState.FOAM_CAPACITY / EXPECTED_RINSE_PER_SECOND
	check(observer.rinse_seconds + 1e-6 >= expected_rinse and observer.rinse_seconds <= expected_rinse + float(region_count) / float(config.physics_hz) + 0.05, "Full regional rinsing must retain 2 units/second with only final-tick clamping overhead.")
	var wall_seconds: float = float(Time.get_ticks_usec() - observer.started_usec) / 1000000.0
	var row: Dictionary = config.duplicate()
	row.merge({"dish": dish.dish_type, "regions": region_count, "route": "actual_dose_wet_sponge_all_dirt_then_held_rinse", "scene_load_excluded": true, "human_playtest": false, "fixture_wall_seconds": wall_seconds, "fixture_physics_seconds": observer.seconds, "observed_process_fps": float(observer.process_count) / wall_seconds, "residue_contact_seconds": observer.wipe_residue_seconds, "oil_contact_seconds": observer.wipe_oil_seconds, "rinse_contact_seconds": observer.rinse_seconds, "total_contact_seconds": observer.wipe_residue_seconds + observer.wipe_oil_seconds + observer.rinse_seconds, "ideal_contact_seconds": expected_residue + expected_oil + expected_rinse, "final_cleanliness": state.get_cleanliness(), "final_foam_fraction": state.get_foam_fraction()})
	complete_rows.append(row)
	await capture_timing("%s-%s-%s" % [dish.dish_type, config.physics_hz, config.mouse_hz])
	print("COMPLETE_DISH_TIMING: ", JSON.stringify(row))

func verify() -> void:
	var original_hz: int = Engine.physics_ticks_per_second
	var original_cap: int = Engine.max_fps
	var original_vsync: int = DisplayServer.window_get_vsync_mode()
	replay_gate = ReplayGate.new()
	root.add_child(replay_gate)
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	var configs: Array[Dictionary] = [
		{"physics_hz": 30, "process_cap": 30, "mouse_hz": 10},
		{"physics_hz": 120, "process_cap": 30, "mouse_hz": 10},
		{"physics_hz": 120, "process_cap": 120, "mouse_hz": 10},
		{"physics_hz": 120, "process_cap": 120, "mouse_hz": 60},
		{"physics_hz": 30, "process_cap": 120, "mouse_hz": 60},
	]
	await verify_rate_matrix(configs)
	for config: Dictionary in [configs[0], configs[3]]:
		for name: String in ["TrayPlate01", "TrayMug01"]:
			await complete_original_dish(name, config)
	Engine.physics_ticks_per_second = original_hz
	Engine.max_fps = original_cap
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_vsync_mode(original_vsync)
	var report := {"display_server": DisplayServer.get_name(), "success": failures == 0, "ignored_external_mouse_motions": replay_gate.external_motion_count, "rate_windows": rate_rows, "complete_dishes": complete_rows, "notes": "VSync is disabled only for this fixture to exercise the process caps. OS mouse/warp motions are excluded from deterministic replay; actual replayed events use production input/contact/water/washing. Fixture timings include actual pumping/wetting/tool input and scripted aiming, not human walking/aiming or full-MVP performance. Per-region boundary rounding is reported, not tuned away to force a target duration."}
	var suffix: String = "headless" if DisplayServer.get_name() == "headless" else "graphics"
	var file := FileAccess.open("res://Temp/step34-cleaning-timing-" + suffix + ".json", FileAccess.WRITE)
	check(file != null, "The measured timing report must save.")
	if file != null:
		file.store_string(JSON.stringify(report, "\t"))
		file.close()
	game.free()
	replay_gate.free()
	if failures == 0:
		print("CLEANING_TIMING_OK")
	quit(0 if failures == 0 else 1)
