extends Node
## Consume validated original tool contact and the shared authoritative state.

signal washed(dish: DishBody, region: StainRegionConfig, tool: ToolState.Tool, seconds: float)

const RegionState = preload("res://Scripts/State/stain_region_state.gd")

@export var carry_path: NodePath
@export var water_path: NodePath
@export_range(0.01, 10.0, 0.01) var spray_residue_per_second: float = 0.3
@export_range(0.01, 10.0, 0.01) var sponge_residue_per_second: float = 0.5
@export_range(0.01, 10.0, 0.01) var soapy_sponge_residue_per_second: float = 0.75
@export_range(0.01, 10.0, 0.01) var sponge_oil_per_second: float = 0.5
@export_range(0.01, 10.0, 0.01) var sponge_foam_per_second: float = 1.0
@export_range(0.01, 10.0, 0.01) var spray_foam_per_second: float = 2.0

var _last_sponge_reason: StringName

@onready var carry: DishCarry = get_node(carry_path) as DishCarry
@onready var water: FaucetWater = get_node(water_path) as FaucetWater

func _ready() -> void:
	# Carry 0 -> hose 1 -> validated water 2 -> washing 3 -> stain visuals 4.
	process_physics_priority = 3

func _physics_process(delta: float) -> void:
	if not carry.is_using_tool():
		_last_sponge_reason = &""
		return
	var tool: CleaningTool = carry.held_tool()
	var rate: float = spray_residue_per_second
	var contact_delta: float = delta
	if tool == water.sprayer:
		_last_sponge_reason = &""
		if water.flow_mode != FaucetWater.FlowMode.HELD or not water.flowing:
			return
	elif tool != null and tool.tool_kind == ToolState.Tool.SPONGE:
		if not water.faucet.state.sponge_is_wet:
			_sponge_feedback(&"海绵需要先在水流中润湿")
			return
		if not carry.contact_active:
			if carry.contact_dish == null:
				_sponge_feedback(&"请对准餐具表面的污渍")
			elif carry.needs_sponge_motion():
				_sponge_feedback(&"按住左键并移动海绵擦洗")
			return
		rate = sponge_residue_per_second
		contact_delta = carry.sponge_scrub_delta
	else:
		return
	if not carry.contact_active or contact_delta <= 0.0:
		return
	var region: StainRegionConfig = carry.contact_region
	if region == null:
		if tool.tool_kind == ToolState.Tool.SPONGE:
			_sponge_feedback(&"请对准餐具表面的污渍")
		return
	var state: DishState = carry.get_dish_state(carry.contact_dish)
	if state == null:
		return
	var progress: StainRegionState = state.stain_regions.get(region.region_id)
	if progress == null or progress.region_id != region.region_id or progress.stain_type != region.stain_type:
		return
	# Actual held water rinses either stain type, independently of dirt and dosing.
	if tool == water.sprayer:
		progress.foam_amount = clampf(progress.foam_amount - spray_foam_per_second * contact_delta, 0.0, RegionState.FOAM_CAPACITY)
	match region.stain_type:
		StainRegionConfig.Kind.OIL:
			if tool == water.sprayer:
				washed.emit(carry.contact_dish, region, tool.tool_kind, contact_delta)
				return
			if not state.detergent_applied:
				_sponge_feedback(&"油渍需要洗洁精")
				return
			rate = sponge_oil_per_second
		StainRegionConfig.Kind.FOOD_RESIDUE:
			if tool.tool_kind == ToolState.Tool.SPONGE and state.detergent_applied:
				rate = soapy_sponge_residue_per_second
		_:
			return
	_last_sponge_reason = &""
	# Valid wiping can lather an already clean region; dirt and foam are independent.
	if tool.tool_kind == ToolState.Tool.SPONGE and state.detergent_applied:
		progress.foam_amount = clampf(progress.foam_amount + sponge_foam_per_second * contact_delta, 0.0, RegionState.FOAM_CAPACITY)
	progress.remaining_amount = maxf(0.0, progress.remaining_amount - rate * contact_delta)
	washed.emit(carry.contact_dish, region, tool.tool_kind, contact_delta)

func _sponge_feedback(reason: StringName) -> void:
	if reason != _last_sponge_reason:
		carry.message_requested.emit(str(reason))
		_last_sponge_reason = reason
