extends Node3D
## Wrap existing visuals after environment collision assembly, before targeting starts.

@export var kitchen_path: NodePath
const SoapBottle = preload("res://Scripts/Tools/soap_bottle.gd")
const MAX_HOSE_LENGTH: float = 2.0
const HOSE_RADIUS: float = 0.0045
var sprayer: CleaningTool
var soap_bottle: SoapBottle
var hose: MeshInstance3D
var hose_shape: CollisionShape3D
var hose_exit: Node3D
var hose_links: Array[MeshInstance3D] = []
var hose_points: PackedVector3Array
var hose_clear: bool = true
var hose_length: float = 0.0
var _coupling_pose: Transform3D
var _hose_probe: SphereShape3D

func _ready() -> void:
	process_physics_priority = 1
	var kitchen: Node = get_node(kitchen_path)
	var bottle := kitchen.get_node("Models/SoapDispenser") as Node3D
	bottle.get_node("SurfaceCollision").free()
	soap_bottle = SoapBottle.new()
	soap_bottle.name = "SoapBottle"
	soap_bottle.home_parent = bottle.get_parent() as Node3D
	soap_bottle.home_pose = bottle.global_transform
	soap_bottle.collision_layer = MeshSurfaceCollision.TOOL_LAYER
	soap_bottle.collision_mask = 0
	soap_bottle.home_parent.add_child(soap_bottle)
	soap_bottle.global_transform = soap_bottle.home_pose
	bottle.reparent(soap_bottle)
	MeshSurfaceCollision.add_shapes(soap_bottle, bottle)
	soap_bottle.configure_pump()
	var sponge := kitchen.get_node("Models/Sponge") as Node3D
	sponge.get_node("SurfaceCollision").free()
	_wrap(sponge, ToolState.Tool.SPONGE, "海绵")
	var faucet := kitchen.get_node("Models/Faucet") as Node3D
	var head := faucet.find_child("Spray_Head", true, false) as Node3D
	var occluder := faucet.get_node("SurfaceCollision") as StaticBody3D
	for mesh in head.find_children("*", "MeshInstance3D", true, false):
		occluder.get_node(str(mesh.name) + "Surface").free()
	sprayer = _wrap(head, ToolState.Tool.SPRAYER, "喷头")
	hose = faucet.find_child("Pullout_Hose", true, false) as MeshInstance3D
	hose_shape = occluder.get_node("Pullout_HoseSurface") as CollisionShape3D
	hose_exit = faucet.find_child("Hose_Exit", true, false) as Node3D
	_coupling_pose = sprayer.global_transform.affine_inverse() * (sprayer.find_child("Hose_Attach", true, false) as Node3D).global_transform
	_hose_probe = SphereShape3D.new()
	_hose_probe.radius = HOSE_RADIUS + 0.002
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.04, 0.05, 0.04)
	material.roughness = 0.8
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = HOSE_RADIUS
	cylinder.bottom_radius = HOSE_RADIUS
	cylinder.height = 1.0
	cylinder.radial_segments = 8
	cylinder.material = material
	for index in 16:
		var link := MeshInstance3D.new()
		link.name = "HoseLink%02d" % index
		link.mesh = cylinder
		link.visible = false
		add_child(link)
		hose_links.append(link)

func _wrap(visual: Node3D, kind: ToolState.Tool, label: String) -> CleaningTool:
	var parent := visual.get_parent() as Node3D
	var pose: Transform3D = visual.global_transform
	var tool := CleaningTool.new()
	tool.name = "SpongeTool" if kind == ToolState.Tool.SPONGE else "SprayerTool"
	tool.tool_kind = kind
	tool.display_name = label
	tool.home_parent = parent
	tool.home_pose = pose
	tool.collision_layer = MeshSurfaceCollision.TOOL_LAYER
	tool.collision_mask = 0
	parent.add_child(tool)
	tool.global_transform = pose
	visual.reparent(tool)
	MeshSurfaceCollision.add_shapes(tool, visual)
	return tool

func _physics_process(_delta: float) -> void:
	_update_hose()

func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED and is_node_ready():
		# Input can move the head after the last physics tick. Freeze a connected
		# hose at that same pose instead of keeping its previous-frame endpoint.
		_update_hose()

func _update_hose() -> void:
	var pulled: bool = sprayer.get_parent() != sprayer.home_parent
	hose.visible = not pulled
	hose_shape.disabled = pulled
	for link in hose_links:
		link.visible = pulled
	if not pulled:
		hose_clear = true
		hose_length = 0.0
		return
	hose_points = solve_hose(sprayer.global_transform)
	hose_clear = not hose_points.is_empty()
	if not hose_clear:
		# Unsupported poses cannot supply water. Keep a connected, finite visual
		# while the player adjusts; this is not full environment hose simulation.
		hose_points = _curve(sprayer.global_transform, Vector3.ZERO)
	hose_length = _length(hose_points)
	for index in hose_links.size():
		var a: Vector3 = hose_points[index]
		var b: Vector3 = hose_points[index + 1]
		var link: MeshInstance3D = hose_links[index]
		var facing := Basis(Quaternion(Vector3.UP, (b - a).normalized()))
		facing.y *= a.distance_to(b)
		link.global_transform = Transform3D(facing, a.lerp(b, 0.5))

func limit_pose(pose: Transform3D) -> Transform3D:
	if _length(_curve(pose, Vector3.ZERO)) <= MAX_HOSE_LENGTH:
		return pose
	var start: Vector3 = hose_exit.global_position
	var toward: Vector3 = pose * _coupling_pose.origin - start
	var low: float = 0.0
	var high: float = 1.0
	var attachment: Vector3 = pose.basis * _coupling_pose.origin
	for iteration in 12:
		var fraction: float = (low + high) * 0.5
		pose.origin = start + toward * fraction - attachment
		if _length(_curve(pose, Vector3.ZERO)) <= MAX_HOSE_LENGTH:
			low = fraction
		else:
			high = fraction
	pose.origin = start + toward * low - attachment
	return pose

func solve_hose(pose: Transform3D) -> PackedVector3Array:
	for offset: Vector3 in [Vector3.ZERO, Vector3.LEFT * 0.16, Vector3.RIGHT * 0.16, Vector3.BACK * 0.16, Vector3.FORWARD * 0.16, Vector3.UP * 0.16, Vector3.LEFT * 0.4, Vector3.RIGHT * 0.4, Vector3.BACK * 0.4, Vector3.FORWARD * 0.4, Vector3.UP * 0.4]:
		var points: PackedVector3Array = _curve(pose, offset)
		if _length(points) <= MAX_HOSE_LENGTH and _clears_dishes(points):
			return points
	return PackedVector3Array()

func _curve(pose: Transform3D, offset: Vector3) -> PackedVector3Array:
	var start: Vector3 = hose_exit.global_position
	var end: Vector3 = pose * _coupling_pose.origin
	var first_control: Vector3 = start + Vector3.DOWN * 0.23 + offset
	var last_control: Vector3 = end + pose.basis.y.normalized() * 0.12 + offset
	var points := PackedVector3Array()
	for index in range(hose_links.size() + 1):
		points.append(start.bezier_interpolate(first_control, last_control, end, float(index) / hose_links.size()))
	return points

func _length(points: PackedVector3Array) -> float:
	var total: float = 0.0
	for index in range(1, points.size()):
		total += points[index - 1].distance_to(points[index])
	return total

func _clears_dishes(points: PackedVector3Array) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _hose_probe
	query.collision_mask = MeshSurfaceCollision.DISH_LAYER
	query.margin = 0.0
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	for index in range(1, points.size()):
		query.transform = Transform3D(Basis.IDENTITY, points[index - 1])
		if not space.intersect_shape(query, 1).is_empty():
			return false
		query.motion = points[index] - points[index - 1]
		if space.cast_motion(query)[0] < 1.0:
			return false
	return true
