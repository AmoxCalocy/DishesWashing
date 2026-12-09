extends Node3D
## Each attempt owns a complete gameplay subtree. Preflight precedes replacement.

signal replaced(game: Node3D)

const Preparation = preload("res://Scripts/Orders/order_preparation.gd")
const FIRST_WASH: OrderConfig = preload("res://Resources/Orders/first-wash.tres")
const AFTER_BREAKFAST: OrderConfig = preload("res://Resources/Orders/after-breakfast.tres")
const GAME_SCENE: String = "res://Scenes/kitchen-game.tscn"
const MENU_SCENE: String = "res://Scenes/main-menu.tscn"
const ORDER_LIST: Array[OrderConfig] = [FIRST_WASH, AFTER_BREAKFAST]
const OrderInterface = preload("res://Scripts/UI/order_interface.gd")
const Tutorial = preload("res://Scripts/Orders/order_tutorial.gd")
const Progress = preload("res://Scripts/State/player_progress.gd")
const Confirmation = preload("res://Scripts/UI/order_confirmation.gd")

@export var initial_order: OrderConfig = AFTER_BREAKFAST
var state: OrderState
var player_progress: Progress = Progress.new()
var _attempt_id: int = 0
var last_errors: PackedStringArray = []
var _prepared: Preparation
var _replacement_pending: bool = false
var _error_label: Label
## Immutable dish-local Model geometry; no placement decision is cached.
var _dish_sizes: Dictionary[StringName, Vector3] = {}
var _order_dishes: Dictionary[StringName, DishBody] = {}
var order_interface: OrderInterface
var tutorial: Tutorial
var confirmation: Confirmation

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
	_attempt_id = state.get_instance_id()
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
		_order_dishes[dish.instance_id] = dish
	confirmation = Confirmation.new()
	confirmation.name = "OrderConfirmation"
	add_child(confirmation)
	order_interface = OrderInterface.new()
	order_interface.name = "OrderInterface"
	add_child(order_interface)
	(get_node("DishCarry") as DishCarry).inventory_changed.connect(order_interface.refresh)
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
		button.disabled = (entry[0] == "Restart" and state == null) or not player_progress.is_order_unlocked(entry[2])
		if entry[0] == "AfterBreakfast" and button.disabled:
			button.text = "早餐之后 · 完成或跳过教学后解锁"
		button.pressed.connect(func() -> void:
			# Hiding a menu may release an armed GUI button. Closing pause is
			# never authorization to start/reset an order.
			if (get_node("GameInput") as GameInput).interface_open and section.is_visible_in_tree() and not button.disabled:
				start_order(entry[2])
		)
		section.add_child(button)
	if state != null and initial_order.order_id == FIRST_WASH.order_id:
		var skip := Button.new()
		skip.name = "SkipTutorial"
		skip.text = "跳过教学，开始早餐之后"
		skip.custom_minimum_size.y = 42.0
		skip.pressed.connect(func() -> void:
			if skip.is_visible_in_tree():
				skip_tutorial()
		)
		section.add_child(skip)
		var skip_note := Label.new()
		skip_note.text = "本次不结算教学奖励，可从菜单重玩"
		skip_note.add_theme_font_size_override("font_size", 18)
		section.add_child(skip_note)
	var hint := Label.new()
	hint.text = "开始新一局会清空本局进度"
	hint.add_theme_font_size_override("font_size", 18)
	section.add_child(hint)
	var menu_button := Button.new()
	menu_button.name = "MainMenu"
	menu_button.text = "返回主菜单"
	menu_button.custom_minimum_size.y = 42.0
	menu_button.pressed.connect(func() -> void:
		if (get_node("GameInput") as GameInput).interface_open and menu_button.is_visible_in_tree():
			return_to_menu()
	)
	section.add_child(menu_button)
	_error_label = Label.new()
	_error_label.name = "Error"
	_error_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_error_label.add_theme_font_size_override("font_size", 18)
	section.add_child(_error_label)
	_show_errors()
	if state == null:
		(get_node("GameInput") as GameInput).set_interface_open(true)
	elif initial_order.order_id == FIRST_WASH.order_id:
		tutorial = Tutorial.new()
		tutorial.name = "OrderTutorial"
		add_child(tutorial)

## Read the original identity and complete regional authority in any hand/location.
func _dish_progress(id: StringName) -> DishState:
	if state == null or initial_order == null or state.order_id != initial_order.order_id:
		return null
	var item: OrderItemConfig
	for entry: OrderItemConfig in initial_order.items:
		if entry.instance_id == id:
			item = entry
	if item == null:
		return null
	var progress: DishState = state.dishes.get(id)
	var dish: DishBody = _order_dishes.get(id)
	var registry := get_node("KitchenSlots") as KitchenSlotRegistry
	var carry := get_node("DishCarry") as DishCarry
	if progress == null or not is_instance_valid(dish) or progress.instance_id != id or dish.instance_id != id or progress.dish_type != item.dish.dish_type or dish.stain_config != item.dish or carry.get_dish_state(dish) != progress or registry.order_state != state:
		return null
	if progress.stain_regions.size() != item.dish.stain_regions.size():
		return null
	for region: StainRegionConfig in item.dish.stain_regions:
		var stain: StainRegionState = progress.stain_regions.get(region.region_id)
		if stain == null or stain.region_id != region.region_id or stain.stain_type != region.stain_type:
			return null
	return progress

## Current physical rack validity, independent from cleanliness and foam.
func is_dish_racked(id: StringName) -> bool:
	var progress: DishState = _dish_progress(id)
	if progress == null:
		return false
	var dish: DishBody = _order_dishes[id]
	if progress.is_held or dish.location != DishBody.Location.REGISTERED or dish.get_parent() != get_node("PlayableDishes"):
		return false
	var registry := get_node("KitchenSlots") as KitchenSlotRegistry
	var slot: KitchenSlot = registry.slots.get(progress.current_slot_id)
	if slot == null or not is_instance_valid(slot.marker) or slot.config.slot_kind != SlotConfig.Kind.DRAINING_RACK or slot.state == null or slot.state != state.slots.get(slot.config.slot_id) or slot.state.slot_id != slot.config.slot_id or slot.state.slot_kind != slot.config.slot_kind:
		return false
	if registry.find_occupied_slot(id) != slot or not slot.accepts(dish.dish_type) or not dish.global_transform.is_equal_approx(slot.get_pose()):
		return false
	var size: Vector3 = _dish_sizes.get(id, Vector3.ZERO)
	var limit: Vector3 = slot.config.maximum_dish_size
	return size.x > 0.0 and size.y > 0.0 and size.z > 0.0 and limit.is_finite() and size.x <= limit.x and size.y <= limit.y and size.z <= limit.z

## Current qualification only. No history, counter mutation, rewards or snapshots.
func is_dish_completed(id: StringName) -> bool:
	var progress: DishState = _dish_progress(id)
	return progress != null and progress.meets_cleanliness_requirement() and is_dish_racked(id)

## Live calculation only; no completion history, result lock or reward mutation.
## First-completion eligibility is supplied by the later settlement/progress flow.
func get_rinsing_preview() -> Dictionary:
	if state == null or initial_order == null or state.order_id != initial_order.order_id or initial_order.items.is_empty():
		return {}
	var items: Array[Dictionary] = []
	var foam_total: float = 0.0
	for item: OrderItemConfig in initial_order.items:
		var progress: DishState = _dish_progress(item.instance_id)
		if progress == null:
			return {}
		var foam: float = progress.get_foam_fraction()
		if not is_finite(foam):
			return {}
		foam_total += foam
		items.append({"id": item.instance_id, "score": (1.0 - foam) * 100.0})
	var average_foam: float = foam_total / items.size()
	var base: int = initial_order.base_reward
	var bonus: int = initial_order.first_completion_bonus
	var first_total: int = base + bonus
	# Subtract the proportional loss before flooring, preserving exact full/zero
	# rewards and avoiding cancellation in (1 - 0.9) * 100 at integer boundaries.
	var regular_points: int = floori(base - base * average_foam)
	var first_points: int = floori(first_total - first_total * average_foam)
	return {"items": items, "score": (1.0 - average_foam) * 100.0, "base": base, "first_bonus": bonus, "regular_points": regular_points, "first_points": first_points, "regular_deduction": base - regular_points, "first_deduction": first_total - first_points}

func is_settled() -> bool:
	return player_progress.has_result(_attempt_id)

## Always return a copy; neither UI nor callers can edit the committed receipt.
func get_settlement_result() -> Dictionary:
	return player_progress.get_result(_attempt_id)

func settle_order() -> Dictionary:
	if is_settled():
		return get_settlement_result()
	if _replacement_pending or not is_inside_tree() or confirmation.is_open():
		return {}
	# Authorize from current originals, not the last displayed request or percent.
	var info: Dictionary = get_order_info()
	if not info.ready or info.rinsing.is_empty() or not is_finite(state.elapsed_seconds) or state.elapsed_seconds < 0.0:
		return {}
	var items: Array[Dictionary] = []
	var clean_total: float = 0.0
	for item: Dictionary in info.items:
		var dish_progress: DishState = _dish_progress(item.id)
		var cleanliness: float = dish_progress.get_cleanliness()
		clean_total += cleanliness
		items.append({"id": item.id, "name": item.name, "cleanliness": cleanliness, "foam": dish_progress.get_foam_fraction()})
	return player_progress.apply_result(_attempt_id, {"order_id": initial_order.order_id, "title": info.title, "completed": info.completed, "total": info.total, "elapsed_seconds": state.elapsed_seconds, "average_cleanliness": clean_total / items.size(), "items": items, "rinsing": info.rinsing})

## Fresh read-only values shared by the paper, panel and request validation.
func get_order_info() -> Dictionary:
	var items: Array[Dictionary] = []
	var missing: PackedStringArray = []
	var completed: int = 0
	if state == null or initial_order == null or state.order_id != initial_order.order_id:
		missing.append("订单状态未知，无法确认结算条件。")
	else:
		for item: OrderItemConfig in initial_order.items:
			var progress: DishState = _dish_progress(item.instance_id)
			var dish: DishBody = _order_dishes.get(item.instance_id)
			var title: String = dish.display_name if is_instance_valid(dish) else str(item.instance_id)
			var qualified: bool = progress != null and progress.meets_cleanliness_requirement()
			var racked: bool = is_dish_racked(item.instance_id)
			var location: String = "未有效入架"
			if racked:
				location = "已入架"
			elif progress == null:
				location = "状态未知"
			elif progress.is_held:
				location = "手持中 · 未入架"
			elif dish.location == DishBody.Location.WORLD:
				location = "临时放置 · 未入架"
			elif progress.current_slot_id == item.initial_slot_id:
				location = "待洗区 · 未入架"
			var reasons: PackedStringArray = []
			if progress == null:
				reasons.append("状态未知，请检查餐具")
			else:
				if not qualified:
					reasons.append("清洁度未达标（要求实际至少95%）")
				if not racked:
					reasons.append("尚未有效入架")
			if not reasons.is_empty():
				missing.append(title + "：" + "；".join(reasons))
			completed += int(qualified and racked)
			items.append({"id": item.instance_id, "name": title, "cleanliness": progress.get_cleanliness_percent() if progress != null else -1, "foam": progress.get_foam_percent() if progress != null else -1, "qualified": qualified, "racked": racked, "location": location})
	return {"title": initial_order.display_name if initial_order != null else "订单未知", "items": items, "completed": completed, "total": items.size(), "missing": missing, "ready": not items.is_empty() and missing.is_empty(), "rinsing": get_rinsing_preview(), "settled": is_settled()}

func get_completed_count() -> int:
	var completed: int = 0
	if state != null:
		for item: OrderItemConfig in initial_order.items:
			completed += int(is_dish_completed(item.instance_id))
	return completed

func _physics_process(delta: float) -> void:
	if state != null and not is_settled():
		state.elapsed_seconds += delta

func _show_errors() -> void:
	if is_instance_valid(_error_label):
		_error_label.text = "\n".join(last_errors)
		_error_label.visible = not last_errors.is_empty()

func start_order(config: OrderConfig) -> bool:
	if _replacement_pending or not is_inside_tree() or confirmation.is_open():
		return false
	if not player_progress.is_order_unlocked(config):
		last_errors = PackedStringArray(["请先完成教学，或在暂停菜单跳过教学。"])
		_show_errors()
		return false
	var candidate: Preparation = _prepare(config)
	last_errors = candidate.errors.duplicate()
	_show_errors()
	if not candidate.is_valid():
		return false
	if not is_settled():
		return confirmation.request(&"start", config)
	return _start_prepared_order(config, candidate)

func _start_prepared_order(config: OrderConfig, candidate: Preparation) -> bool:
	var next := (load(GAME_SCENE) as PackedScene).instantiate() as Node3D
	next.initial_order = config
	next._prepared = candidate
	next.player_progress = player_progress
	_replacement_pending = true
	call_deferred("_replace_with", next)
	return true

func skip_tutorial() -> bool:
	var router := get_node("GameInput") as GameInput
	if _replacement_pending or not is_inside_tree() or confirmation.is_open() or state == null or initial_order.order_id != FIRST_WASH.order_id or is_settled() or not router.interface_open or router.orders_open:
		return false
	# Validate the destination before changing access or abandoning this attempt.
	var candidate: Preparation = _prepare(AFTER_BREAKFAST)
	last_errors = candidate.errors.duplicate()
	_show_errors()
	if not candidate.is_valid():
		return false
	return confirmation.request(&"skip", AFTER_BREAKFAST)

func _confirm_order_action(action: StringName, config: OrderConfig) -> bool:
	if not confirmation.is_open() or _replacement_pending or not is_inside_tree() or is_settled():
		return false
	if action == &"menu":
		return _return_to_menu()
	if action == &"skip":
		if state == null or initial_order.order_id != FIRST_WASH.order_id or config != AFTER_BREAKFAST:
			return false
	elif action != &"start" or not player_progress.is_order_unlocked(config):
		last_errors = PackedStringArray(["该订单尚未解锁。"])
		return false
	# Requery at confirmation; an earlier preflight is not execution authority.
	var candidate: Preparation = _prepare(config)
	last_errors = candidate.errors.duplicate()
	_show_errors()
	if not candidate.is_valid():
		return false
	if action == &"skip":
		player_progress.skip_tutorial()
	return _start_prepared_order(config, candidate)

func restart_order() -> bool:
	return start_order(initial_order)

func get_next_order() -> OrderConfig:
	for index: int in ORDER_LIST.size() - 1:
		if initial_order != null and ORDER_LIST[index].order_id == initial_order.order_id:
			var next: OrderConfig = ORDER_LIST[index + 1]
			return next if player_progress.is_order_unlocked(next) else null
	return null

func start_next_order() -> bool:
	var next: OrderConfig = get_next_order()
	return is_settled() and next != null and start_order(next)

func return_to_menu() -> bool:
	if _replacement_pending or not is_inside_tree() or confirmation.is_open():
		return false
	if not is_settled():
		return confirmation.request(&"menu")
	return _return_to_menu()

func _return_to_menu() -> bool:
	var menu := (load(MENU_SCENE) as PackedScene).instantiate() as Node3D
	menu.player_progress = player_progress
	menu.selected_order = initial_order
	_replacement_pending = true
	call_deferred("_replace_with", menu)
	return true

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
