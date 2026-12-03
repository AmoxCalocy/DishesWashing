extends Node3D
## Original-surface footprints; visuals read authoritative state, never write it.

const STAIN_SHADER: Shader = preload("res://Shaders/dish_stain.gdshader")
const FOAM_SHADER: Shader = preload("res://Shaders/dish_foam.gdshader")
const SURFACE_OFFSET: float = 0.00008
const SURFACE_TOLERANCE: float = 0.0003

var config: DishConfig
var patches: Dictionary[StringName, MeshInstance3D] = {}
var foam_patches: Dictionary[StringName, MeshInstance3D] = {}
var surface_faces: Dictionary[StringName, PackedVector3Array] = {}
var _source_faces: PackedVector3Array
var _source_normals: PackedVector3Array
var _source_meshes: Array[StringName] = []
var _dish_states: Dictionary[StringName, DishState] = {}
var _shown_amounts: Dictionary[StringName, float] = {}
var _shown_foam: Dictionary[StringName, float] = {}

func bind_states(states: Dictionary[StringName, DishState]) -> void:
	_dish_states = states
	_refresh_amounts()

func _physics_process(_delta: float) -> void:
	_refresh_amounts()

func _refresh_amounts() -> void:
	var dish := get_parent() as DishBody
	var state: DishState = _dish_states.get(dish.instance_id)
	if state != null and (state.instance_id != dish.instance_id or state.dish_type != dish.dish_type):
		state = null
	for region: StainRegionConfig in config.stain_regions:
		var amount: float = 1.0
		var foam: float = 0.0
		var progress: StainRegionState = state.stain_regions.get(region.region_id) if state != null else null
		if progress != null and progress.region_id == region.region_id and progress.stain_type == region.stain_type:
			amount = clampf(progress.remaining_amount / progress.initial_amount, 0.0, 1.0) if progress.initial_amount > 0.0 else 0.0
			foam = progress.get_foam_fraction()
		if _shown_amounts.get(region.region_id, -1.0) != amount:
			(patches[region.region_id].material_override as ShaderMaterial).set_shader_parameter("remaining_fraction", amount)
			_shown_amounts[region.region_id] = amount
		if _shown_foam.get(region.region_id, -1.0) != foam:
			var patch: MeshInstance3D = foam_patches[region.region_id]
			(patch.material_override as ShaderMaterial).set_shader_parameter("foam_fraction", foam)
			patch.visible = foam > 0.0
			_shown_foam[region.region_id] = foam

func _ready() -> void:
	process_physics_priority = 4
	_read_model(get_parent().get_node("Model") as Node3D)
	for region: StainRegionConfig in config.stain_regions:
		assert(not region.region_id.is_empty() and not region.surface_id.is_empty() and not region.surface_mesh.is_empty() and region.surface_normal.length_squared() > 0.0 and region.surface_radius.x > 0.0 and region.surface_radius.y > 0.0, "A production stain needs an ID, source surface and positive dimensions.")
		assert(not patches.has(region.region_id), "Stain region IDs must be unique on a dish.")
		_build_patch(region)
	_source_faces.clear()
	_source_normals.clear()
	_source_meshes.clear()

func _read_model(model: Node3D) -> void:
	for source: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var pose: Transform3D = global_transform.affine_inverse() * source.global_transform
		var normal_basis: Basis = pose.basis.inverse().transposed()
		for surface in source.mesh.get_surface_count():
			var arrays: Array = source.mesh.surface_get_arrays(surface)
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			for corner in indices.size() if not indices.is_empty() else vertices.size():
				if corner % 3 == 0:
					_source_meshes.append(source.name)
				var index: int = indices[corner] if not indices.is_empty() else corner
				_source_faces.append(pose * vertices[index])
				_source_normals.append((normal_basis * normals[index]).normalized())

func _build_patch(region: StainRegionConfig) -> void:
	var normal: Vector3 = region.surface_normal.normalized()
	var u: Vector3 = Vector3.RIGHT.slide(normal).normalized()
	if u.length_squared() < 0.5:
		u = Vector3.FORWARD.slide(normal).normalized()
	var v: Vector3 = normal.cross(u)
	u /= region.surface_radius.x
	v /= region.surface_radius.y
	var seed_value: float = float(absi(region.region_id.hash()) % 1000) * 0.01
	var boundary := PackedVector2Array()
	for index in 16:
		var angle: float = TAU * float(index) / 16.0
		var radius: float = 0.94 + 0.02 * sin(angle * 3.0 + seed_value) + 0.014 * sin(angle * 5.0 - seed_value)
		boundary.append(Vector2(cos(angle), sin(angle)) * radius)
	var faces := PackedVector3Array()
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	for triangle in _source_meshes.size():
		if _source_meshes[triangle] != region.surface_mesh:
			continue
		var index: int = triangle * 3
		var a: Vector3 = _source_faces[index]
		var b: Vector3 = _source_faces[index + 1]
		var c: Vector3 = _source_faces[index + 2]
		var na: Vector3 = _source_normals[index]
		var nb: Vector3 = _source_normals[index + 1]
		var nc: Vector3 = _source_normals[index + 2]
		if ((na + nb + nc) / 3.0).dot(normal) < 0.65:
			continue
		var box := AABB(Vector3.ZERO, Vector3.ZERO)
		var first: bool = true
		for point: Vector3 in [a, b, c]:
			var delta: Vector3 = point - region.surface_position
			var projected := Vector3(delta.dot(u), delta.dot(v), delta.dot(normal))
			box = AABB(projected, Vector3.ZERO) if first else box.expand(projected)
			first = false
		if box.position.x > 1.0 or box.end.x < -1.0 or box.position.y > 1.0 or box.end.y < -1.0 or box.position.z > 0.004 or box.end.z < -0.004:
			continue
		var polygon := PackedVector3Array([a, b, c])
		# Clip depth as well as footprint: the opposite cup wall is never painted.
		polygon = _clip(polygon, normal, region.surface_position.dot(normal) + 0.004)
		polygon = _clip(polygon, -normal, -region.surface_position.dot(normal) + 0.004)
		for edge in boundary.size():
			var start: Vector2 = boundary[edge]
			var along: Vector2 = boundary[(edge + 1) % boundary.size()] - start
			var outward := Vector2(along.y, -along.x)
			var plane: Vector3 = u * outward.x + v * outward.y
			polygon = _clip(polygon, plane, region.surface_position.dot(plane) + start.dot(outward))
			if polygon.size() < 3:
				break
		for fan in range(1, polygon.size() - 1):
			if (polygon[fan] - polygon[0]).cross(polygon[fan + 1] - polygon[0]).length_squared() < 1e-22:
				continue
			for point: Vector3 in [polygon[0], polygon[fan], polygon[fan + 1]]:
				var weights: Vector3 = _barycentric(point, a, b, c)
				var vertex_normal: Vector3 = (na * weights.x + nb * weights.y + nc * weights.z).normalized()
				faces.append(point)
				vertices.append(point + vertex_normal * SURFACE_OFFSET)
				normals.append(vertex_normal)
				var delta: Vector3 = point - region.surface_position
				uvs.append(Vector2(delta.dot(u), delta.dot(v)))
	assert(not faces.is_empty(), "A stain must cover original visible triangles: " + str(region.region_id))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var material := ShaderMaterial.new()
	material.shader = STAIN_SHADER
	material.set_shader_parameter("stain_kind", region.stain_type)
	material.set_shader_parameter("pattern_seed", seed_value)
	var patch := MeshInstance3D.new()
	patch.name = region.region_id
	patch.mesh = mesh
	patch.material_override = material
	patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(patch)
	patches[region.region_id] = patch
	surface_faces[region.region_id] = faces
	# Reuse this exact clipped surface; the shader lifts foam another 0.1 mm.
	var foam_material := ShaderMaterial.new()
	foam_material.shader = FOAM_SHADER
	foam_material.render_priority = 1
	foam_material.set_shader_parameter("pattern_seed", seed_value)
	var foam_patch := MeshInstance3D.new()
	foam_patch.name = str(region.region_id) + "_Foam"
	foam_patch.mesh = mesh
	foam_patch.material_override = foam_material
	foam_patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	foam_patch.visible = false
	add_child(foam_patch)
	foam_patches[region.region_id] = foam_patch

func _clip(points: PackedVector3Array, normal: Vector3, limit: float) -> PackedVector3Array:
	var result := PackedVector3Array()
	if points.is_empty():
		return result
	var previous: Vector3 = points[-1]
	var before: float = previous.dot(normal) - limit
	for point in points:
		var after: float = point.dot(normal) - limit
		if (before <= 0.0) != (after <= 0.0):
			result.append(previous.lerp(point, before / (before - after)))
		if after <= 0.0:
			result.append(point)
		previous = point
		before = after
	return result

func _barycentric(point: Vector3, a: Vector3, b: Vector3, c: Vector3) -> Vector3:
	var ab: Vector3 = b - a
	var ac: Vector3 = c - a
	var ap: Vector3 = point - a
	var denominator: float = ab.dot(ab) * ac.dot(ac) - ab.dot(ac) * ab.dot(ac)
	if absf(denominator) < 1e-24:
		return Vector3(-1, -1, -1)
	var y: float = (ac.dot(ac) * ap.dot(ab) - ab.dot(ac) * ap.dot(ac)) / denominator
	var z: float = (ab.dot(ab) * ap.dot(ac) - ab.dot(ac) * ap.dot(ab)) / denominator
	return Vector3(1.0 - y - z, y, z)

## Call only with a first real dish-surface hit. Never cast through it for a stain.
func get_region_at(world_point: Vector3, world_normal: Vector3) -> StainRegionConfig:
	var point: Vector3 = to_local(world_point)
	var normal: Vector3 = (global_basis.transposed() * world_normal).normalized()
	for region: StainRegionConfig in config.stain_regions:
		if normal.dot(region.surface_normal.normalized()) < 0.65:
			continue
		var faces: PackedVector3Array = surface_faces[region.region_id]
		for index in range(0, faces.size(), 3):
			var a: Vector3 = faces[index]
			var b: Vector3 = faces[index + 1]
			var c: Vector3 = faces[index + 2]
			var plane: Vector3 = (b - a).cross(c - a).normalized()
			if absf((point - a).dot(plane)) > SURFACE_TOLERANCE:
				continue
			var weights: Vector3 = _barycentric(point, a, b, c)
			if weights.x >= -0.0001 and weights.y >= -0.0001 and weights.z >= -0.0001:
				return region
	return null
