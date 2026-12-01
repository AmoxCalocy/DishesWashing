extends StaticBody3D
## The original bottle is an exclusive pickup, separate from cleaning tools.

var display_name: String = "洗洁精泵瓶"
var home_parent: Node3D
var home_pose: Transform3D

func home_point() -> Vector3:
	return home_pose * Vector3(0, 0.12, 0)

func can_return(camera: Camera3D, exclusions: Array[RID]) -> bool:
	var point: Vector3 = home_point()
	if camera.global_position.distance_to(point) > 1.5 or not camera.is_position_in_frustum(point):
		return false
	var query := PhysicsRayQueryParameters3D.create(camera.global_position, point, MeshSurfaceCollision.QUERY_MASK, exclusions)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	return hit.is_empty()
