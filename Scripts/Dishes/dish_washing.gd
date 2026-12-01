extends Node
## Consume the same frame's validated held water and original surface contact.

@export var carry_path: NodePath
@export var water_path: NodePath
@export_range(0.01, 10.0, 0.01) var spray_residue_per_second: float = 1.0

@onready var carry: DishCarry = get_node(carry_path) as DishCarry
@onready var water: FaucetWater = get_node(water_path) as FaucetWater

func _ready() -> void:
	# Carry 0 -> hose 1 -> validated water 2 -> washing 3 -> stain visuals 4.
	process_physics_priority = 3

func _physics_process(delta: float) -> void:
	if water.flow_mode != FaucetWater.FlowMode.HELD or not water.flowing or not carry.is_using_tool() or carry.held_tool() != water.sprayer or not carry.contact_active:
		return
	var region: StainRegionConfig = carry.contact_region
	if region == null or region.stain_type != StainRegionConfig.Kind.FOOD_RESIDUE:
		return
	var state: DishState = carry.get_dish_state(carry.contact_dish)
	if state == null:
		return
	var progress: StainRegionState = state.stain_regions.get(region.region_id)
	if progress == null or progress.region_id != region.region_id or progress.stain_type != StainRegionConfig.Kind.FOOD_RESIDUE or progress.remaining_amount <= 0.0:
		return
	progress.remaining_amount = maxf(0.0, progress.remaining_amount - spray_residue_per_second * delta)
