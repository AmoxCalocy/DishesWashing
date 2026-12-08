class_name DishCarry
extends Node
## Two stable hand slots and immersive surface interaction for one dish + tool.

signal inventory_changed
signal contact_changed
signal message_requested(message: String)
signal item_picked_up(item: Node3D)
signal item_returned(item: Node3D)
signal dish_released(dish: DishBody, racked: bool)
signal dish_rotated(dish: DishBody, radians: float)
signal sponge_wetted

const SURFACE_GAP: float = 0.004
const KEY_ROTATION_SPEED: float = PI * 0.5
const FREE_TOOL_DEPTH: float = 0.32
const DISTANCE_STEP: float = 0.02
const ROTATION_STEP: float = PI / 60.0
const MAX_SCRUB_INTERVAL: float = 0.12
const SPONGE_AIM_RADIUS: float = 0.008
const WorldTools = preload("res://Scripts/Tools/world_cleaning_tools.gd")
const SoapBottle = preload("res://Scripts/Tools/soap_bottle.gd")

@export var input_path: NodePath
@export var targeting_path: NodePath
@export var slots_path: NodePath
@export var camera_path: NodePath
@export var anchor_path: NodePath
@export var right_anchor_path: NodePath
@export var close_anchor_path: NodePath
@export var water_path: NodePath
@export var tools_path: NodePath
@onready var game_input: GameInput = get_node(input_path) as GameInput
@onready var targeting: DishTargeting = get_node(targeting_path) as DishTargeting
@onready var registry: KitchenSlotRegistry = get_node(slots_path) as KitchenSlotRegistry
@onready var camera: Camera3D = get_node(camera_path) as Camera3D
@onready var anchor: Marker3D = get_node(anchor_path) as Marker3D
@onready var right_anchor: Marker3D = get_node(right_anchor_path) as Marker3D
@onready var close_anchor: Marker3D = get_node(close_anchor_path) as Marker3D
@onready var water: FaucetWater = get_node(water_path) as FaucetWater if not water_path.is_empty() else null
@onready var tools: WorldTools = get_node(tools_path) as WorldTools if not tools_path.is_empty() else null

var hands: Array[HandItem] = [null, null]
## One authoritative state per original dish, shared with visuals and HUD.
var dish_states: Dictionary[StringName, DishState] = {}
## One shared order, injected before ready; standalone fixtures may omit it.
var order_state: OrderState
var selected_dish_hand: int = -1
var selected_dish: DishBody:
	get:
		var item: HandItem = get_selected_dish_item()
		return item.node as DishBody if item != null else null
## Surface data is eligible for a future washing consumer only while active.
var contact_active: bool = false
var contact_point: Vector3
var contact_normal: Vector3
var contact_dish: DishBody
var contact_assisted: bool = false
var contact_region: StainRegionConfig:
	get:
		return contact_dish.get_stain_region(contact_point, contact_normal) if contact_active and contact_dish != null else null
var wetting_contact_active: bool = false
## Effective contact time for this physics frame, never a stored cleaning credit.
var sponge_scrub_delta: float = 0.0
var held_dish: DishBody:
	get:
		for item in hands:
			if item != null and item.node is DishBody:
				return item.node as DishBody
		return null
var origin_slot_id: StringName:
	get:
		var item: HandItem = _dish_item()
		return item.origin_slot_id if item != null else &""

var _close_item: HandItem
var _using: bool = false
var _wetting: bool = false
var _rotating: bool = false
var _rotation_axis: float = 0.0
var _rotation_blocked: bool = false
var _cursor: Vector2
var _stroke_distance: float = 0.0
var _stroke_interval: float = 0.0
var _transition: Tween
var _world_use_time: float = 0.0
var _last_placement_frame: int = -1

func _ready() -> void:
	if order_state != null:
		dish_states = order_state.dishes
	for dish: DishBody in registry.get_node(registry.dishes_path).get_children():
		if dish.stain_config != null:
			if order_state == null:
				dish_states[dish.instance_id] = DishState.new(dish.instance_id, dish.stain_config, dish.initial_slot_id)
			assert(get_dish_state(dish) != null, "Order dishes must share the authoritative initialized state.")
			dish.stains.bind_states(dish_states)
	game_input.command_requested.connect(_on_command_requested)
	game_input.rotation_requested.connect(_on_rotation)
	game_input.rotation_axis_changed.connect(_on_rotation_axis_changed)
	game_input.tool_cursor_moved.connect(_on_cursor)
	game_input.mode_changed.connect(_on_mode_changed)

func get_dish_state(dish: DishBody) -> DishState:
	var state: DishState = dish_states.get(dish.instance_id) if dish != null else null
	return state if state != null and state.instance_id == dish.instance_id and state.dish_type == dish.dish_type else null

func free_hand() -> int:
	return 0 if hands[0] == null else (1 if hands[1] == null else -1)

func held_count() -> int:
	return int(hands[0] != null) + int(hands[1] != null)

func held_tool() -> CleaningTool:
	for item in hands:
		if item != null and item.node is CleaningTool:
			return item.node as CleaningTool
	return null

func held_soap() -> SoapBottle:
	return hands[0].node as SoapBottle if hands[0] != null else null

func is_using_tool() -> bool:
	return _using and not game_input.interface_open and game_input.hand_mode in [GameInput.HandMode.CARRYING, GameInput.HandMode.CLOSE_UP]

func needs_sponge_motion() -> bool:
	return _stroke_interval >= MAX_SCRUB_INTERVAL

func _dish_item() -> HandItem:
	for item in hands:
		if item != null and item.node is DishBody:
			return item
	return null

func get_selected_dish_item() -> HandItem:
	if selected_dish_hand >= 0 and selected_dish_hand < hands.size():
		var item: HandItem = hands[selected_dish_hand]
		if item != null and item.node is DishBody:
			return item
	return null

func check_placement(slot: KitchenSlot, dish_state: DishState = null) -> PlacementResult:
	if game_input.interface_open or game_input.hand_mode != GameInput.HandMode.CARRYING:
		return PlacementResult.new(PlacementResult.Code.INPUT_BLOCKED)
	if dish_state == null and selected_dish != null:
		dish_state = dish_states.get(selected_dish.instance_id)
	var result: PlacementResult = PlacementRules.evaluate(get_selected_dish_item(), slot, registry, camera, dish_state, targeting.excluded_bodies, targeting.interaction_distance)
	result.hand_index = selected_dish_hand
	return result

func _drop_dish() -> void:
	if game_input.hand_mode != GameInput.HandMode.CARRYING or _last_placement_frame == Engine.get_physics_frames():
		return
	var item: HandItem = get_selected_dish_item()
	if item == null:
		message_requested.emit("请先选择手中的餐具")
		return
	var slot: KitchenSlot = targeting.query_placement_slot()
	if slot != null:
		var decision: PlacementResult = check_placement(slot)
		if decision.is_valid:
			_commit_placement(decision)
		else:
			message_requested.emit(decision.get_reason())
		return
	var pose := Transform3D(item.node.global_basis.orthonormalized(), camera.global_position - camera.global_basis.z * 0.8)
	var hit: Dictionary = targeting.query_surface()
	if not hit.is_empty():
		# Release just before the first real surface, then let gravity decide the
		# final position and angle. There is no final-pose solver or basin search.
		var normal: Vector3 = hit.normal
		var lowest: float = INF
		for corner in 8:
			var point := item.bounds.position + item.bounds.size * Vector3(corner & 1, (corner >> 1) & 1, (corner >> 2) & 1)
			lowest = minf(lowest, (pose.basis * point).dot(normal))
		pose.origin = hit.position + normal * (0.06 - lowest)
	if not PlacementRules._has_space(item, pose, camera):
		message_requested.emit("松手位置被挡住，请稍微移开")
		return
	var dish := item.node as DishBody
	dish.reparent(registry.get_node(registry.dishes_path))
	dish.release_with_gravity(pose)
	_sync_dish_state(dish, &"", false)
	hands[selected_dish_hand] = null
	_last_placement_frame = Engine.get_physics_frames()
	_sync_inventory()
	dish_released.emit(dish, false)

func _commit_placement(decision: PlacementResult) -> void:
	var item: HandItem = hands[decision.hand_index]
	var slot: KitchenSlot = registry.slots.get(decision.slot_id)
	var dish := item.node as DishBody
	dish.stop_motion()
	# Commit one location and one hand synchronously. Snap the real body so its
	# visual and collision pose stay aligned; no intermediate flight or reservation.
	dish.reparent(registry.get_node(registry.dishes_path))
	dish.global_transform = decision.pose
	dish.location = DishBody.Location.REGISTERED
	if slot != null:
		slot.state.occupant_id = dish.instance_id
	_sync_dish_state(dish, decision.slot_id, false)
	hands[decision.hand_index] = null
	# Moved collision bodies reach direct-space queries on the next physics tick.
	# A duplicate request in this tick must not place the other hand through them.
	_last_placement_frame = Engine.get_physics_frames()
	_sync_inventory()
	dish_released.emit(dish, true)

func _sync_dish_state(dish: DishBody, slot_id: StringName, is_held: bool) -> void:
	var state: DishState = dish_states.get(dish.instance_id)
	if state != null and state.instance_id == dish.instance_id and state.dish_type == dish.dish_type:
		state.current_slot_id = slot_id
		state.is_held = is_held

func _select_dish_hand(side: int) -> void:
	if game_input.hand_mode != GameInput.HandMode.CARRYING:
		return
	if hands[side] == null or not hands[side].node is DishBody:
		message_requested.emit("该手没有餐具")
		return
	selected_dish_hand = side
	inventory_changed.emit()

func _on_command_requested(command: StringName, pressed: bool) -> void:
	if command == &"wet_sponge":
		var tool: CleaningTool = held_tool()
		_wetting = pressed and not game_input.interface_open and game_input.hand_mode == GameInput.HandMode.CARRYING and tool != null and tool.tool_kind == ToolState.Tool.SPONGE and water != null
		_using = false
		_stop_contact()
		if not _wetting and not game_input.interface_open:
			_position_idle_tool()
		return
	if command == &"use_tool":
		_wetting = false
		_stroke_distance = 0.0
		_stroke_interval = 0.0
		sponge_scrub_delta = 0.0
		_using = pressed and not game_input.interface_open and game_input.hand_mode in [GameInput.HandMode.CARRYING, GameInput.HandMode.CLOSE_UP] and held_tool() != null
		_world_use_time = 0.0
		if not _using:
			_stop_contact()
			if _close_item == null and not game_input.interface_open:
				_position_idle_tool()
		return
	if command == &"rotate_dish":
		_rotating = pressed and not game_input.interface_open and game_input.hand_mode in [GameInput.HandMode.CARRYING, GameInput.HandMode.CLOSE_UP] and get_selected_dish_item() != null
		_rotation_blocked = false
		if pressed:
			_using = false
			_stop_contact()
			_position_idle_tool()
		return
	if not pressed or game_input.interface_open or game_input.hand_mode == GameInput.HandMode.TRANSITION:
		return
	match command:
		&"pickup_soap":
			_pickup_soap()
		&"return_soap":
			_return_soap()
		&"pickup_dish", &"pickup_tool":
			_pickup(command)
		&"drop_dish":
			_drop_dish()

		&"toggle_close":
			if game_input.hand_mode == GameInput.HandMode.CLOSE_UP:
				_exit_close()
			else:
				_enter_close()
		&"return_tool":
			_return_tool()
		&"select_left_dish", &"select_right_dish":
			_select_dish_hand(0 if command == &"select_left_dish" else 1)
		&"game_zoom_in", &"game_zoom_out":
			_adjust_close_distance(-DISTANCE_STEP if command == &"game_zoom_in" else DISTANCE_STEP)

func _pickup(command: StringName) -> void:
	if game_input.hand_mode not in [GameInput.HandMode.EMPTY, GameInput.HandMode.CARRYING]:
		return
	var side: int = free_hand()
	if side < 0:
		message_requested.emit("双手已满")
		return
	var node: Node3D = targeting.query_dish() if command == &"pickup_dish" else targeting.query_tool()
	if node == null:
		return
	if node is CleaningTool and held_tool() != null:
		message_requested.emit("请先归回手中的清洗工具")
		return
	var item := HandItem.new(node)
	if node is DishBody:
		var dish := node as DishBody
		if dish.location == DishBody.Location.REGISTERED:
			var slot: KitchenSlot = registry.find_occupied_slot(dish.instance_id)
			if slot == null or not slot.accepts(dish.dish_type):
				return
			item.origin_slot_id = slot.config.slot_id
		elif dish.location == DishBody.Location.WORLD:
			for slot: KitchenSlot in registry.slots.values():
				if slot.state.occupant_id == dish.instance_id:
					return
		else:
			return
	if not _solve_pose(item, side):
		message_requested.emit("手边空间不足，请稍微后退")
		return
	if node is DishBody:
		(node as DishBody).stop_motion()
		if not item.origin_slot_id.is_empty():
			registry.slots[item.origin_slot_id].state.occupant_id = &""
		(node as DishBody).location = DishBody.Location.HELD
		_sync_dish_state(node as DishBody, &"", true)
	hands[side] = item
	node.reparent(_anchor(side))
	node.global_transform = item.safe_pose
	_sync_inventory()
	item_picked_up.emit(node)

func _anchor(side: int) -> Marker3D:
	return anchor if side == 0 else right_anchor

func _pickup_soap() -> void:
	if game_input.hand_mode != GameInput.HandMode.EMPTY or held_count() != 0:
		return
	var bottle: SoapBottle = targeting.query_soap()
	if bottle == null:
		return
	var item := HandItem.new(bottle)
	item.rotation = Basis.IDENTITY
	if not _solve_pose(item, 0):
		message_requested.emit("手边空间不足，请稍微后退")
		return
	hands[0] = item
	bottle.reparent(anchor)
	bottle.global_transform = item.safe_pose
	_sync_inventory()
	item_picked_up.emit(bottle)

func _return_soap() -> void:
	if game_input.hand_mode != GameInput.HandMode.SOAP_BOTTLE:
		return
	var bottle: SoapBottle = held_soap()
	if bottle == null:
		return
	if not bottle.can_return(camera, targeting.excluded_bodies):
		message_requested.emit("请靠近并让泵瓶原位出现在画面内，保持无遮挡")
		return
	# The original bottle rests directly on the counter; allow its support contact.
	var space_pose: Transform3D = bottle.home_pose
	space_pose.origin.y += 0.0002
	# A pump must fit at its full rest height even while its head is depressed.
	# Use the original pickup envelope, not cached triangles of an animated head
	# or sub-millimetre imported cap/tube faces that Jolt cannot convexify safely.
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = hands[0].clearance_shape
	query.transform = space_pose * Transform3D(Basis.IDENTITY, hands[0].bounds.get_center())
	query.collision_mask = MeshSurfaceCollision.QUERY_MASK
	query.exclude = [bottle.get_rid()]
	query.margin = 0.0
	if not camera.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty():
		message_requested.emit("泵瓶原位被挡住，请先移开物品")
		return
	bottle.reparent(bottle.home_parent)
	bottle.global_transform = bottle.home_pose
	hands[0] = null
	_sync_inventory()
	item_returned.emit(bottle)

func position_soap_for_pump(point: Vector3, normal: Vector3) -> bool:
	var bottle: SoapBottle = held_soap()
	if bottle == null or game_input.interface_open or game_input.hand_mode != GameInput.HandMode.SOAP_BOTTLE:
		return false
	var up: Vector3 = normal.normalized()
	var wall: bool = absf(up.dot(Vector3.UP)) < 0.7
	if wall:
		# Approach a wall from above as well as outward, keeping the real jet
		# visible below the bottle rather than hiding it along the view axis.
		up = (up + Vector3.UP * 1.5).normalized()
	var front: Vector3 = (camera.global_position - point).slide(up).normalized()
	if wall:
		# On a cup wall, point the nozzle arm down so the bottle stays above
		# the aimed point instead of dipping its side through the countertop.
		front = Vector3.DOWN.slide(up).normalized()
	if front.is_zero_approx():
		front = camera.global_basis.y.slide(up).normalized()
	var right: Vector3 = up.cross(front).normalized()
	var basis := Basis(right, up, right.cross(up).normalized())
	# The base stays above a mug rim; the original moving nozzle aims at the
	# actual target, with no independent or camera-origin liquid emitter.
	var pose := Transform3D(basis, point + up * 0.36 - basis * bottle.rest_nozzle_pose.origin)
	# Unlike a contacting sponge, the bottle must also clear the recipient dish.
	if not _world_tool_pose_is_safe(hands[0], null, pose, up):
		return false
	bottle.global_transform = pose
	return true

func _sync_inventory() -> void:
	if get_selected_dish_item() == null:
		selected_dish_hand = -1
		for side in hands.size():
			if hands[side] != null and hands[side].node is DishBody:
				selected_dish_hand = side
				break
	targeting.excluded_bodies.clear()
	for item in hands:
		if item != null:
			targeting.excluded_bodies.append((item.node as CollisionObject3D).get_rid())
	game_input.carrying_dish = held_dish != null
	var tool: CleaningTool = held_tool()
	var mode: GameInput.HandMode = GameInput.HandMode.SOAP_BOTTLE if held_soap() != null else (GameInput.HandMode.CARRYING if held_count() > 0 else GameInput.HandMode.EMPTY)
	if water != null:
		water.faucet.state.soap_bottle_is_held = held_soap() != null
	game_input.set_context(mode, GameInput.Target.NONE, tool.tool_kind if tool != null else ToolState.Tool.NONE)
	inventory_changed.emit()

func _physics_process(delta: float) -> void:
	sponge_scrub_delta = 0.0
	if game_input.hand_mode == GameInput.HandMode.TRANSITION:
		return
	if _close_item != null:
		if _rotation_axis != 0.0 and not game_input.interface_open:
			_rotate_dish(Vector2(_rotation_axis * KEY_ROTATION_SPEED * delta, 0.0))
		_update_close(delta)
		return
	for side in 2:
		var item: HandItem = hands[side]
		if item != null:
			_solve_pose(item, side)
			item.node.global_transform = item.safe_pose
	_update_world_tool(delta)

func _update_world_tool(delta: float) -> void:
	_stop_contact()
	if _wetting:
		_update_sponge_wetting()
		return
	if not _using or game_input.interface_open or game_input.hand_mode != GameInput.HandMode.CARRYING:
		return
	var tool: CleaningTool = held_tool()
	if tool == null:
		return
	if tool.tool_kind == ToolState.Tool.SPRAYER and camera.global_position.distance_to(tool.home_pose.origin) > 1.5:
		return
	# Requery the first world surface; held items never become world cleaning targets.
	var hit: Dictionary = targeting.query_surface()
	var dish := hit.get("collider") as DishBody
	if dish == null:
		return
	var pose: Transform3D = _surface_tool_pose(tool, hit.position, hit.normal, dish)
	_world_use_time += delta
	if tool.tool_kind == ToolState.Tool.SPONGE:
		# Normal mode supplies the wiping motion while the player aims and walks.
		pose.basis = pose.basis * Basis(Vector3.UP, sin(_world_use_time * TAU * 3.0) * 0.14)
	var side: int = 0 if hands[0] != null and hands[0].node == tool else 1
	var item: HandItem = hands[side]
	if not _world_tool_pose_is_safe(item, dish, pose, hit.normal):
		return
	tool.global_transform = pose
	contact_dish = dish
	contact_point = hit.position
	contact_normal = hit.normal
	contact_active = true
	if tool.tool_kind == ToolState.Tool.SPONGE:
		sponge_scrub_delta = delta
	_set_compression(true)
	contact_changed.emit()

func _update_sponge_wetting() -> void:
	if game_input.interface_open or game_input.hand_mode != GameInput.HandMode.CARRYING:
		return
	var tool: CleaningTool = held_tool()
	if tool == null or tool.tool_kind != ToolState.Tool.SPONGE:
		return
	var hit: Dictionary = targeting.query_water()
	if hit.is_empty() or (hit.collider as Node).get_parent() != water:
		return
	var item: HandItem = hands[0] if hands[0] != null and hands[0].node == tool else hands[1]
	var point: Vector3 = Geometry3D.get_closest_point_to_segment(hit.position, water.stream_start, water.stream_end)
	# Put the sponge's top just below the aimed water surface. Its body must
	# enter the stream without hiding that same aiming point on the next tick.
	var pose := Transform3D(Basis.IDENTITY, point - item.bounds.get_center() - Vector3.UP * (item.bounds.size.y * 0.5 + SURFACE_GAP))
	if not _world_tool_pose_is_safe(item, null, pose, Vector3.UP):
		return
	tool.global_transform = pose
	wetting_contact_active = water.touches_tool(tool)
	if wetting_contact_active and not water.faucet.state.sponge_is_wet:
		water.faucet.state.sponge_is_wet = true
		water.faucet.state_changed.emit()
		message_requested.emit("海绵已湿润")
	if wetting_contact_active:
		sponge_wetted.emit()

func _world_tool_pose_is_safe(item: HandItem, dish: DishBody, pose: Transform3D, normal: Vector3) -> bool:
	if item.node is CleaningTool and (item.node as CleaningTool).tool_kind == ToolState.Tool.SPRAYER and tools != null and tools.solve_hose(pose).is_empty():
		return false
	var camera_bounds: AABB = (camera.global_transform.affine_inverse() * pose) * item.bounds
	if camera_bounds.end.z > -camera.near - SURFACE_GAP:
		return false
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = item.clearance_shape
	query.transform = pose * Transform3D(Basis.IDENTITY, item.bounds.get_center())
	query.collision_mask = MeshSurfaceCollision.QUERY_MASK
	var exclusions: Array[RID] = [(item.node as CollisionObject3D).get_rid()]
	if dish != null:
		exclusions.append(dish.get_rid())
	query.exclude = exclusions
	# A sponge approaching a cup wall may need to lift over the tray rim even
	# while that cup is registered. Every leg still checks the real geometry.
	var raised_approach: bool = dish == null or dish.location == DishBody.Location.WORLD or (dish.dish_type == &"mug" and (item.node as CleaningTool).tool_kind == ToolState.Tool.SPONGE)
	query.margin = SURFACE_GAP
	var space: PhysicsDirectSpaceState3D = camera.get_world_3d().direct_space_state
	if not space.intersect_shape(query, 1).is_empty():
		return false
	var start: Transform3D = Transform3D(pose.basis, item.safe_pose.origin) * Transform3D(Basis.IDENTITY, item.bounds.get_center())
	query.transform = start
	query.motion = pose.origin - item.safe_pose.origin
	if space.cast_motion(query)[0] >= 1.0:
		return true
	# Reach over the container rim before descending onto the visible surface.
	var approach: Transform3D = pose
	approach.origin += normal * maxf(item.bounds.size.length(), 0.12)
	if raised_approach:
		var rim := registry.get_node(registry.basin_path).find_child("Countertop_Surface", true, false) as Node3D
		approach.origin.y = maxf(approach.origin.y, rim.global_position.y + maxf(item.bounds.size.length(), 0.12))
	query.motion = approach.origin - item.safe_pose.origin
	if space.cast_motion(query)[0] < 1.0:
		if not raised_approach:
			return false
		# A low tool cannot turn to its contact orientation beside the counter.
		# Lift in its safe carry orientation, check rotation clearance, then cross.
		var raised: Transform3D = item.safe_pose
		raised.origin.y = maxf(raised.origin.y, approach.origin.y)
		query.transform = item.safe_pose * Transform3D(Basis.IDENTITY, item.bounds.get_center())
		query.motion = raised.origin - item.safe_pose.origin
		if space.cast_motion(query)[0] < 1.0:
			return false
		var rotation_clearance := SphereShape3D.new()
		rotation_clearance.radius = item.bounds.size.length() * 0.5 + item.bounds.get_center().length() + SURFACE_GAP
		query.shape = rotation_clearance
		query.transform = Transform3D(Basis.IDENTITY, raised.origin)
		if not space.intersect_shape(query, 1).is_empty():
			return false
		query.shape = item.clearance_shape
		query.transform = Transform3D(pose.basis, raised.origin) * Transform3D(Basis.IDENTITY, item.bounds.get_center())
		query.motion = approach.origin - raised.origin
		if space.cast_motion(query)[0] < 1.0:
			return false
	query.transform = approach * Transform3D(Basis.IDENTITY, item.bounds.get_center())
	if not space.intersect_shape(query, 1).is_empty():
		return false
	query.motion = pose.origin - approach.origin
	return space.cast_motion(query)[0] >= 1.0

func _solve_pose(item: HandItem, side: int) -> bool:
	var facing: AABB = Transform3D(item.rotation, Vector3.ZERO) * item.bounds
	var distance: float = camera.near + facing.end.z + 0.015
	var start: Vector3 = camera.to_global(Vector3(0, 0, -distance))
	var basis: Basis = camera.global_basis * item.rotation
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = item.clearance_shape
	query.transform = Transform3D(basis, start) * Transform3D(Basis.IDENTITY, item.bounds.get_center())
	query.collision_mask = MeshSurfaceCollision.QUERY_MASK
	# During F, the other held item can still be in front of the carry path.
	# Both items return to separate anchors; neither is a world obstruction.
	query.exclude = targeting.excluded_bodies if _close_item != null else [(item.node as CollisionObject3D).get_rid()]
	query.margin = SURFACE_GAP
	var space: PhysicsDirectSpaceState3D = camera.get_world_3d().direct_space_state
	if not space.intersect_shape(query, 1).is_empty():
		return false
	query.motion = _anchor(side).global_position - start
	var fraction: float = space.cast_motion(query)[0]
	item.safe_pose = Transform3D(basis, start + query.motion * fraction)
	if item.node is CleaningTool and (item.node as CleaningTool).tool_kind == ToolState.Tool.SPRAYER and tools != null:
		item.safe_pose = tools.limit_pose(item.safe_pose)
	return true

func _enter_close() -> void:
	if game_input.hand_mode != GameInput.HandMode.CARRYING:
		return
	var item: HandItem = _dish_item()
	var tool: CleaningTool = held_tool()
	if item == null or tool == null:
		message_requested.emit("请同时拿着一件餐具和清洗工具")
		return
	if tool.tool_kind == ToolState.Tool.SPRAYER and camera.global_position.distance_to(tool.home_pose.origin) > 1.5:
		message_requested.emit("请靠近水槽使用喷头")
		return
	var sphere := SphereShape3D.new()
	sphere.radius = item.bounds.size.length() * 0.5 + item.bounds.get_center().length() + 0.13
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = sphere
	var position: Vector3 = _close_position(item)
	query.transform = Transform3D(Basis.IDENTITY, camera.to_global(position))
	query.collision_mask = MeshSurfaceCollision.QUERY_MASK
	query.exclude = targeting.excluded_bodies
	var close_pose: Transform3D = camera.global_transform * Transform3D(item.rotation, position)
	if not camera.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty() or not _transition_path_is_clear(item, close_pose):
		message_requested.emit("前方清洗空间不足，请稍微后退")
		return
	_close_item = item
	_using = false
	_rotating = false
	_stop_contact()
	game_input.set_context(GameInput.HandMode.TRANSITION, GameInput.Target.NONE, tool.tool_kind)
	item.node.reparent(camera)
	_transition = create_tween()
	_transition.tween_property(item.node, "transform", Transform3D(item.rotation, position), 0.2)
	_transition.finished.connect(func() -> void:
		_cursor = camera.get_viewport().get_visible_rect().size * 0.5
		if not game_input.interface_open:
			camera.get_viewport().warp_mouse(_cursor)
		game_input.set_context(GameInput.HandMode.CLOSE_UP, GameInput.Target.NONE, tool.tool_kind)
	)

func _exit_close() -> void:
	if _close_item == null:
		return
	var item: HandItem = _close_item
	var side: int = hands.find(item)
	if not _solve_pose(item, side) or not _transition_path_is_clear(item, item.safe_pose):
		message_requested.emit("返回手位空间不足，请移开障碍后再按 F")
		return
	_using = false
	_rotating = false
	_stop_contact()
	_position_idle_tool(true)
	if _transition != null and _transition.is_running():
		_transition.kill()
	var local_pose: Transform3D = camera.global_transform.affine_inverse() * item.safe_pose
	game_input.set_context(GameInput.HandMode.TRANSITION, GameInput.Target.NONE, game_input.selected_tool)
	_transition = create_tween()
	_transition.tween_property(item.node, "transform", local_pose, 0.2)
	_transition.finished.connect(_finish_exit)

func _transition_path_is_clear(item: HandItem, destination: Transform3D) -> bool:
	# F keeps the dish angle, so a box sweep covers the whole translation.
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = item.clearance_shape
	query.transform = item.node.global_transform * Transform3D(Basis.IDENTITY, item.bounds.get_center())
	query.collision_mask = MeshSurfaceCollision.QUERY_MASK
	query.exclude = targeting.excluded_bodies
	query.margin = SURFACE_GAP
	var space: PhysicsDirectSpaceState3D = camera.get_world_3d().direct_space_state
	if not space.intersect_shape(query, 1).is_empty():
		return false
	query.motion = destination.origin - item.node.global_position
	return space.cast_motion(query)[0] >= 1.0

func _finish_exit() -> void:
	var side: int = hands.find(_close_item)
	_close_item.node.reparent(_anchor(side))
	_close_item = null
	_sync_inventory()

func _on_cursor(position: Vector2) -> void:
	if _using and not _rotating and not game_input.interface_open and game_input.hand_mode == GameInput.HandMode.CLOSE_UP:
		_stroke_distance += minf(_cursor.distance_to(position), 100.0)
	_cursor = position

func _on_rotation(relative: Vector2) -> void:
	if not _rotating or game_input.interface_open or game_input.hand_mode not in [GameInput.HandMode.CARRYING, GameInput.HandMode.CLOSE_UP]:
		return
	_rotate_dish(-relative * 0.01)

func _on_rotation_axis_changed(axis: float) -> void:
	_rotation_axis = axis
	if axis != 0.0:
		_using = false
		_stop_contact()
		_position_idle_tool()

func _rotate_dish(angles: Vector2) -> void:
	var item: HandItem = _close_item if _close_item != null else get_selected_dish_item()
	if item == null:
		return
	# Small steps plus a radius-based margin guard the arc between samples.
	angles = angles.limit_length(PI)
	var count: int = maxi(1, ceili(angles.length() / ROTATION_STEP))
	var step: Vector2 = angles / float(count)
	var radius: float = item.bounds.size.length() * 0.5 + item.bounds.get_center().length()
	var turned: float = 0.0
	for index in count:
		var rotation: Basis = (Basis(Vector3.UP, -step.x) * Basis(Vector3.RIGHT, -step.y) * item.rotation).orthonormalized()
		var pose := Transform3D(camera.global_basis * rotation, item.node.global_position)
		if not _dish_pose_is_safe(item, pose, SURFACE_GAP + radius * step.length()):
			if not _rotation_blocked:
				message_requested.emit("旋转空间不足，请移开障碍或调整距离")
			_rotation_blocked = true
			break
		_rotation_blocked = false
		item.rotation = rotation
		item.node.global_transform = pose
		turned += step.length()
		if _close_item == null:
			item.safe_pose = pose
	if turned > 0.0:
		dish_rotated.emit(item.node as DishBody, turned)

func _close_position(item: HandItem) -> Vector3:
	var position: Vector3 = close_anchor.position
	position.z = -item.close_distance
	return position

func _dish_pose_is_safe(item: HandItem, pose: Transform3D, margin: float = SURFACE_GAP) -> bool:
	var facing: AABB = camera.global_transform.affine_inverse() * pose * item.bounds
	if -facing.end.z < camera.near + 0.015:
		return false
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = item.clearance_shape
	query.transform = pose * Transform3D(Basis.IDENTITY, item.bounds.get_center())
	query.collision_mask = MeshSurfaceCollision.QUERY_MASK
	query.exclude = targeting.excluded_bodies if _close_item != null else [(item.node as CollisionObject3D).get_rid()]
	query.margin = margin
	return camera.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()

func _adjust_close_distance(amount: float) -> void:
	if _close_item == null or game_input.hand_mode != GameInput.HandMode.CLOSE_UP:
		return
	_using = false
	_stop_contact()
	_position_idle_tool()
	var item: HandItem = _close_item
	var dish := item.node as DishBody
	var distance: float = clampf(item.close_distance + amount, dish.close_min_distance, dish.close_max_distance)
	var position: Vector3 = close_anchor.position
	position.z = -distance
	var pose: Transform3D = camera.global_transform * Transform3D(item.rotation, position)
	if not _dish_pose_is_safe(item, pose) or not _transition_path_is_clear(item, pose):
		message_requested.emit("调整距离的空间不足")
		return
	item.close_distance = distance
	item.node.global_transform = pose

func _on_mode_changed() -> void:
	if game_input.interface_open:
		_using = false
		_wetting = false
		_rotating = false
		_stop_contact()
		# Keep the current visual pose (and its hose) while scene physics is frozen.

func _update_close(delta: float) -> void:
	contact_assisted = false
	if _rotating or _rotation_axis != 0.0 or game_input.interface_open:
		_stop_contact()
		_position_idle_tool()
		return
	var tool: CleaningTool = held_tool()
	var from: Vector3 = camera.project_ray_origin(_cursor)
	# Keep all real foreground occluders, while allowing this held dish and
	# excluding the held tool. Future washing consumes this same contact hit.
	var exclusions: Array[RID] = targeting.excluded_bodies.duplicate()
	exclusions.erase((_close_item.node as CollisionObject3D).get_rid())
	var query := PhysicsRayQueryParameters3D.create(from, from + camera.project_ray_normal(_cursor) * 1.5, MeshSurfaceCollision.QUERY_MASK, exclusions)
	query.hit_back_faces = false
	var space: PhysicsDirectSpaceState3D = camera.get_world_3d().direct_space_state
	var hit: Dictionary = space.intersect_ray(query)
	var end: Vector3 = query.to
	# Distance/rotation changes can put the cursor on Jolt triangle seams.
	for offset: Vector3 in [camera.global_basis.x * 0.0001, camera.global_basis.x * -0.0001, camera.global_basis.y * 0.0001, camera.global_basis.y * -0.0001]:
		query.from = from + offset
		query.to = end + offset
		var sample: Dictionary = space.intersect_ray(query)
		if not sample.is_empty() and (hit.is_empty() or from.distance_squared_to(sample.position) < from.distance_squared_to(hit.position)):
			hit = sample
	var valid: bool = hit.get("collider") == _close_item.node
	if valid and _using and tool.tool_kind == ToolState.Tool.SPONGE:
		var assisted: Dictionary = _sponge_surface_hit(hit, from, exclusions)
		contact_assisted = (assisted.position as Vector3).distance_to(hit.position) > 0.00001
		hit = assisted
	var target: GameInput.Target = GameInput.Target.DISH if valid else GameInput.Target.NONE
	if not valid and _using and tool.tool_kind == ToolState.Tool.SPONGE:
		message_requested.emit("请对准餐具表面的污渍")
	if game_input.target != target:
		game_input.set_context(GameInput.HandMode.CLOSE_UP, target, tool.tool_kind)
	if not valid or not _using:
		_stop_contact()
		_position_idle_tool()
		return
	# Mouse packets may span several physics ticks. Charge only on a fresh
	# movement, with a short cap so stationary time cannot accumulate credit.
	_stroke_interval = minf(_stroke_interval + delta, MAX_SCRUB_INTERVAL)
	contact_point = hit.position
	contact_normal = hit.normal
	contact_dish = _close_item.node as DishBody
	contact_active = _using and (tool.tool_kind == ToolState.Tool.SPRAYER or _stroke_distance > 0.0)
	if contact_active and tool.tool_kind == ToolState.Tool.SPONGE:
		sponge_scrub_delta = _stroke_interval
		_stroke_interval = 0.0
	_stroke_distance = 0.0
	var pose: Transform3D = _surface_tool_pose(tool, contact_point, contact_normal, contact_dish)
	if tool.tool_kind == ToolState.Tool.SPRAYER and tools != null and tools.solve_hose(pose).is_empty():
		_stop_contact()
		_position_idle_tool()
		return
	tool.global_transform = pose
	_set_compression(contact_active)
	contact_changed.emit()

func _sponge_surface_hit(center: Dictionary, from: Vector3, exclusions: Array[RID]) -> Dictionary:
	var dish := center.collider as DishBody
	if dish.get_stain_region(center.position, center.normal) != null:
		return center
	# Only assist after the central ray reached this dish. Every footprint sample
	# must independently reach the same first visible surface, never through a wall.
	var normal: Vector3 = center.normal
	var tangent: Vector3 = camera.global_basis.x.slide(normal).normalized()
	if tangent.length_squared() < 0.01:
		tangent = camera.global_basis.y.slide(normal).normalized()
	var bitangent: Vector3 = normal.cross(tangent).normalized()
	var best: Dictionary = center
	var nearest: float = SPONGE_AIM_RADIUS + 0.0001
	var query := PhysicsRayQueryParameters3D.create(from, from, MeshSurfaceCollision.QUERY_MASK, exclusions)
	query.hit_back_faces = false
	var space: PhysicsDirectSpaceState3D = camera.get_world_3d().direct_space_state
	for index in 12:
		var radius: float = SPONGE_AIM_RADIUS * (0.5 if index < 4 else 1.0)
		var angle: float = TAU * (float(index) / 4.0 if index < 4 else float(index - 4) / 8.0)
		var point: Vector3 = (center.position as Vector3) + (tangent * cos(angle) + bitangent * sin(angle)) * radius
		query.to = from + (point - from).normalized() * 1.5
		var sample: Dictionary = space.intersect_ray(query)
		if sample.get("collider") != dish or (sample.normal as Vector3).dot(normal) < 0.85:
			continue
		var distance: float = (sample.position as Vector3).distance_to(center.position)
		if distance < nearest and dish.get_stain_region(sample.position, sample.normal) != null:
			best = sample
			nearest = distance
	return best

func _surface_tool_pose(tool: CleaningTool, point: Vector3, normal: Vector3, dish: DishBody = null) -> Transform3D:
	var offset: Vector3 = normal * 0.001
	if tool.tool_kind == ToolState.Tool.SPRAYER:
		var side: float = -1.0 if hands[0] != null and hands[0].node == tool else 1.0
		offset = normal * 0.12 + camera.global_basis.x.slide(normal) * side * 0.12 + camera.global_basis.y.slide(normal) * 0.04
		if water != null and dish != null:
			var view_direction: Vector3 = (camera.global_position - point).normalized()
			var side_offset: Vector3 = camera.global_basis.x * side * 0.07 + camera.global_basis.y * 0.025
			for candidate: Vector3 in [offset, normal * 0.23 + side_offset, view_direction * 0.23 + side_offset, normal * 0.2 + side_offset * 0.55, normal * 0.2, view_direction * 0.2, view_direction * 0.26]:
				var pose: Transform3D = _tool_pose_from_offset(point, candidate)
				if water.can_reach_surface(pose, dish, point) and _sprayer_pose_is_clear(tool, pose) and (tools == null or not tools.solve_hose(pose).is_empty()):
					return pose
	return _tool_pose_from_offset(point, offset)

func _sprayer_pose_is_clear(tool: CleaningTool, pose: Transform3D) -> bool:
	var item: HandItem = hands[0] if hands[0] != null and hands[0].node == tool else hands[1]
	var view_bounds: AABB = (camera.global_transform.affine_inverse() * pose) * item.bounds
	if view_bounds.end.z > -camera.near - SURFACE_GAP:
		return false
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = item.clearance_shape
	query.transform = pose * Transform3D(Basis.IDENTITY, item.bounds.get_center())
	query.collision_mask = MeshSurfaceCollision.QUERY_MASK
	query.exclude = [tool.get_rid()]
	query.margin = SURFACE_GAP
	return camera.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()

func _tool_pose_from_offset(point: Vector3, offset: Vector3) -> Transform3D:
	var y: Vector3 = offset.normalized()
	var x: Vector3 = camera.global_basis.x.slide(y).normalized()
	if x.length_squared() < 0.01:
		x = camera.global_basis.y.slide(y).normalized()
	return Transform3D(Basis(x, y, x.cross(y).normalized()), point + offset)

func _set_compression(active: bool) -> void:
	var tool: CleaningTool = held_tool()
	if tool != null and tool.tool_kind == ToolState.Tool.SPONGE:
		var foam := tool.find_child("Sponge_Foam", true, false) as MeshInstance3D
		foam.set_blend_shape_value(0, 0.65 if active else 0.0)

func _stop_contact() -> void:
	var was_active: bool = contact_active
	contact_active = false
	wetting_contact_active = false
	contact_dish = null
	contact_assisted = false
	_stroke_distance = 0.0
	_stroke_interval = 0.0
	sponge_scrub_delta = 0.0
	_set_compression(false)
	if was_active:
		contact_changed.emit()

func _position_idle_tool(carry_pose: bool = false) -> void:
	for side in 2:
		var item: HandItem = hands[side]
		if item != null and item.node is CleaningTool:
			if _close_item != null and not carry_pose:
				_position_free_tool(item)
			else:
				_solve_pose(item, side)
				item.node.global_transform = item.safe_pose

func _position_free_tool(item: HandItem) -> void:
	# A camera-facing plane keeps idle movement independent of the dish surface.
	var facing: Basis = item.rotation if (item.node as CleaningTool).tool_kind == ToolState.Tool.SPRAYER else Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN)
	var bounds: AABB = Transform3D(facing, Vector3.ZERO) * item.bounds
	var depth: float = maxf(FREE_TOOL_DEPTH, camera.near + bounds.end.z + 0.015)
	var viewport_size: Vector2 = camera.get_viewport().get_visible_rect().size
	var nearest_depth: float = depth - bounds.end.z
	var bottom_left: Vector3 = camera.to_local(camera.project_position(Vector2(0, viewport_size.y), nearest_depth))
	var top_right: Vector3 = camera.to_local(camera.project_position(Vector2(viewport_size.x, 0), nearest_depth))
	var point: Vector3 = camera.to_local(camera.project_position(_cursor, depth))
	point.x = clampf(point.x, bottom_left.x - bounds.position.x + SURFACE_GAP, top_right.x - bounds.end.x - SURFACE_GAP)
	point.y = clampf(point.y, bottom_left.y - bounds.position.y + SURFACE_GAP, top_right.y - bounds.end.y - SURFACE_GAP)
	item.node.global_transform = camera.global_transform * Transform3D(facing, point)
	if (item.node as CleaningTool).tool_kind == ToolState.Tool.SPRAYER and tools != null:
		item.node.global_transform = tools.limit_pose(item.node.global_transform)

func _return_tool() -> void:
	if game_input.hand_mode != GameInput.HandMode.CARRYING:
		return
	var tool: CleaningTool = held_tool()
	if tool == null:
		return
	if not tool.can_return(camera.global_position, targeting.excluded_bodies):
		message_requested.emit("请靠近并看得到工具原位再归回")
		return
	for side in 2:
		if hands[side] != null and hands[side].node == tool:
			hands[side] = null
	tool.reparent(tool.home_parent)
	tool.global_transform = tool.home_pose
	_sync_inventory()
	item_returned.emit(tool)
