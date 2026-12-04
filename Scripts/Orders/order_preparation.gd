extends RefCounted
## Start gate for production orders. No scene nodes are added or gameplay changed.
## Callers display errors and must not spawn anything unless is_valid() is true.

var errors: PackedStringArray = []
var state: OrderState
## A capacity proof, not reserved rack occupancy or prescribed player placement.
var rack_assignment: Dictionary[StringName, StringName] = {}

func _init(config: OrderConfig, layout: KitchenLayoutConfig) -> void:
	if config == null or layout == null:
		errors.append("无法开始订单：缺少订单或厨房布局配置。")
		return
	if config.order_id.is_empty() or config.display_name.is_empty() or config.items.is_empty():
		errors.append("无法开始订单：订单标识、名称和餐具清单不能为空。")
	if config.base_reward < 0 or config.first_completion_bonus < 0:
		errors.append("无法开始订单：基础点数和首次额外点数不能为负数。")
	if not errors.is_empty():
		return
	var slots: Dictionary[StringName, SlotConfig] = {}
	for slot: SlotConfig in layout.slots:
		if slot == null or slot.slot_id.is_empty() or slots.has(slot.slot_id):
			errors.append("无法开始订单：位置配置缺失或位置标识重复。")
			return
		slots[slot.slot_id] = slot
	var ids: Array[StringName] = []
	var origins: Array[StringName] = []
	var candidates: Array[Array] = []
	for item: OrderItemConfig in config.items:
		if item == null or item.dish == null or item.scene == null:
			errors.append("无法开始订单：餐具、污渍或实体场景配置缺失。")
			return
		if item.instance_id.is_empty() or ids.has(item.instance_id):
			errors.append("无法开始订单：餐具实例标识为空或重复。")
		ids.append(item.instance_id)
		_validate_regions(item.dish)
		if not errors.is_empty():
			return
		var size: Vector3 = _scene_size(item)
		if not errors.is_empty():
			return
		var origin: SlotConfig = slots.get(item.initial_slot_id)
		if origin == null or origin.slot_kind != SlotConfig.Kind.DIRTY_TRAY:
			errors.append("无法开始订单：%s缺少托盘初始位置%s。" % [item.instance_id, item.initial_slot_id])
		elif origins.has(item.initial_slot_id):
			errors.append("无法开始订单：托盘容量不足，%s被多件餐具共用。" % item.initial_slot_id)
		elif not _fits(item.dish.dish_type, size, origin):
			errors.append("无法开始订单：托盘位置%s不兼容%s的类型或尺寸。" % [item.initial_slot_id, item.instance_id])
		origins.append(item.initial_slot_id)
		var compatible: Array[StringName] = []
		for slot: SlotConfig in slots.values():
			if slot.slot_kind == SlotConfig.Kind.DRAINING_RACK and _fits(item.dish.dish_type, size, slot):
				compatible.append(slot.slot_id)
		candidates.append(compatible)
	if not errors.is_empty():
		return
	# A shared slot cannot count once per type. Reassign flexible matches when
	# necessary, so an available exclusive slot is not wasted by a greedy choice.
	var owners: Dictionary[StringName, int] = {}
	for index: int in config.items.size():
		var seen: Dictionary[StringName, bool] = {}
		if not _assign_rack(index, candidates, owners, seen):
			errors.append("无法开始订单：兼容沥水架容量不足，无法同时容纳全部餐具（%s）。" % config.items[index].instance_id)
			return
	for id: StringName in owners:
		rack_assignment[config.items[owners[id]].instance_id] = id
	# Allocate only after all validation succeeds; rejected attempts have no state.
	state = OrderState.new(config, layout)

func is_valid() -> bool:
	return errors.is_empty() and state != null

func _validate_regions(dish: DishConfig) -> void:
	if dish.dish_type.is_empty() or dish.stain_regions.is_empty():
		errors.append("无法开始订单：餐具类型或污渍区域配置为空。")
	var ids: Array[StringName] = []
	for region: StainRegionConfig in dish.stain_regions:
		if region == null or region.region_id.is_empty() or ids.has(region.region_id):
			errors.append("无法开始订单：污渍区域缺失或区域标识重复。")
			return
		ids.append(region.region_id)
		if region.stain_type not in [StainRegionConfig.Kind.FOOD_RESIDUE, StainRegionConfig.Kind.OIL] or not is_finite(region.initial_amount) or region.initial_amount < 0.0 or not is_finite(region.foam_weight) or region.foam_weight < 0.0:
			errors.append("无法开始订单：区域%s的污渍类型、初始量或泡沫权重无效。" % region.region_id)

func _scene_size(item: OrderItemConfig) -> Vector3:
	# Inspect an unattached original wrapper. _ready(), physics, overlays and
	# occupancy never run; Model bounds use the same local AABBs as HandItem.
	var node: Node = item.scene.instantiate()
	var boxes: Array[AABB] = []
	if not node is DishBody or node.dish_type != item.dish.dish_type or node.stain_config != item.dish or node.get_node_or_null("Model") == null:
		errors.append("无法开始订单：%s的实体类型或污渍配置不匹配。" % item.instance_id)
		node.free()
		return Vector3.ZERO
	_model_boxes(node.get_node("Model"), Transform3D.IDENTITY, boxes)
	node.free()
	if boxes.is_empty():
		errors.append("无法开始订单：%s缺少有效餐具模型。" % item.instance_id)
		return Vector3.ZERO
	var bounds: AABB = boxes[0]
	for index: int in range(1, boxes.size()):
		bounds = bounds.merge(boxes[index])
	return bounds.size

func _model_boxes(node: Node, parent_pose: Transform3D, boxes: Array[AABB]) -> void:
	var pose: Transform3D = parent_pose * node.transform if node is Node3D else parent_pose
	if node is MeshInstance3D and node.mesh != null:
		boxes.append(pose * node.mesh.get_aabb())
	for child: Node in node.get_children():
		_model_boxes(child, pose, boxes)

func _fits(type: StringName, size: Vector3, slot: SlotConfig) -> bool:
	var limit: Vector3 = slot.maximum_dish_size
	return slot.accepted_dish_types.has(type) and size.is_finite() and size.x > 0.0 and size.y > 0.0 and size.z > 0.0 and limit.is_finite() and size.x <= limit.x and size.y <= limit.y and size.z <= limit.z

func _assign_rack(index: int, candidates: Array[Array], owners: Dictionary[StringName, int], seen: Dictionary[StringName, bool]) -> bool:
	for id: StringName in candidates[index]:
		if seen.has(id):
			continue
		seen[id] = true
		if not owners.has(id) or _assign_rack(owners[id], candidates, owners, seen):
			owners[id] = index
			return true
	return false
