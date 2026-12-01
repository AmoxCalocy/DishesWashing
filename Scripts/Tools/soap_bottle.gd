extends StaticBody3D
## The original bottle is an exclusive pickup, separate from cleaning tools.

var display_name: String = "洗洁精泵瓶"
var home_parent: Node3D
var home_pose: Transform3D
var animation: AnimationPlayer
var pump: Node3D
var nozzle: Node3D
var rest_nozzle_pose: Transform3D
var _pump_rest: Transform3D
var _surfaces: Dictionary[MeshInstance3D, CollisionShape3D] = {}

func configure_pump() -> void:
	animation = find_child("AnimationPlayer", true, false) as AnimationPlayer
	pump = find_child("Pump_Actuator", true, false) as Node3D
	nozzle = find_child("Soap_Nozzle_Point", true, false) as Node3D
	_pump_rest = pump.transform
	rest_nozzle_pose = global_transform.affine_inverse() * nozzle.global_transform
	animation.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	for mesh: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		_surfaces[mesh] = get_node(str(mesh.name) + "Surface") as CollisionShape3D

func sync_pump_surfaces() -> void:
	for mesh: MeshInstance3D in _surfaces:
		var pose: Transform3D = global_transform.affine_inverse() * mesh.global_transform
		pose.basis = pose.basis.scaled(Vector3.ONE / MeshSurfaceCollision.SHAPE_COORDINATE_SCALE)
		_surfaces[mesh].transform = pose

func reset_pump() -> void:
	animation.stop()
	pump.transform = _pump_rest
	sync_pump_surfaces()

func home_point() -> Vector3:
	return home_pose * Vector3(0, 0.12, 0)

func can_return(camera: Camera3D, exclusions: Array[RID]) -> bool:
	var point: Vector3 = home_point()
	if camera.global_position.distance_to(point) > 1.5 or not camera.is_position_in_frustum(point):
		return false
	var query := PhysicsRayQueryParameters3D.create(camera.global_position, point, MeshSurfaceCollision.QUERY_MASK, exclusions)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	return hit.is_empty()
