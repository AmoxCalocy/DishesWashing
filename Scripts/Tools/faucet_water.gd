class_name FaucetWater
extends Node3D
## Fixed and held water reuse one original nozzle, mesh pair and faucet state.

enum FlowMode { NONE, DOCKED, HELD }

const WATER_SHADER: Shader = preload("res://Shaders/faucet_water.gdshader")
const WorldTools = preload("res://Scripts/Tools/world_cleaning_tools.gd")
const MAX_LENGTH: float = 1.5

@export var faucet_path: NodePath
@export var tools_path: NodePath
@export var carry_path: NodePath

var sprayer: CleaningTool
var nozzle: Node3D
var stream: MeshInstance3D
var impact: MeshInstance3D
var target_area: Area3D
var contact_shape: ConvexPolygonShape3D
var flowing: bool = false
var flow_mode: FlowMode = FlowMode.NONE
var flow_time: float = 0.0
var stream_start: Vector3
var stream_end: Vector3
var _stream_material: ShaderMaterial
var _impact_material: ShaderMaterial
var _last_reason: StringName
var tools: WorldTools
var _nozzle_pose: Transform3D

@onready var faucet: FaucetSwitch = get_node(faucet_path) as FaucetSwitch
@onready var carry: DishCarry = get_node(carry_path) as DishCarry

func _ready() -> void:
	process_physics_priority = 2
	tools = get_node(tools_path) as WorldTools
	sprayer = tools.sprayer
	nozzle = sprayer.find_child("Spray_Nozzle_Point", true, false) as Node3D
	_nozzle_pose = sprayer.global_transform.affine_inverse() * nozzle.global_transform
	_stream_material = ShaderMaterial.new()
	_stream_material.shader = WATER_SHADER
	var column := CylinderMesh.new()
	column.height = 1.0
	column.bottom_radius = 0.009
	column.top_radius = 0.007
	column.radial_segments = 16
	column.rings = 8
	stream = MeshInstance3D.new()
	stream.name = "Stream"
	stream.mesh = column
	stream.material_override = _stream_material
	stream.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(stream)
	contact_shape = column.create_convex_shape()
	contact_shape.margin = 0.0
	target_area = Area3D.new()
	target_area.name = "WaterTarget"
	target_area.collision_layer = 0
	target_area.collision_mask = 0
	target_area.monitoring = false
	target_area.monitorable = false
	var shape := CollisionShape3D.new()
	shape.shape = contact_shape
	target_area.add_child(shape)
	add_child(target_area)
	_impact_material = ShaderMaterial.new()
	_impact_material.shader = WATER_SHADER
	_impact_material.set_shader_parameter("is_impact", true)
	var splash := PlaneMesh.new()
	splash.size = Vector2(0.09, 0.09)
	impact = MeshInstance3D.new()
	impact.name = "Impact"
	impact.mesh = splash
	impact.material_override = _impact_material
	impact.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(impact)
	faucet.state_changed.connect(_update_flow)
	carry.inventory_changed.connect(_update_flow)
	carry.contact_changed.connect(_update_flow)
	carry.game_input.mode_changed.connect(_update_flow)
	_update_flow()

func is_docked() -> bool:
	return sprayer.get_parent() == sprayer.home_parent and sprayer.global_transform.is_equal_approx(sprayer.home_pose)

func touches_tool(tool: CleaningTool) -> bool:
	# Refresh after the original sponge has moved, so contact uses the same
	# clipped segment that is actually drawn, including its tapered radius.
	_update_flow()
	if flow_mode != FlowMode.DOCKED:
		return false
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	# The rendered column ends exactly on the first recipient face. A pure
	# overlap query need not report zero-depth contact with a concave mesh.
	var ray := PhysicsRayQueryParameters3D.create(stream_start, stream_end + nozzle.global_basis.y.normalized() * 0.0002, MeshSurfaceCollision.QUERY_MASK)
	ray.exclude = [sprayer.get_rid()]
	if space.intersect_ray(ray).get("collider") == tool:
		return true
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = contact_shape
	query.transform = stream.global_transform
	query.collision_mask = MeshSurfaceCollision.TOOL_LAYER
	query.exclude = [sprayer.get_rid()]
	query.margin = 0.0001
	for hit in space.intersect_shape(query):
		if hit.collider == tool:
			return true
	return false

func _physics_process(delta: float) -> void:
	_update_flow()
	if flowing:
		# Shader TIME keeps running through pause. Advance our own clock only in
		# this pausable physics callback, including the impact rings.
		flow_time = fmod(flow_time + delta, TAU)
		_stream_material.set_shader_parameter("flow_time", flow_time)
		_impact_material.set_shader_parameter("flow_time", flow_time)

func _update_flow() -> void:
	# The menu cancels use intentions but freezes the currently visible water.
	# Explicit resume revalidates everything and requires a fresh held press.
	if carry.game_input.interface_open:
		return
	flow_mode = FlowMode.NONE
	var hit: Dictionary = {}
	var reason: StringName
	if faucet.state.faucet_is_on and is_docked():
		flow_mode = FlowMode.DOCKED
	elif carry.held_tool() == sprayer and carry.is_using_tool():
		if not faucet.state.faucet_is_on:
			reason = &"请先开启水龙头"
		elif carry.camera.global_position.distance_to(sprayer.home_pose.origin) > 1.5:
			reason = &"请靠近水槽使用喷头"
		elif carry.contact_active and carry.contact_dish != null:
			tools._update_hose()
			if not tools.hose_clear:
				reason = &"软管受阻或长度不足，请调整位置"
			else:
				hit = _held_hit()
				if hit.is_empty():
					reason = &"喷嘴到餐具的水路被挡住，请调整位置"
				else:
					flow_mode = FlowMode.HELD
	if reason != &"" and reason != _last_reason:
		carry.message_requested.emit(reason)
		_last_reason = reason
	if not carry.is_using_tool() or flow_mode == FlowMode.HELD:
		_last_reason = &""
	flowing = flow_mode != FlowMode.NONE
	stream.visible = flowing
	target_area.collision_layer = MeshSurfaceCollision.WATER_LAYER if flow_mode == FlowMode.DOCKED else 0
	impact.visible = false
	if not flowing:
		return
	stream_start = nozzle.global_position
	var direction: Vector3 = nozzle.global_basis.y.normalized()
	if flow_mode == FlowMode.DOCKED:
		var query := PhysicsRayQueryParameters3D.create(stream_start, stream_start + direction * MAX_LENGTH, MeshSurfaceCollision.QUERY_MASK)
		query.exclude = [sprayer.get_rid()]
		hit = get_world_3d().direct_space_state.intersect_ray(query)
		stream_end = hit.get("position", query.to)
	else:
		stream_end = carry.contact_point
		direction = (stream_end - stream_start).normalized()
	var facing := Basis(Quaternion(Vector3.UP, direction))
	facing.y *= stream_start.distance_to(stream_end)
	stream.global_transform = Transform3D(facing, (stream_start + stream_end) * 0.5)
	target_area.global_transform = stream.global_transform
	if not hit.is_empty():
		var normal: Vector3 = hit.normal
		var facing_impact := Basis(Quaternion(Vector3.UP, normal))
		if flow_mode == FlowMode.HELD:
			facing_impact = facing_impact.scaled(Vector3.ONE * 0.5)
		impact.global_transform = Transform3D(facing_impact, stream_end + normal * 0.001)
		impact.visible = true

func _held_hit() -> Dictionary:
	return _trace_contact(nozzle.global_transform, carry.contact_dish, carry.contact_point)

func can_reach_surface(pose: Transform3D, dish: DishBody, point: Vector3) -> bool:
	return not _trace_contact(pose * _nozzle_pose, dish, point).is_empty()

func _trace_contact(origin: Transform3D, dish: DishBody, point: Vector3) -> Dictionary:
	var from: Vector3 = origin.origin
	var toward: Vector3 = point - from
	if toward.length() < 0.001 or origin.basis.y.normalized().dot(toward.normalized()) < 0.999:
		return {}
	var query := PhysicsRayQueryParameters3D.create(from, point + toward.normalized() * 0.002, MeshSurfaceCollision.QUERY_MASK)
	query.exclude = [sprayer.get_rid()]
	query.hit_back_faces = false
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var nearest: Dictionary = space.intersect_ray(query)
	for offset: Vector3 in [origin.basis.x * 0.0001, origin.basis.x * -0.0001, origin.basis.z * 0.0001, origin.basis.z * -0.0001]:
		query.from = from + offset
		query.to = point + toward.normalized() * 0.002 + offset
		var sample: Dictionary = space.intersect_ray(query)
		if not sample.is_empty() and (nearest.is_empty() or from.distance_squared_to(sample.position) < from.distance_squared_to(nearest.position)):
			nearest = sample
	if nearest.get("collider") != dish or (nearest.position as Vector3).distance_to(point) > 0.002:
		return {}
	return nearest
