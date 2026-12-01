extends CanvasLayer

const SoapBottle = preload("res://Scripts/Tools/soap_bottle.gd")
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
@onready var cleanliness: Label = $Cleanliness
@onready var water: FaucetWater = get_node(water_path) as FaucetWater if not water_path.is_empty() else null

var _message_time_left: float = 0.0

func _ready() -> void:
	game_input.mode_changed.connect(_refresh)
	resume_button.pressed.connect(_resume)
	if not targeting_path.is_empty():
		var targeting := get_node(targeting_path) as DishTargeting
		targeting.target_changed.connect(_show_target)
		targeting.slot_changed.connect(_show_slot)
		targeting.tool_changed.connect(_show_tool)
		targeting.faucet_changed.connect(_show_faucet)
		targeting.water_changed.connect(_show_water)
		targeting.soap_changed.connect(_show_soap)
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
	if _message_time_left > 0.0:
		_message_time_left = maxf(_message_time_left - delta, 0.0)
		if _message_time_left == 0.0:
			_refresh_inventory()

func _refresh_cleanliness() -> void:
	cleanliness.visible = false
	cleanliness.text = ""
	if carry == null or game_input.interface_open:
		return
	var lines: Array[String] = []
	if carry.selected_dish != null:
		lines.append(_dish_cleanliness(carry.selected_dish, "当前"))
	if not targeting_path.is_empty():
		var target: DishBody = (get_node(targeting_path) as DishTargeting).current_dish
		if target != null and target != carry.selected_dish:
			lines.append(_dish_cleanliness(target, "目标"))
	cleanliness.text = "\n".join(lines)
	cleanliness.visible = not lines.is_empty()

func _dish_cleanliness(dish: DishBody, role: String) -> String:
	var state: DishState = carry.get_dish_state(dish)
	var prefix: String = "%s（%s） · 清洁度 " % [dish.display_name, role]
	if state == null:
		return prefix + "未知 · 无法确认达标"
	return prefix + "%d%% · %s（入架要求 95%%）" % [state.get_cleanliness_percent(), "已达标" if state.meets_cleanliness_requirement() else "未达标"] + (" · 已施液" if state.detergent_applied else " · 未施液")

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
	if game_input.interface_open or game_input.hand_mode in [GameInput.HandMode.CLOSE_UP, GameInput.HandMode.TRANSITION]:
		_message_time_left = 0.0
	crosshair.visible = not game_input.interface_open and game_input.hand_mode not in [GameInput.HandMode.CLOSE_UP, GameInput.HandMode.TRANSITION]
	menu.visible = game_input.interface_open
	_refresh_inventory()
	if not targeting_path.is_empty():
		var targeting := get_node(targeting_path) as DishTargeting
		if targeting.current_soap != null and game_input.hand_mode != GameInput.HandMode.SOAP_BOTTLE:
			_show_soap(targeting.current_soap)
		else:
			_show_water(targeting.current_water)
	if menu.visible:
		resume_button.grab_focus()
	else:
		resume_button.release_focus()

func _resume() -> void:
	game_input.set_interface_open(false)
