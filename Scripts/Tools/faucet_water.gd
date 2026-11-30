class_name FaucetWater
extends Node3D
## Docked water uses the one original nozzle and the existing faucet state.

const WATER_SHADER: Shader = preload("res://Shaders/faucet_water.gdshader")
const MAX_LENGTH: float = 1.5

@export var faucet_path: NodePath
@export var tools_path: NodePath
@export var carry_path: NodePath

var sprayer: CleaningTool
var nozzle: Node3D
var stream: MeshInstance3D
var impact: MeshInstance3D
var flowing: bool = false
var flow_time: float = 0.0
var stream_start: Vector3
var stream_end: Vector3
var _stream_material: ShaderMaterial
var _impact_material: ShaderMaterial

@onready var faucet: FaucetSwitch = get_node(faucet_path) as FaucetSwitch
@onready var carry: DishCarry = get_node(carry_path) as DishCarry

func _ready() -> void:
	sprayer = get_node(tools_path).get("sprayer") as CleaningTool
	nozzle = sprayer.find_child("Spray_Nozzle_Point", true, false) as Node3D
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
	_update_flow()

func is_docked() -> bool:
	return sprayer.get_parent() == sprayer.home_parent and sprayer.global_transform.is_equal_approx(sprayer.home_pose)

func _physics_process(delta: float) -> void:
	_update_flow()
	if flowing:
		# Shader TIME keeps running through pause. Advance our own clock only in
		# this pausable physics callback, including the impact rings.
		flow_time = fmod(flow_time + delta, TAU)
		_stream_material.set_shader_parameter("flow_time", flow_time)
		_impact_material.set_shader_parameter("flow_time", flow_time)

func _update_flow() -> void:
	flowing = faucet.state.faucet_is_on and is_docked()
	stream.visible = flowing
	impact.visible = false
	if not flowing:
		return
	stream_start = nozzle.global_position
	var direction: Vector3 = nozzle.global_basis.y.normalized()
	var query := PhysicsRayQueryParameters3D.create(stream_start, stream_start + direction * MAX_LENGTH, MeshSurfaceCollision.QUERY_MASK)
	query.exclude = [sprayer.get_rid()]
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	stream_end = hit.get("position", query.to)
	var facing := Basis(Quaternion(Vector3.UP, direction))
	facing.y *= stream_start.distance_to(stream_end)
	stream.global_transform = Transform3D(facing, (stream_start + stream_end) * 0.5)
	if not hit.is_empty():
		var normal: Vector3 = hit.normal
		impact.global_transform = Transform3D(Basis(Quaternion(Vector3.UP, normal)), stream_end + normal * 0.001)
		impact.visible = true
