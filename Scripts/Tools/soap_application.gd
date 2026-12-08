extends Node3D
## A single original pump stroke grants detergent only after a real nozzle hit.

signal dose_applied(dish: DishBody)

const WorldTools = preload("res://Scripts/Tools/world_cleaning_tools.gd")
const SoapBottle = preload("res://Scripts/Tools/soap_bottle.gd")
const DOSE_START: float = 7.0 / 30.0
const DOSE_END: float = 13.0 / 30.0

@export var carry_path: NodePath
@export var tools_path: NodePath
@export var targeting_path: NodePath
@onready var carry: DishCarry = get_node(carry_path) as DishCarry
@onready var bottle: SoapBottle = (get_node(tools_path) as WorldTools).soap_bottle
@onready var targeting: DishTargeting = get_node(targeting_path) as DishTargeting

var active: bool = false
var recipient: DishBody
var elapsed: float = 0.0
var stream: MeshInstance3D
var stream_start: Vector3
var stream_end: Vector3
var _dispensed: bool = false
var _cancel_pending: bool = false

func _ready() -> void:
	process_physics_priority = 1
	var column := CylinderMesh.new()
	column.height = 1.0
	column.top_radius = 0.002
	column.bottom_radius = 0.003
	column.radial_segments = 12
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.35, 0.8, 0.08, 0.85)
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.roughness = 0.35
	stream = MeshInstance3D.new()
	stream.name = "SoapDose"
	stream.mesh = column
	stream.material_override = material
	stream.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stream.visible = false
	add_child(stream)
	carry.game_input.command_requested.connect(_on_command)
	carry.game_input.mode_changed.connect(_on_context)
	carry.inventory_changed.connect(_on_inventory)

func _eligible() -> bool:
	return not carry.game_input.interface_open and carry.game_input.hand_mode == GameInput.HandMode.SOAP_BOTTLE and carry.held_soap() == bottle and carry.held_count() == 1 and carry.water.faucet.state.soap_bottle_is_held

func _on_command(command: StringName, pressed: bool) -> void:
	if not pressed:
		return
	if command == &"return_soap" and active:
		if carry.game_input.interface_open:
			_cancel_pending = true
		else:
			_cancel()
	if command != &"pump_soap" or active or not _eligible():
		return
	var hit: Dictionary = targeting.query_surface()
	var dish := hit.get("collider") as DishBody
	if dish == null or dish.location == DishBody.Location.HELD or carry.get_dish_state(dish) == null:
		carry.message_requested.emit("请瞄准已放置的餐具")
		return
	if not carry.position_soap_for_pump(hit.position, hit.normal) or _nozzle_hit(dish, hit.position).is_empty():
		carry.message_requested.emit("施液路径被挡住，请调整站位或瞄准位置")
		return
	recipient = dish
	elapsed = 0.0
	_dispensed = false
	_cancel_pending = false
	active = true
	bottle.animation.play(&"Pump_Press")
	bottle.animation.advance(0.0)
	bottle.sync_pump_surfaces()

func _nozzle_hit(dish: DishBody, point: Vector3) -> Dictionary:
	var start: Vector3 = bottle.nozzle.global_position
	var direction: Vector3 = bottle.nozzle.global_basis.y.normalized()
	var query := PhysicsRayQueryParameters3D.create(start, start + direction * 0.6, MeshSurfaceCollision.QUERY_MASK, [bottle.get_rid()])
	query.hit_back_faces = false
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	return hit if hit.get("collider") == dish and (hit.position as Vector3).distance_to(point) <= 0.002 else {}

func _physics_process(delta: float) -> void:
	if _cancel_pending:
		_cancel()
		return
	if not active:
		return
	var hit: Dictionary = targeting.query_surface()
	if not _eligible() or not is_instance_valid(recipient) or hit.get("collider") != recipient or recipient.location == DishBody.Location.HELD or carry.get_dish_state(recipient) == null:
		_cancel()
		return
	if not carry.position_soap_for_pump(hit.position, hit.normal):
		_cancel()
		return
	var length: float = bottle.animation.get_animation(&"Pump_Press").length
	var step: float = minf(delta, length - elapsed)
	elapsed += step
	bottle.animation.advance(step)
	bottle.sync_pump_surfaces()
	var path: Dictionary = _nozzle_hit(recipient, hit.position)
	if path.is_empty():
		_cancel()
		return
	stream.visible = elapsed >= DOSE_START and elapsed < DOSE_END
	if stream.visible:
		stream_start = bottle.nozzle.global_position
		stream_end = path.position
		var basis := Basis(Quaternion(Vector3.UP, (stream_end - stream_start).normalized()))
		basis.y *= stream_start.distance_to(stream_end)
		stream.global_transform = Transform3D(basis, stream_start.lerp(stream_end, 0.5))
		if not _dispensed:
			carry.get_dish_state(recipient).detergent_applied = true
			_dispensed = true
			carry.message_requested.emit("已向%s施液" % recipient.display_name)
			dose_applied.emit(recipient)
	if elapsed >= length:
		_cancel()

func _on_context() -> void:
	if active and (carry.game_input.interface_open or carry.game_input.hand_mode != GameInput.HandMode.SOAP_BOTTLE):
		# Preserve the visible in-flight pose/jet while paused. Resume discards
		# the interrupted stroke on its first pausable physics update.
		_cancel_pending = true

func _on_inventory() -> void:
	if active and carry.held_soap() != bottle:
		if get_tree().paused or carry.game_input.interface_open:
			_cancel_pending = true
		else:
			_cancel()

func _cancel() -> void:
	active = false
	recipient = null
	_cancel_pending = false
	stream.visible = false
	bottle.reset_pump()
