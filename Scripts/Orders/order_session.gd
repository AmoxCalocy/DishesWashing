extends Node3D
## Each attempt owns a complete gameplay subtree. Preflight precedes replacement.

signal replaced(game: Node3D)

const Preparation = preload("res://Scripts/Orders/order_preparation.gd")
const FIRST_WASH: OrderConfig = preload("res://Resources/Orders/first-wash.tres")
const AFTER_BREAKFAST: OrderConfig = preload("res://Resources/Orders/after-breakfast.tres")
const GAME_SCENE: String = "res://Scenes/kitchen-game.tscn"

@export var initial_order: OrderConfig = AFTER_BREAKFAST
var state: OrderState
var last_errors: PackedStringArray = []
var _prepared: Preparation
var _replacement_pending: bool = false
var _error_label: Label
var _progress_label: Label
## Immutable dish-local Model geometry; no placement decision is cached.
var _dish_sizes: Dictionary[StringName, Vector3] = {}

func _prepare(config: OrderConfig) -> Preparation:
	var registry := get_node("KitchenSlots") as KitchenSlotRegistry
	var result := Preparation.new(config, registry.layout)
	if not result.is_valid():
		return result
	# Layout capacity must also refer to real original placement markers.
	var kitchen: Node = registry.get_node(registry.kitchen_path)
	for slot: SlotConfig in registry.layout.slots:
		var fixture: Node = kitchen.get_node_or_null(slot.fixture_path)
		if fixture == null or not fixture.find_child(str(slot.slot_id), true, false) is Node3D:
			result.errors.append("无法开始订单：厨房缺少配置中的餐具位置。")
	if not result.errors.is_empty():
		result.state = null
		result.rack_assignment.clear()
	return result

func _enter_tree() -> void:
	if _prepared == null:
		_prepared = _prepare(initial_order)
	last_errors = _prepared.errors.duplicate()
	# Remove legacy display/task nodes before collision assembly and registry ready.
	for path: String in ["Dishes", "PlayableDishes"]:
		var group: Node = get_node(path)
		for child: Node in group.get_children():
			group.remove_child(child)
			child.free()
	if not _prepared.is_valid():
		return
	state = _prepared.state
	(get_node("KitchenSlots") as KitchenSlotRegistry).order_state = state
	(get_node("DishCarry") as DishCarry).order_state = state
	(get_node("FaucetSwitch") as FaucetSwitch).state = state.tools
	var type_counts: Dictionary[StringName, int] = {}
	for item: OrderItemConfig in initial_order.items:
		var dish := item.scene.instantiate() as DishBody
		dish.name = str(item.instance_id).to_pascal_case()
		dish.instance_id = item.instance_id
		dish.initial_slot_id = item.initial_slot_id
		type_counts[dish.dish_type] = type_counts.get(dish.dish_type, 0) + 1
		if dish.dish_type == &"plate":
			dish.display_name += " %d" % type_counts[dish.dish_type]
		get_node("PlayableDishes").add_child(dish)

func _ready() -> void:
	for dish: DishBody in get_node("PlayableDishes").get_children():
		_dish_sizes[dish.instance_id] = HandItem.new(dish).bounds.size
	_progress_label = Label.new()
	_progress_label.name = "OrderProgress"
	_progress_label.theme = (get_node("GameHUD/HandStatus") as Label).theme
	_progress_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_progress_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_progress_label.add_theme_font_size_override("font_size", 22)
	_progress_label.add_theme_color_override("font_outline_color", Color(0.04, 0.07, 0.06, 1))
	_progress_label.add_theme_constant_override("outline_size", 6)
	get_node("GameHUD").add_child(_progress_label)
	_progress_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_progress_label.offset_left = -390.0
	_progress_label.offset_right = -24.0
	_progress_label.offset_top = 104.0
	_progress_label.offset_bottom = 140.0
	(get_node("DishCarry") as DishCarry).inventory_changed.connect(_refresh_progress)
	_refresh_progress()
	var rows: Node = get_node("GameHUD/Menu/Center/Panel/Margin/Rows")
	var section := VBoxContainer.new()
	section.name = "Orders"
	section.custom_minimum_size.x = 360.0
	section.add_theme_constant_override("separation", 8)
	rows.add_child(section)
	var title := Label.new()
	title.text = "当前订单：" + initial_order.display_name if state != null else "暂无订单"
	section.add_child(title)
	for entry: Array in [["Restart", "重开当前订单", initial_order], ["FirstWash", "初次清洗（1盘）", FIRST_WASH], ["AfterBreakfast", "早餐之后（2盘1杯）", AFTER_BREAKFAST]]:
		var button := Button.new()
		button.name = entry[0]
		button.text = entry[1]
		button.custom_minimum_size.y = 42.0
		button.disabled = entry[0] == "Restart" and state == null
		button.pressed.connect(func() -> void:
			# Hiding a menu may release an armed GUI button. Closing pause is
			# never authorization to start/reset an order.
			if (get_node("GameInput") as GameInput).interface_open and section.is_visible_in_tree():
				start_order(entry[2])
		)
		section.add_child(button)
	var hint := Label.new()
	hint.text = "开始新一局会清空本局进度"
	hint.add_theme_font_size_override("font_size", 18)
	section.add_child(hint)
	_error_label = Label.new()
	_error_label.name = "Error"
	_error_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_error_label.add_theme_font_size_override("font_size", 18)
	section.add_child(_error_label)
	_show_errors()
	if state == null:
		(get_node("GameInput") as GameInput).set_interface_open(true)

## Current qualification only. No history, counter mutation, rewards or snapshots.
func is_dish_completed(id: StringName) -> bool:
	if state == null or initial_order == null or state.order_id != initial_order.order_id:
		return false
	var item: OrderItemConfig
	for entry: OrderItemConfig in initial_order.items:
		if entry.instance_id == id:
			item = entry
	if item == null:
		return false
	var progress: DishState = state.dishes.get(id)
	var dish := get_node_or_null("PlayableDishes/" + str(id).to_pascal_case()) as DishBody
	var registry := get_node("KitchenSlots") as KitchenSlotRegistry
	var carry := get_node("DishCarry") as DishCarry
	if progress == null or dish == null or progress.instance_id != id or dish.instance_id != id or progress.dish_type != item.dish.dish_type or dish.stain_config != item.dish or carry.get_dish_state(dish) != progress or registry.order_state != state:
		return false
	if progress.is_held or dish.location != DishBody.Location.REGISTERED or not progress.meets_cleanliness_requirement():
		return false
	if progress.stain_regions.size() != item.dish.stain_regions.size():
		return false
	for region: StainRegionConfig in item.dish.stain_regions:
		var stain: StainRegionState = progress.stain_regions.get(region.region_id)
		if stain == null or stain.region_id != region.region_id or stain.stain_type != region.stain_type:
			return false
	var slot: KitchenSlot = registry.slots.get(progress.current_slot_id)
	if slot == null or not is_instance_valid(slot.marker) or slot.config.slot_kind != SlotConfig.Kind.DRAINING_RACK or slot.state == null or slot.state != state.slots.get(slot.config.slot_id) or slot.state.slot_id != slot.config.slot_id or slot.state.slot_kind != slot.config.slot_kind:
		return false
	if registry.find_occupied_slot(id) != slot or not slot.accepts(dish.dish_type) or not dish.global_transform.is_equal_approx(slot.get_pose()):
		return false
	var size: Vector3 = _dish_sizes.get(id, Vector3.ZERO)
	var limit: Vector3 = slot.config.maximum_dish_size
	return size.x > 0.0 and size.y > 0.0 and size.z > 0.0 and limit.is_finite() and size.x <= limit.x and size.y <= limit.y and size.z <= limit.z

func get_completed_count() -> int:
	var completed: int = 0
	if state != null:
		for item: OrderItemConfig in initial_order.items:
			completed += int(is_dish_completed(item.instance_id))
	return completed

func _refresh_progress() -> void:
	if is_instance_valid(_progress_label):
		_progress_label.text = "已完成 %d/%d" % [get_completed_count(), initial_order.items.size()] if state != null else "订单进度未知"

func _process(_delta: float) -> void:
	_refresh_progress()

func _physics_process(delta: float) -> void:
	if state != null:
		state.elapsed_seconds += delta

func _show_errors() -> void:
	if is_instance_valid(_error_label):
		_error_label.text = "\n".join(last_errors)
		_error_label.visible = not last_errors.is_empty()

func start_order(config: OrderConfig) -> bool:
	if _replacement_pending or not is_inside_tree():
		return false
	var candidate: Preparation = _prepare(config)
	last_errors = candidate.errors.duplicate()
	_show_errors()
	if not candidate.is_valid():
		return false
	var next := (load(GAME_SCENE) as PackedScene).instantiate() as Node3D
	next.initial_order = config
	next._prepared = candidate
	_replacement_pending = true
	call_deferred("_replace_with", next)
	return true

func restart_order() -> bool:
	return start_order(initial_order)

func _replace_with(next: Node3D) -> void:
	var tree: SceneTree = get_tree()
	var parent: Node = get_parent()
	var was_current: bool = tree.current_scene == self
	next.name = name
	# Exiting first restores pause, cursor and focus layers before new ready runs.
	# The old root also owns held tools and every detached dish motion body.
	parent.remove_child(self)
	queue_free()
	parent.add_child(next)
	if was_current:
		tree.current_scene = next
	replaced.emit(next)
