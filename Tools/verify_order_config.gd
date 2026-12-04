extends SceneTree
## Step 35: formal order resources and atomic start preflight, without scene reset.
## godot --headless --path . --script Tools/verify_order_config.gd

const Preparation = preload("res://Scripts/Orders/order_preparation.gd")
const TUTORIAL = preload("res://Resources/Orders/first-wash.tres")
const BREAKFAST = preload("res://Resources/Orders/after-breakfast.tres")
const LAYOUT = preload("res://Resources/Kitchen/kitchen-layout.tres")
var failures: int = 0
var refusals: int = 0

func _initialize() -> void:
	call_deferred("verify")

func check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		push_error(message)

func copy_order(source: OrderConfig = BREAKFAST) -> OrderConfig:
	var config := OrderConfig.new()
	config.order_id = source.order_id
	config.display_name = source.display_name
	config.base_reward = source.base_reward
	config.first_completion_bonus = source.first_completion_bonus
	for item: OrderItemConfig in source.items:
		config.items.append(item.duplicate())
	return config

func copy_layout() -> KitchenLayoutConfig:
	var layout := KitchenLayoutConfig.new()
	for slot: SlotConfig in LAYOUT.slots:
		layout.slots.append(slot.duplicate())
	return layout

func source_snapshot() -> String:
	var values: Array = []
	for order: OrderConfig in [TUTORIAL, BREAKFAST]:
		values.append([order.order_id, order.display_name, order.base_reward, order.first_completion_bonus])
		for item: OrderItemConfig in order.items:
			values.append([item.instance_id, item.initial_slot_id, item.scene, item.dish])
			for region: StainRegionConfig in item.dish.stain_regions:
				values.append([region.region_id, region.stain_type, region.initial_amount, region.foam_weight])
	for slot: SlotConfig in LAYOUT.slots:
		values.append([slot.slot_id, slot.slot_kind, slot.accepted_dish_types.duplicate(), slot.maximum_dish_size])
	return var_to_str(values)

func rejected(config: OrderConfig, layout: KitchenLayoutConfig, reason: String) -> void:
	var result := Preparation.new(config, layout)
	check(not result.is_valid() and result.state == null and result.rack_assignment.is_empty(), "A rejected start must allocate no partial order state or rack reservation.")
	check("\n".join(result.errors).contains(reason), "A rejected start must report its actionable cause: " + reason)
	refusals += 1
	print("ORDER_START_REFUSED: ", " / ".join(result.errors))

func check_order(config: OrderConfig, plates: int, mugs: int, reward: int, bonus: int) -> void:
	var result := Preparation.new(config, LAYOUT)
	check(result.is_valid(), "The real kitchen must accommodate the formal order: " + config.display_name)
	if not result.is_valid():
		return
	check(config.base_reward == reward and config.first_completion_bonus == bonus, "Base and first-completion points must be explicit configuration, not awards.")
	var counts := {&"plate": 0, &"mug": 0}
	var assigned: Array[StringName] = []
	for item: OrderItemConfig in config.items:
		counts[item.dish.dish_type] += 1
		var dish: DishState = result.state.dishes[item.instance_id]
		check(dish.get_cleanliness() == 0.0 and dish.get_foam_fraction() == 0.0 and not dish.detergent_applied, "A prepared order must start dirty, without detergent or foam.")
		check(item.dish.stain_regions.size() == (8 if item.dish.dish_type == &"plate" else 6), "Orders must reuse the accepted full front/back or cup-interior region layouts.")
		var total_dirt: float = 0.0
		for region: StainRegionConfig in item.dish.stain_regions:
			total_dirt += region.initial_amount
			check(region.foam_weight == 1.0 and dish.stain_regions[region.region_id].remaining_amount == region.initial_amount, "Regional foam weights and dirt-based cleanliness weights must retain their configured independent values.")
		check(is_equal_approx(total_dirt, 17.2 if item.dish.dish_type == &"plate" else 12.0), "Formal orders must preserve the accepted initial dirt amounts.")
		var rack_id: StringName = result.rack_assignment[item.instance_id]
		check(not assigned.has(rack_id) and result.state.slots[rack_id].occupant_id.is_empty(), "Capacity witnesses must be distinct, and must never pre-occupy rack slots.")
		assigned.append(rack_id)
	check(counts[&"plate"] == plates and counts[&"mug"] == mugs, "Formal order quantities must match one plate or two plates and one mug.")
	check(not result.state.tools.sponge_is_wet and not result.state.tools.faucet_is_on, "Prepared state must retain fresh tool defaults.")
	var first: DishState = result.state.dishes[config.items[0].instance_id]
	first.detergent_applied = true
	first.stain_regions.values()[0].remaining_amount = 0.0
	first.stain_regions.values()[0].foam_amount = 1.0
	var fresh := Preparation.new(config, LAYOUT)
	check(fresh.is_valid() and fresh.state != result.state and fresh.state.tools != result.state.tools, "Repeated valid preparation must allocate independent runtime state.")
	for dish: DishState in fresh.state.dishes.values():
		check(dish.get_cleanliness() == 0.0 and dish.get_foam_fraction() == 0.0 and not dish.detergent_applied, "Old cleaning progress must not leak into a new preparation.")
	if plates == 2:
		var second: DishState = result.state.dishes[config.items[1].instance_id]
		check(config.items[0].dish == config.items[1].dish and first != second and second.get_cleanliness() == 0.0, "Two plates share configuration, never mutable state.")
	print("ORDER_CONFIG_READY: ", config.order_id, " plates=", plates, " mugs=", mugs, " base=", reward, " first_bonus=", bonus)

func verify_capacity() -> void:
	var layout: KitchenLayoutConfig = copy_layout()
	layout.slots.remove_at(1)
	rejected(BREAKFAST, layout, "托盘初始位置")
	var config: OrderConfig = copy_order()
	config.items[1].initial_slot_id = config.items[0].initial_slot_id
	rejected(config, LAYOUT, "托盘容量不足")
	layout = copy_layout()
	layout.slots[0].accepted_dish_types = [&"mug"]
	rejected(BREAKFAST, layout, "托盘位置")
	layout = copy_layout()
	# The cup body fits 10 cm, but its original handle does not.
	layout.slots[2].maximum_dish_size.x = 0.10
	rejected(BREAKFAST, layout, "类型或尺寸")
	layout = copy_layout()
	# Enough total rack positions, but only one accepts a plate.
	for index: int in range(4, 9):
		layout.slots[index].accepted_dish_types = [&"mug"]
	rejected(BREAKFAST, layout, "兼容沥水架容量不足")
	layout = copy_layout()
	for index: int in [9, 10]:
		layout.slots[index].accepted_dish_types = [&"plate"]
	rejected(BREAKFAST, layout, "兼容沥水架容量不足")
	layout = copy_layout()
	for index: int in range(3, 9):
		layout.slots[index].maximum_dish_size = Vector3.ONE * 0.01
	rejected(BREAKFAST, layout, "兼容沥水架容量不足")
	# One shared slot cannot count twice; a second plate-only slot makes this
	# two-item fixture feasible only if the first flexible match is reassigned.
	config = copy_order()
	config.items.remove_at(1)
	layout = copy_layout()
	layout.slots.resize(4)
	layout.slots[3].accepted_dish_types = [&"plate", &"mug"]
	layout.slots[3].maximum_dish_size = Vector3.ONE
	rejected(config, layout, "兼容沥水架容量不足")
	var exclusive: SlotConfig = LAYOUT.slots[4].duplicate()
	layout.slots.append(exclusive)
	var matched := Preparation.new(config, layout)
	check(matched.is_valid() and matched.rack_assignment.get(config.items[0].instance_id) == exclusive.slot_id and matched.rack_assignment.get(config.items[1].instance_id) == layout.slots[3].slot_id, "Shared/exclusive slots must be matched simultaneously, independent of greedy item order.")
	print("ORDER_SHARED_CAPACITY_OK")

func verify_invalid_data() -> void:
	rejected(null, LAYOUT, "缺少订单")
	rejected(BREAKFAST, null, "厨房布局")
	var config: OrderConfig = copy_order()
	config.items.clear()
	rejected(config, LAYOUT, "餐具清单")
	config = copy_order()
	config.items[1].instance_id = config.items[0].instance_id
	rejected(config, LAYOUT, "实例标识")
	config = copy_order()
	config.first_completion_bonus = -1
	rejected(config, LAYOUT, "点数")
	config = copy_order()
	config.items[0].scene = null
	rejected(config, LAYOUT, "实体场景")
	config = copy_order()
	config.items[0].scene = config.items[2].scene
	rejected(config, LAYOUT, "实体类型或污渍配置不匹配")
	config = copy_order()
	config.items[0].dish = config.items[0].dish.duplicate(true)
	config.items[0].dish.stain_regions[0].foam_weight = -1.0
	rejected(config, LAYOUT, "泡沫权重无效")
	config = copy_order()
	config.items[0].dish = config.items[0].dish.duplicate(true)
	config.items[0].dish.stain_regions[0].initial_amount = NAN
	rejected(config, LAYOUT, "初始量或泡沫权重无效")
	config = copy_order()
	config.items[0].dish = config.items[0].dish.duplicate(true)
	config.items[0].dish.stain_regions[1].region_id = config.items[0].dish.stain_regions[0].region_id
	rejected(config, LAYOUT, "区域标识重复")
	var layout := copy_layout()
	layout.slots.append(layout.slots[0])
	rejected(BREAKFAST, layout, "位置标识重复")

func verify_live_scene() -> void:
	var game := (load("res://Scenes/kitchen-game.tscn") as PackedScene).instantiate()
	root.add_child(game)
	for tick: int in 4:
		await physics_frame
		await process_frame
	var carry: DishCarry = game.get_node("DishCarry")
	var registry: KitchenSlotRegistry = game.get_node("KitchenSlots")
	var before: Array = []
	for slot: KitchenSlot in registry.slots.values():
		before.append(slot.state.occupant_id)
	var count: int = get_node_count()
	var bad_layout := copy_layout()
	bad_layout.slots.resize(3)
	rejected(BREAKFAST, bad_layout, "兼容沥水架容量不足")
	check(get_node_count() == count and carry.held_count() == 0 and carry.dish_states.size() == 3, "Rejected preparation must not create nodes, replace live dish state or touch hands.")
	var after: Array = []
	for slot: KitchenSlot in registry.slots.values():
		after.append(slot.state.occupant_id)
	check(before == after, "Rejected order preparation must leave all current kitchen occupancy unchanged.")
	for item: OrderItemConfig in BREAKFAST.items:
		var original: DishBody = game.get_node("PlayableDishes").get_children()[BREAKFAST.items.find(item)]
		check(original.instance_id == item.instance_id and original.stain_config == item.dish, "Formal entries must refer to the same accepted physical dishes and native stain layouts.")
		var held := HandItem.new(original)
		var limit: Vector3 = registry.slots[item.initial_slot_id].config.maximum_dish_size
		check(held.bounds.size.x <= limit.x and held.bounds.size.y <= limit.y and held.bounds.size.z <= limit.z, "Formal tray compatibility must agree with the actual production HandItem bounds including the mug handle.")
	game.free()
	print("ORDER_LIVE_SCENE_UNCHANGED_OK")

func verify() -> void:
	var before: String = source_snapshot()
	check_order(TUTORIAL, 1, 0, 30, 20)
	check_order(BREAKFAST, 2, 1, 100, 25)
	verify_capacity()
	verify_invalid_data()
	await verify_live_scene()
	check(source_snapshot() == before, "Neither valid nor rejected attempts may mutate production orders, shared region weights/amounts or layout capacity.")
	if failures == 0:
		print("ORDER_CONFIG_OK: two formal orders, original stains/weights, rewards, compatible capacity, ", refusals, " atomic refusals and fresh isolated state.")
	quit(0 if failures == 0 else 1)
