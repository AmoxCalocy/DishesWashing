class_name FaucetSwitch
extends StaticBody3D
## Owns the original handle, moving query surfaces and shared water switch state.

signal state_changed

const CLOSED_ANGLE: float = 10.0
const OPEN_ANGLE: float = 45.0
const SWITCH_SECONDS: float = 0.18

@export var faucet_path: NodePath
@export var input_path: NodePath
@export var targeting_path: NodePath

var state: ToolState = ToolState.new()
var handle: Node3D
var pivot: Node3D
var _surfaces: Dictionary[MeshInstance3D, CollisionShape3D] = {}
var _motion: Tween
var _angle: float = CLOSED_ANGLE:
	set(value):
		_angle = value
		pivot.rotation_degrees.x = value
		for mesh: MeshInstance3D in _surfaces:
			var pose: Transform3D = global_transform.affine_inverse() * mesh.global_transform
			pose.basis = pose.basis.scaled(Vector3.ONE / MeshSurfaceCollision.SHAPE_COORDINATE_SCALE)
			_surfaces[mesh].transform = pose

@onready var game_input: GameInput = get_node(input_path) as GameInput
@onready var targeting: DishTargeting = get_node(targeting_path) as DishTargeting

func _ready() -> void:
	var faucet := get_node(faucet_path) as Node3D
	handle = faucet.find_child("Handle_Assembly", true, false) as Node3D
	pivot = handle.find_child("Handle_Pivot", true, false) as Node3D
	var old_body := faucet.get_node("SurfaceCollision") as StaticBody3D
	for mesh: MeshInstance3D in handle.find_children("*", "MeshInstance3D", true, false):
		old_body.get_node(str(mesh.name) + "Surface").free()
	handle.reparent(self)
	collision_layer = MeshSurfaceCollision.ENVIRONMENT_LAYER
	collision_mask = 0
	MeshSurfaceCollision.add_shapes(self, handle)
	for mesh: MeshInstance3D in handle.find_children("*", "MeshInstance3D", true, false):
		_surfaces[mesh] = get_node(str(mesh.name) + "Surface") as CollisionShape3D
	_angle = CLOSED_ANGLE
	game_input.command_requested.connect(_on_command_requested)

func get_interaction_text() -> String:
	return "水龙头 · E 关闭" if state.faucet_is_on else "水龙头 · E 开启"

func _on_command_requested(command: StringName, pressed: bool) -> void:
	if command != &"toggle_faucet" or not pressed or game_input.interface_open:
		return
	if game_input.hand_mode not in [GameInput.HandMode.EMPTY, GameInput.HandMode.CARRYING]:
		return
	# Intent context may be one physics tick old. Authorize against the first
	# actual surface now, including range, held exclusions and foreground objects.
	if targeting.query_surface().get("collider") != self:
		return
	state.faucet_is_on = not state.faucet_is_on
	if _motion != null and _motion.is_valid():
		_motion.kill()
	_motion = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_motion.tween_property(self, "_angle", OPEN_ANGLE if state.faucet_is_on else CLOSED_ANGLE, SWITCH_SECONDS)
	state_changed.emit()
