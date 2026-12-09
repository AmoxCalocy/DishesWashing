extends CanvasLayer

const SoapBottle = preload("res://Scripts/Tools/soap_bottle.gd")
const DishStatus = preload("res://Scripts/UI/dish_status.gd")
@export var input_path: NodePath
@export var targeting_path: NodePath
@export var carry_path: NodePath
@export var faucet_path: NodePath
@export var water_path: NodePath

@onready var game_input: GameInput = get_node(input_path) as GameInput
@onready var crosshair: Control = $Crosshair
@onready var menu: Control = $Menu
@onready var resume_button: Button = $Menu/Center/Panel/Margin/Rows/Resume
@onready var target_name: Label = $Crosshair/TargetName
@onready var carry: DishCarry = get_node(carry_path) as DishCarry if not carry_path.is_empty() else null
@onready var hand_status: Label = $HandStatus
@onready var hand_hint: Label = $HandHint
@onready var cleanliness: VBoxContainer = $Cleanliness
@onready var current_status: DishStatus = $Cleanliness/Current
@onready var target_status: DishStatus = $Cleanliness/Target
@onready var contact_status: Label = $ContactStatus
@onready var tool_aim: Control = $ToolAim
@onready var water: FaucetWater = get_node(water_path) as FaucetWater if not water_path.is_empty() else null

var _message_time_left: float = 0.0
var _tool_cursor: Vector2
var _previous_mode: int = -1

func _ready() -> void:
	game_input.mode_changed.connect(_refresh)
	game_input.tool_cursor_moved.connect(func(position: Vector2) -> void: _tool_cursor = position)
	resume_button.pressed.connect(_resume)
	if not targeting_path.is_empty():
		var targeting := get_node(targeting_path) as DishTargeting
		targeting.target_changed.connect(_show_target)
		targeting.slot_changed.connect(_show_slot)
		targeting.tool_changed.connect(_show_tool)
		targeting.faucet_changed.connect(_show_faucet)
		targeting.water_changed.connect(_show_water)
		targeting.soap_changed.connect(_show_soap)
		targeting.board_changed.connect(_show_board)
	if not faucet_path.is_empty():
		(get_node(faucet_path) as FaucetSwitch).state_changed.connect(_on_faucet_state_changed)

	if carry != null:
		carry.inventory_changed.connect(_on_inventory_changed)
		carry.message_requested.connect(_show_message)
	_refresh()

func _show_target(dish: DishBody) -> void:
	target_name.visible = dish != null
	target_name.text = dish.display_name if dish != null else ""
	if dish != null and carry != null and carry.held_tool() != null:
		target_name.text += " · 按住左键操作" + (" · E 拿取" if carry.free_hand() >= 0 else "")
	elif dish != null and game_input.hand_mode == GameInput.HandMode.SOAP_BOTTLE:
		target_name.text += " · 左键单次施液"

func _show_slot(slot: KitchenSlot) -> void:
	if slot != null:
		target_name.visible = true
		target_name.text = slot.config.display_name
	else:
		var targeting := get_node(targeting_path) as DishTargeting
		_show_target(targeting.current_dish)

func _show_tool(tool: CleaningTool) -> void:
	if tool != null:
		target_name.visible = true
		target_name.text = _tool_name(tool) + " · E 归回手中工具" if carry != null and carry.held_tool() != null else "左键 / E 拿取" + _tool_name(tool)
		if game_input.hand_mode == GameInput.HandMode.SOAP_BOTTLE:
			target_name.text = _tool_name(tool) + " · 请先归位泵瓶"
	else:
		var targeting := get_node(targeting_path) as DishTargeting
		_show_target(targeting.current_dish)
		if targeting.current_slot != null:
			_show_slot(targeting.current_slot)

func _show_message(message: String) -> void:
	_message_time_left = 2.0
	hand_hint.text = message

func _show_board(active: bool) -> void:
	if active:
		# Keep the centre of the physical paper readable, including during zoom.
		target_name.hide()
		target_name.text = ""
	else:
		_show_soap((get_node(targeting_path) as DishTargeting).current_soap)
	_refresh_inventory()

func _show_faucet(faucet: FaucetSwitch) -> void:
	if faucet != null:
		target_name.visible = true
		target_name.text = faucet.get_interaction_text()
		if game_input.hand_mode == GameInput.HandMode.SOAP_BOTTLE:
			target_name.text = "水龙头 · 请先归位泵瓶"
	else:
		var targeting := get_node(targeting_path) as DishTargeting
		_show_tool(targeting.current_tool)

func _on_faucet_state_changed() -> void:
	var targeting := get_node(targeting_path) as DishTargeting
	_refresh_inventory()
	if targeting.current_faucet != null:
		_show_faucet(targeting.current_faucet)
	elif targeting.current_water != null:
		_show_water(targeting.current_water)
	elif targeting.current_tool != null:
		_show_tool(targeting.current_tool)

func _tool_name(tool: CleaningTool) -> String:
	if tool.tool_kind == ToolState.Tool.SPONGE and water != null:
		return tool.display_name + ("（湿润）" if water.faucet.state.sponge_is_wet else "（干燥）")
	return tool.display_name

func _show_water(source: FaucetWater) -> void:
	if source == null:
		var targeting := get_node(targeting_path) as DishTargeting
		_show_faucet(targeting.current_faucet)
		return
	target_name.visible = true
	var tool: CleaningTool = carry.held_tool() if carry != null else null
	if tool != null and tool.tool_kind == ToolState.Tool.SPONGE:
		target_name.text = "水流 · 海绵已湿润" if source.faucet.state.sponge_is_wet else "水流 · 按住左键润湿海绵"
	else:
		target_name.text = "水流 · 拿起海绵后按住左键润湿"
	if game_input.hand_mode == GameInput.HandMode.SOAP_BOTTLE:
		target_name.text = "水流 · 请先归位泵瓶"

func _show_soap(bottle: SoapBottle) -> void:
	if bottle == null:
		var targeting := get_node(targeting_path) as DishTargeting
		_show_water(targeting.current_water)
		return
	target_name.visible = true
	target_name.text = bottle.display_name + (" · E 拿取" if game_input.hand_mode == GameInput.HandMode.EMPTY else " · 请先放下餐具并归回工具")

func _process(delta: float) -> void:
	if not get_tree().paused:
		_refresh_cleanliness()
		_refresh_contact_status()
		_refresh_tool_aim()
	if _message_time_left > 0.0:
		_message_time_left = maxf(_message_time_left - delta, 0.0)
		if _message_time_left == 0.0:
			_refresh_inventory()

func _refresh_cleanliness() -> void:
	cleanliness.visible = false
	current_status.hide()
	target_status.hide()
	if carry == null or game_input.interface_open:
		return
	if carry.selected_dish != null:
		current_status.show_dish(carry.selected_dish, "当前", carry.get_dish_state(carry.selected_dish))
	if not targeting_path.is_empty():
		var target: DishBody = (get_node(targeting_path) as DishTargeting).current_dish
		if target != null and target != carry.selected_dish:
			target_status.show_dish(target, "目标", carry.get_dish_state(target))
	cleanliness.visible = current_status.visible or target_status.visible

func _refresh_contact_status() -> void:
	contact_status.hide()
	contact_status.text = ""
	if carry == null or game_input.interface_open or not carry.is_using_tool() or carry.contact_dish == null:
		return
	# Read this frame's same first hit, including a stationary immersive sponge.
	# This read-only feedback never grants contact or cleaning credit.
	var dish: DishBody = carry.contact_dish
	var region: StainRegionConfig = dish.get_stain_region(carry.contact_point, carry.contact_normal)
	if region == null or not carry.camera.is_position_in_frustum(carry.contact_point):
		return
	var state: DishState = carry.get_dish_state(dish)
	var progress: StainRegionState = state.stain_regions.get(region.region_id) if state != null else null
	var clean: bool = false
	if progress == null or progress.region_id != region.region_id or progress.stain_type != region.stain_type:
		contact_status.text = "该处状态未知"
	else:
		clean = progress.remaining_amount <= 0.0
		contact_status.text = "该区域已洗净" if clean else ("该处仍有油渍" if region.stain_type == StainRegionConfig.Kind.OIL else "该处仍有残渣")
	contact_status.add_theme_color_override("font_color", Color(0.72, 0.96, 0.78) if clean else Color(0.98, 0.91, 0.73))
	contact_status.size = contact_status.get_combined_minimum_size()
	var point: Vector2 = carry.camera.unproject_position(carry.contact_point)
	point += Vector2(26.0, 26.0 if game_input.hand_mode == GameInput.HandMode.CLOSE_UP else 74.0)
	var viewport_size: Vector2 = get_viewport().get_visible_rect().size
	var excluded: Rect2 = _held_feedback_rect().grow(12.0)
	if Rect2(point, contact_status.size).intersects(excluded):
		point.x = excluded.end.x + 16.0
		if point.x + contact_status.size.x > viewport_size.x - 12.0:
			point.x = excluded.position.x - contact_status.size.x - 16.0
		if point.x < 12.0:
			point = Vector2(carry.camera.unproject_position(carry.contact_point).x, excluded.end.y + 16.0)
			if point.y + contact_status.size.y > viewport_size.y - 100.0:
				point.y = excluded.position.y - contact_status.size.y - 16.0
	contact_status.position = Vector2(clampf(point.x, 12.0, maxf(12.0, viewport_size.x - contact_status.size.x - 12.0)), clampf(point.y, 12.0, maxf(12.0, viewport_size.y - contact_status.size.y - 12.0)))
	contact_status.show()

func _held_feedback_rect() -> Rect2:
	var rect := Rect2()
	var first: bool = true
	for item: HandItem in carry.hands:
		if item == null or (item.node is DishBody and game_input.hand_mode != GameInput.HandMode.CLOSE_UP):
			continue
		for index in 8:
			var point: Vector2 = carry.camera.unproject_position(item.node.global_transform * item.bounds.get_endpoint(index))
			rect = Rect2(point, Vector2.ZERO) if first else rect.expand(point)
			first = false
	return rect

func _refresh_tool_aim() -> void:
	tool_aim.hide()
	if carry == null or game_input.interface_open or game_input.hand_mode != GameInput.HandMode.CLOSE_UP:
		return
	var tool: CleaningTool = carry.held_tool()
	if tool == null or tool.tool_kind != ToolState.Tool.SPONGE:
		return
	var point: Vector2 = carry.camera.unproject_position(carry.contact_point) if carry.contact_dish != null else _tool_cursor
	var viewport_size: Vector2 = get_viewport().get_visible_rect().size
	tool_aim.position = Vector2(clampf(point.x, 4.0, viewport_size.x - 4.0), clampf(point.y, 4.0, viewport_size.y - 4.0)) - Vector2(4.0, 4.0)
	tool_aim.show()

func _on_inventory_changed() -> void:
	_message_time_left = 0.0
	_refresh_inventory()

func _refresh_inventory() -> void:
	_refresh_cleanliness()
	hand_status.visible = carry != null and not game_input.interface_open
	hand_hint.visible = hand_status.visible
	if carry == null:
		return
	var names: Array[String] = []
	for item in carry.hands:
		if item == null:
			names.append("空")
		elif item.node is CleaningTool:
			names.append(_tool_name(item.node as CleaningTool))
		else:
			names.append(str(item.node.get("display_name")))
	if carry.selected_dish != null:
		names[carry.selected_dish_hand] += "（当前）"
	hand_status.text = "左手：%s    右手：%s" % names
	if _message_time_left > 0.0:
		return
	if not targeting_path.is_empty() and (get_node(targeting_path) as DishTargeting).current_board:
		hand_hint.text = "订单板 · Tab 查看订单 · 右键放大" if game_input.hand_mode == GameInput.HandMode.SOAP_BOTTLE else "订单板 · E / Tab 查看订单 · 右键放大"
		return
	if game_input.hand_mode == GameInput.HandMode.SOAP_BOTTLE:
		hand_hint.text = "左键单次施液 · WASD 移动 / 鼠标环顾 · 右键放大 · 原瓶位在画面内且 1.5 米内无遮挡时 E 归位"
	elif game_input.hand_mode == GameInput.HandMode.CLOSE_UP:
		hand_hint.text = ("左键按住操作喷头" if game_input.selected_tool == ToolState.Tool.SPRAYER else "左键按住并移动擦洗") + " · 中键拖动或 Q / E 旋转 · 滚轮调距 · F 返回搬运"
	elif game_input.hand_mode == GameInput.HandMode.TRANSITION:
		hand_hint.text = "正在切换视角"
	elif carry.held_dish != null and carry.held_tool() != null:
		hand_hint.text = "G 松手放下餐具 · 中键拖动旋转 · 按住左键操作餐具 · F 沉浸 · E 归回工具"
	elif carry.held_tool() != null:
		hand_hint.text = "按住左键操作餐具 · WASD 移动 / 鼠标瞄准 · E 拿取目标餐具，移开后 E 归回工具"
	elif carry.free_hand() < 0:
		hand_hint.text = "1 / 2 选择餐具 · 中键拖动旋转当前餐具 · G 松手放下 · E 拿取"
	elif carry.selected_dish != null:
		hand_hint.text = "G 松手放下餐具 · 中键拖动旋转 · 左键 / E 拿取 · 1 / 2 选择餐具"
	else:
		hand_hint.text = "瞄准餐具或清洗工具，左键 / E 拿取 · 泵瓶用 E 单独拿取"

func _refresh() -> void:
	if game_input.hand_mode == GameInput.HandMode.CLOSE_UP and _previous_mode != GameInput.HandMode.CLOSE_UP:
		_tool_cursor = get_viewport().get_visible_rect().size * 0.5
	_previous_mode = game_input.hand_mode
	if game_input.interface_open or game_input.hand_mode in [GameInput.HandMode.CLOSE_UP, GameInput.HandMode.TRANSITION]:
		_message_time_left = 0.0
	crosshair.visible = not game_input.interface_open and game_input.hand_mode not in [GameInput.HandMode.CLOSE_UP, GameInput.HandMode.TRANSITION]
	menu.visible = game_input.interface_open and not game_input.orders_open and not game_input.confirmation_open
	_refresh_inventory()
	_refresh_contact_status()
	_refresh_tool_aim()
	if not targeting_path.is_empty():
		var targeting := get_node(targeting_path) as DishTargeting
		if targeting.current_board:
			_show_board(true)
		elif targeting.current_soap != null and game_input.hand_mode != GameInput.HandMode.SOAP_BOTTLE:
			_show_soap(targeting.current_soap)
		else:
			_show_water(targeting.current_water)
	if menu.visible:
		resume_button.grab_focus()
	else:
		resume_button.release_focus()

func _resume() -> void:
	game_input.set_interface_open(false)
