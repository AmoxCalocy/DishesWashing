class_name DishTargeting
extends Node
## The first real surface blocks the ray, even when it is not an interactable dish.

signal target_changed(dish: DishBody)
signal slot_changed(slot: KitchenSlot)
signal tool_changed(tool: CleaningTool)
signal faucet_changed(faucet: FaucetSwitch)
signal water_changed(water: FaucetWater)
signal soap_changed(bottle: SoapBottle)
signal board_changed(active: bool)

const SoapBottle = preload("res://Scripts/Tools/soap_bottle.gd")

@export var input_path: NodePath
@export var camera_path: NodePath
@export var slots_path: NodePath
@export_range(0.1, 3.0, 0.1) var interaction_distance: float = 2.0
@onready var game_input: GameInput = get_node(input_path) as GameInput
@onready var camera: Camera3D = get_node(camera_path) as Camera3D
@onready var registry: KitchenSlotRegistry = get_node(slots_path) as KitchenSlotRegistry

var current_dish: DishBody
var current_slot: KitchenSlot
var current_tool: CleaningTool
var current_faucet: FaucetSwitch
var current_water: FaucetWater
var current_soap: SoapBottle
var current_board: bool = false

var excluded_bodies: Array[RID] = []

func _ready() -> void:
	game_input.mode_changed.connect(_on_mode_changed)

func _physics_process(_delta: float) -> void:
	if game_input.hand_mode in [GameInput.HandMode.CLOSE_UP, GameInput.HandMode.TRANSITION]:
		_update_target(null, null, null, false)
		return
	var hit: Dictionary = _query_surface(true)
	var dish := hit.get("collider") as DishBody
	var tool := hit.get("collider") as CleaningTool
	var faucet := hit.get("collider") as FaucetSwitch
	var water: FaucetWater = _water_from_hit(hit)
	var bottle := hit.get("collider") as SoapBottle
	var board: bool = _is_board_hit(hit)
	var slot: KitchenSlot
	if not game_input.interface_open and game_input.hand_mode == GameInput.HandMode.CARRYING and game_input.carrying_dish:
		if dish == null and tool == null and faucet == null and water == null and bottle == null and not board:
			slot = registry.find_placement_slot(camera, hit, excluded_bodies, interaction_distance)
	_update_target(dish, slot, tool, true, faucet, water, bottle, board)

func _is_board_hit(hit: Dictionary) -> bool:
	var collider: Object = hit.get("collider")
	return collider != null and collider.get_meta(&"order_board", false)

func query_order_board() -> bool:
	return _is_board_hit(_query_surface())

func query_soap() -> SoapBottle:
	return _query_surface().get("collider") as SoapBottle

func query_dish() -> DishBody:
	return _query_surface().get("collider") as DishBody

func query_tool() -> CleaningTool:
	return _query_surface().get("collider") as CleaningTool

func query_surface() -> Dictionary:
	return _query_surface()

func query_stain_region() -> StainRegionConfig:
	var hit: Dictionary = _query_surface()
	var dish := hit.get("collider") as DishBody
	return dish.get_stain_region(hit.position, hit.normal) if dish != null else null

func query_water() -> Dictionary:
	var hit: Dictionary = _query_surface(true)
	return hit if _water_from_hit(hit) != null else {}

func _water_from_hit(hit: Dictionary) -> FaucetWater:
	var area := hit.get("collider") as Area3D
	var water := area.get_parent() as FaucetWater if area != null else null
	return water if water != null and water.flowing else null

func query_placement_slot() -> KitchenSlot:
	if game_input.interface_open or game_input.hand_mode != GameInput.HandMode.CARRYING or not game_input.carrying_dish:
		return null
	return registry.find_placement_slot(camera, _query_surface(), excluded_bodies, interaction_distance)

func _query_surface(include_water: bool = false) -> Dictionary:
	if game_input.interface_open or game_input.hand_mode not in [GameInput.HandMode.EMPTY, GameInput.HandMode.CARRYING, GameInput.HandMode.SOAP_BOTTLE]:
		return {}
	var center: Vector2 = camera.get_viewport().get_visible_rect().size * 0.5
	var origin: Vector3 = camera.project_ray_origin(center)
	var end: Vector3 = origin + camera.project_ray_normal(center) * interaction_distance
	var query := PhysicsRayQueryParameters3D.create(origin, end, MeshSurfaceCollision.QUERY_MASK)
	if include_water:
		query.collision_mask |= MeshSurfaceCollision.WATER_LAYER
		query.collide_with_areas = true
	query.hit_back_faces = false
	query.exclude = excluded_bodies
	var space: PhysicsDirectSpaceState3D = camera.get_world_3d().direct_space_state
	var nearest: Dictionary = space.intersect_ray(query)
	# Jolt may miss a triangle exactly at a shared centre vertex. A subpixel
	# footprint retains the closest actual surface instead of seeing through it.
	for offset: Vector3 in [camera.global_basis.x * 0.0001, camera.global_basis.x * -0.0001, camera.global_basis.y * 0.0001, camera.global_basis.y * -0.0001]:
		query.from = origin + offset
		query.to = end + offset
		var hit: Dictionary = space.intersect_ray(query)
		if not hit.is_empty() and (nearest.is_empty() or origin.distance_squared_to(hit.position) < origin.distance_squared_to(nearest.position)):
			nearest = hit
	return nearest

func _on_mode_changed() -> void:
	if game_input.hand_mode in [GameInput.HandMode.CLOSE_UP, GameInput.HandMode.TRANSITION]:
		_update_target(null, null, null, false)
		return
	if game_input.interface_open or game_input.hand_mode not in [GameInput.HandMode.EMPTY, GameInput.HandMode.CARRYING, GameInput.HandMode.SOAP_BOTTLE]:
		_update_target(null)

func _update_target(dish: DishBody, slot: KitchenSlot = null, tool: CleaningTool = null, route: bool = true, faucet: FaucetSwitch = null, water: FaucetWater = null, bottle: SoapBottle = null, board: bool = false) -> void:
	var changed: bool = current_dish != dish
	var slot_has_changed: bool = current_slot != slot
	var tool_has_changed: bool = current_tool != tool
	var faucet_has_changed: bool = current_faucet != faucet
	var water_has_changed: bool = current_water != water
	var soap_has_changed: bool = current_soap != bottle
	var board_has_changed: bool = current_board != board
	current_dish = dish
	current_slot = slot
	current_tool = tool
	current_faucet = faucet
	current_water = water
	current_soap = bottle
	current_board = board
	var kind: GameInput.Target = GameInput.Target.DISH if dish != null else GameInput.Target.NONE
	if slot != null:
		kind = GameInput.Target.SLOT
	if tool != null:
		kind = GameInput.Target.CLEANING_TOOL
	if faucet != null:
		kind = GameInput.Target.FAUCET
	if water != null:
		kind = GameInput.Target.WATER_STREAM
	if bottle != null:
		kind = GameInput.Target.SOAP_BOTTLE
	if board:
		kind = GameInput.Target.ORDER_BOARD
	if route and game_input.target != kind:
		game_input.set_context(game_input.hand_mode, kind, game_input.selected_tool)
	if changed:
		target_changed.emit(current_dish)
	if slot_has_changed:
		slot_changed.emit(current_slot)
	if tool_has_changed:
		tool_changed.emit(current_tool)
	if faucet_has_changed:
		faucet_changed.emit(current_faucet)
	if water_has_changed:
		water_changed.emit(current_water)
	if soap_has_changed:
		soap_changed.emit(current_soap)
	if board_has_changed:
		board_changed.emit(current_board)
