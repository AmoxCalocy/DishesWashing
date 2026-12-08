extends Node
## Per-attempt guidance observes successful original actions, never changes progress.

const Carry = preload("res://Scripts/Dishes/dish_carry.gd")
const Player = preload("res://Scripts/Player/player_controller.gd")
const Washing = preload("res://Scripts/Dishes/dish_washing.gd")
const Soap = preload("res://Scripts/Tools/soap_application.gd")

enum Step { WALK, LOOK, PICKUP, DROP, RACK_LOOK, FAUCET, WET, SOAP_PICKUP, DOSE, SOAP_RETURN, WORLD_WIPE, CLOSE, RESIDUE, OIL, ROTATE, CLEAN_ALL, FOAM, RACK, SETTLE, DONE }

const LESSONS: Array[Array] = [
	["走动一下", "按 WASD 在厨房移动，走近操作台。柜体和台面会挡住行走；Esc 菜单可跳过教学。"],
	["看看周围", "松开鼠标按键，直接移动鼠标看向托盘、水槽和右侧沥水架。"],
	["拿起餐盘", "走近左侧托盘，用准星瞄准餐盘，按 E 或点击左键拿起。"],
	["让餐盘自然落下", "看向水槽里的空处，按 G 松手。餐具会受重力下落，还能重新拿起。"],
	["认识固定架位", "走近右侧沥水架，看向空架位。只有这里固定放置；餐具洗到实际95%后才能入架。"],
	["开启水龙头", "准星对准水龙头把手，按 E 开水。左键不会切换把手。"],
	["润湿海绵", "瞄准海绵按 E 拿起，再对准归位水流按住左键，让海绵接触水流。"],
	["拿起洗洁精瓶", "先按 E 归回海绵，再瞄准绿色洗洁精瓶按 E 拿起；拿瓶时需要空手。"],
	["向餐盘施液", "走近已松开的餐盘，瞄准表面点击一次左键泵压，等洗洁精实际喷到餐盘。"],
	["归回泵瓶", "靠近并看得到泵瓶原位，按 E 归回。接下来再拿海绵，不同时拿瓶和餐盘。"],
	["试试普通擦洗", "拿湿海绵，对准已放置餐盘的污渍，重新按住左键擦洗。"],
	["进入近距离", "同时拿着餐盘和海绵后，按 F 进入近距离；玩家和镜头保持原位。"],
	["冲掉一处残渣", "使用喷头，重新按住左键冲掉餐盘上的一处食物残渣。开水且水流真正接触才有效。"],
	["擦掉一处油渍", "换湿海绵，重新按住左键并移动鼠标，擦掉一处油渍。洗洁精资格对同一餐盘持续有效。"],
	["翻转餐盘", "重新按住中键反向拖动，或松开后再按 Q / E 旋转，查看盘背；旋转后须重新按左键操作。"],
	["清洗正反两面", "检查盘面和盘背，冲残渣、擦油渍，直到整件清洁度至少95%。"],
	["冲净泡沫", "换喷头，重新按住左键，翻转餐盘把各处泡沫冲净。"],
	["放入沥水架", "近距离先按 F 返回。拿着餐盘走近沥水架，准星对准空架位，按 G 固定放入。"],
	["完成这张订单", "按 Tab 或走近白板按 E 查看详情，点击“完成订单”，进入最终结算。"],
]

var step: Step = Step.WALK
var panel: PanelContainer
var heading: Label
var title: Label
var detail: Label
var session: Node3D
var carry: Carry
var player: Player
var router: GameInput
var dish: DishBody
var _entered_frame: int = -1
var _distance: float = 0.0
var _look_angle: float = 0.0
var _practice_seconds: float = 0.0
var _rotation_angle: float = 0.0
var _wash_armed: bool = false
var _wet_armed: bool = false
var _rotation_armed: bool = false
var _close_armed: bool = false
var _rack_look_armed: bool = false
var _last_mode: GameInput.HandMode

func _ready() -> void:
	process_physics_priority = 5
	session = get_parent() as Node3D
	carry = session.get_node("DishCarry") as Carry
	player = session.get_node("Player") as Player
	router = carry.game_input
	dish = session._order_dishes[session.initial_order.items[0].instance_id]
	_build_hint()
	player.walked.connect(_on_walked)
	player.looked.connect(_on_looked)
	carry.item_picked_up.connect(_on_pickup)
	carry.item_returned.connect(_on_return)
	carry.dish_released.connect(_on_release)
	carry.dish_rotated.connect(_on_rotate)
	carry.sponge_wetted.connect(_on_wet)
	(session.get_node("SoapApplication") as Soap).dose_applied.connect(_on_dose)
	(session.get_node("DishWashing") as Washing).washed.connect(_on_washed)
	carry.water.faucet.state_changed.connect(_on_faucet)
	router.command_requested.connect(_on_command)
	router.rotation_axis_changed.connect(_on_axis)
	router.mode_changed.connect(_on_mode)
	session.order_interface.settlement_requested.connect(_on_settlement)
	_entered_frame = Engine.get_physics_frames()
	_last_mode = router.hand_mode
	_refresh_hint()

func _build_hint() -> void:
	panel = PanelContainer.new()
	panel.name = "TutorialHint"
	panel.custom_minimum_size.x = 620.0
	panel.theme = session.get_node("GameHUD/HandStatus").theme
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	panel.offset_left = -310.0
	panel.offset_right = 310.0
	panel.offset_top = 24.0
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.04, 0.09, 0.075, 0.88)
	style.border_width_left = 3
	style.border_color = Color(1.0, 0.86, 0.5)
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 12
	style.content_margin_bottom = 12
	panel.add_theme_stylebox_override("panel", style)
	session.get_node("GameHUD").add_child(panel)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 6)
	panel.add_child(rows)
	rows.minimum_size_changed.connect(panel.reset_size)
	heading = Label.new()
	heading.add_theme_font_size_override("font_size", 18)
	heading.add_theme_color_override("font_color", Color(1.0, 0.86, 0.5))
	rows.add_child(heading)
	title = Label.new()
	title.add_theme_font_size_override("font_size", 24)
	rows.add_child(title)
	detail = Label.new()
	detail.add_theme_font_size_override("font_size", 20)
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rows.add_child(detail)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for control: Control in panel.find_children("*", "Control", true, false):
		control.mouse_filter = Control.MOUSE_FILTER_IGNORE

func _can_observe() -> bool:
	return is_inside_tree() and not get_tree().paused and not router.interface_open and not session._replacement_pending and not session.is_settled() and Engine.get_physics_frames() > _entered_frame

func _advance() -> void:
	step = (step + 1) as Step
	_entered_frame = Engine.get_physics_frames()
	_practice_seconds = 0.0
	_rotation_angle = 0.0
	_wash_armed = false
	_wet_armed = false
	_rotation_armed = false
	_close_armed = false
	_rack_look_armed = false
	_refresh_hint()

func _state() -> DishState:
	return session._dish_progress(dish.instance_id)

func _remaining(kind: StainRegionConfig.Kind) -> float:
	var state: DishState = _state()
	if state == null:
		return INF
	var amount: float = 0.0
	for region: StainRegionState in state.stain_regions.values():
		if region.stain_type == kind:
			amount += region.remaining_amount
	return amount

func _on_walked(distance: float) -> void:
	if step == Step.WALK and _can_observe():
		_distance += distance
		if _distance >= 0.3:
			_advance()

func _on_looked(angle: float) -> void:
	if not _can_observe():
		return
	if step == Step.LOOK:
		_look_angle += angle
		if _look_angle >= 0.18:
			_advance()
	elif step == Step.RACK_LOOK:
		_rack_look_armed = true

func _on_pickup(item: Node3D) -> void:
	if not _can_observe():
		return
	if (step == Step.PICKUP and item == dish and _state() != null and _state().is_held) or (step == Step.SOAP_PICKUP and item == carry.held_soap() and carry.held_soap() != null):
		_advance()

func _on_release(item: DishBody, racked: bool) -> void:
	if item != dish or not _can_observe():
		return
	if (step == Step.DROP and not racked and dish.location == DishBody.Location.WORLD) or (step == Step.RACK and racked and session.is_dish_racked(dish.instance_id)):
		_advance()

func _on_faucet() -> void:
	if step == Step.FAUCET and _can_observe() and carry.water.faucet.state.faucet_is_on:
		_advance()

func _on_wet() -> void:
	if step == Step.WET and _wet_armed and _can_observe() and carry.wetting_contact_active and carry.water.faucet.state.sponge_is_wet:
		_advance()

func _on_dose(item: DishBody) -> void:
	if step == Step.DOSE and item == dish and _can_observe() and _state() != null and _state().detergent_applied:
		_advance()

func _on_return(item: Node3D) -> void:
	if step == Step.SOAP_RETURN and _can_observe() and item == session.get_node("WorldCleaningTools").soap_bottle and carry.held_soap() == null:
		_advance()

func _on_command(command: StringName, pressed: bool) -> void:
	if not _can_observe():
		return
	if command == &"use_tool":
		_wash_armed = pressed
	elif command == &"wet_sponge":
		_wet_armed = pressed
	elif command == &"rotate_dish":
		_rotation_armed = pressed
	elif command == &"toggle_close" and pressed and step == Step.CLOSE:
		_close_armed = true

func _on_axis(axis: float) -> void:
	if _can_observe():
		_rotation_armed = axis != 0.0

func _on_mode() -> void:
	if router.interface_open or router.hand_mode != _last_mode:
		_wash_armed = false
		_wet_armed = false
		_rotation_armed = false
	if router.interface_open:
		_close_armed = false
	_last_mode = router.hand_mode
	_refresh_hint()

func _on_rotate(item: DishBody, radians: float) -> void:
	if step == Step.ROTATE and item == dish and _rotation_armed and _can_observe():
		_rotation_angle += radians
		if _rotation_angle >= 0.65:
			_advance()

func _on_washed(item: DishBody, region: StainRegionConfig, tool: ToolState.Tool, seconds: float) -> void:
	if item != dish or not _wash_armed or not _can_observe() or seconds <= 0.0 or _state() == null:
		return
	var state: DishState = _state()
	var progress: StainRegionState = state.stain_regions[region.region_id]
	match step:
		Step.WORLD_WIPE:
			if tool == ToolState.Tool.SPONGE and router.hand_mode == GameInput.HandMode.CARRYING and not state.is_held:
				_practice_seconds += seconds
				if _practice_seconds >= 0.12:
					_advance()
		Step.RESIDUE, Step.OIL:
			var matches: bool = (step == Step.RESIDUE and tool == ToolState.Tool.SPRAYER and region.stain_type == StainRegionConfig.Kind.FOOD_RESIDUE) or (step == Step.OIL and tool == ToolState.Tool.SPONGE and region.stain_type == StainRegionConfig.Kind.OIL)
			if matches and progress.remaining_amount == 0.0:
				_advance()
		Step.CLEAN_ALL:
			if state.meets_cleanliness_requirement():
				_advance()
		Step.FOAM:
			if tool == ToolState.Tool.SPRAYER and state.get_foam_fraction() == 0.0:
				_advance()

func _physics_process(_delta: float) -> void:
	if _can_observe():
		if step == Step.RACK_LOOK and _rack_look_armed:
			var slot: KitchenSlot = carry.registry.find_placement_slot(carry.camera, carry.targeting.query_surface(), carry.targeting.excluded_bodies, carry.targeting.interaction_distance)
			if slot != null and slot.accepts(dish.dish_type):
				_advance()
		elif step == Step.CLOSE and _close_armed and router.hand_mode == GameInput.HandMode.CLOSE_UP and carry.selected_dish == dish and carry.held_tool() != null:
			_advance()
		elif _wash_armed and carry.contact_active and carry.contact_dish == dish and _state() != null:
			# Already completed early? Require a fresh validated action on the
			# original surface, rather than replaying an old state or forcing dirt back.
			var spray: bool = carry.held_tool() == carry.water.sprayer and carry.water.flowing and carry.water.flow_mode == FaucetWater.FlowMode.HELD
			var sponge: bool = carry.held_tool() != null and carry.held_tool().tool_kind == ToolState.Tool.SPONGE and carry.water.faucet.state.sponge_is_wet and _state().detergent_applied and carry.sponge_scrub_delta > 0.0
			if (step == Step.RESIDUE and spray and _remaining(StainRegionConfig.Kind.FOOD_RESIDUE) == 0.0) or (step == Step.OIL and sponge and _remaining(StainRegionConfig.Kind.OIL) == 0.0) or (step == Step.CLEAN_ALL and (spray or sponge) and _state().meets_cleanliness_requirement()) or (step == Step.FOAM and spray and _state().get_foam_fraction() == 0.0):
				_advance()
	_refresh_hint()

func _on_settlement() -> void:
	if step == Step.SETTLE and session.is_settled() and not session._replacement_pending:
		_advance()

func _wash_hint(kind: ToolState.Tool, goal: String) -> String:
	var tool: CleaningTool = carry.held_tool()
	var name: String = "海绵" if kind == ToolState.Tool.SPONGE else "喷头"
	if carry.held_soap() != null:
		return "先靠近原位，按 E 归回洗洁精瓶。"
	if tool == null or tool.tool_kind != kind:
		if router.hand_mode == GameInput.HandMode.CLOSE_UP:
			return "先按 F 返回搬运，再按 E 归回当前工具，瞄准%s按 E 拿取。" % name
		return "先按 E 归回手中工具，再瞄准%s按 E 拿取。" % name if tool != null else "瞄准%s按 E 拿取。" % name
	if kind == ToolState.Tool.SPONGE and not carry.water.faucet.state.sponge_is_wet:
		return "海绵仍是干的：先返回普通模式，E 开水，对准归位水流按住左键润湿。"
	if kind == ToolState.Tool.SPRAYER and not carry.water.faucet.state.faucet_is_on:
		return "先返回普通模式，准星对准把手按 E 开水，再使用喷头。"
	if carry.selected_dish == dish and router.hand_mode == GameInput.HandMode.CARRYING:
		return "已同时拿着餐盘和工具，按 F 进入近距离再操作。"
	return goal

func _refresh_hint() -> void:
	panel.visible = step != Step.DONE and not router.interface_open and not session.is_settled()
	if not panel.visible:
		return
	heading.text = "新手教学 · %d/%d" % [step + 1, Step.DONE]
	title.text = LESSONS[step][0]
	var body: String = LESSONS[step][1]
	match step:
		Step.PICKUP:
			if carry.held_soap() != null:
				body = "先靠近原位按 E 归回泵瓶，再拿餐盘。"
			elif carry.selected_dish == dish:
				body = "餐盘已在手中：先对准空处按 G 松手，再瞄准它按 E 拿起，完成拿取练习。"
			elif dish.location == DishBody.Location.WORLD:
				body = "走近刚才松开的餐盘，准星对准它，按 E 或点击左键拿起。"
		Step.FAUCET:
			if carry.water.faucet.state.faucet_is_on:
				body = "水已开着：对准把手按 E 关闭，再按 E 开启，确认把手操作。"
		Step.SOAP_PICKUP:
			if carry.selected_dish != null:
				body = "先对准空处按 G 松开餐盘，并按 E 归回工具，再空手拿绿色泵瓶。"
			elif carry.held_soap() != null:
				body = "泵瓶已在手中：靠近原位按 E 归回，再瞄准它按 E 拿起，完成拿瓶练习。"
		Step.WET:
			if carry.held_soap() != null:
				body = "先靠近原位按 E 归回泵瓶，再拿海绵。"
			elif carry.held_tool() != null and carry.held_tool().tool_kind != ToolState.Tool.SPONGE:
				body = "先按 E 归回当前工具，再拿海绵，对准归位水流按住左键润湿。"
			elif carry.water.faucet.state.sponge_is_wet:
				body = "海绵已经湿润：再对准归位水流按住左键接触，完成润湿练习。"
		Step.DOSE:
			if carry.held_soap() == null:
				body = "先松开餐盘、归回工具，再空手拿泵瓶，走近已放置的餐盘点击左键施液。"
		Step.SOAP_RETURN:
			if carry.held_soap() == null:
				body = "泵瓶已经归位：再拿起它，然后靠近原位按 E 归回，完成归位练习。"
		Step.WORLD_WIPE:
			body = "普通擦洗需要已放置餐盘：先对准空处按 G 松手，再用湿海绵对准表面重新按住左键。" if carry.selected_dish == dish else _wash_hint(ToolState.Tool.SPONGE, body)
		Step.OIL:
			if _remaining(StainRegionConfig.Kind.OIL) == 0.0:
				body = "油渍已经清除：用湿海绵重新按住左键并在餐盘表面移动，完成擦洗练习。"
			body = _wash_hint(ToolState.Tool.SPONGE, body)
		Step.RESIDUE, Step.FOAM:
			if step == Step.RESIDUE and _remaining(StainRegionConfig.Kind.FOOD_RESIDUE) == 0.0:
				body = "残渣已经冲净：用喷头重新按住左键冲洗餐盘表面，完成冲洗练习。"
			elif step == Step.FOAM and _state() != null and _state().get_foam_fraction() == 0.0:
				body = "泡沫已经冲净：用喷头重新按住左键冲洗餐盘表面，完成冲净练习。"
			body = _wash_hint(ToolState.Tool.SPRAYER, body)
		Step.CLOSE:
			if carry.held_soap() != null:
				body = "先归回泵瓶，再拿餐盘和海绵或喷头，按 F 进入。"
			elif router.hand_mode == GameInput.HandMode.CLOSE_UP:
				body = "已经在近距离：先按 F 返回，再按 F 进入，完成模式切换练习。"
			elif carry.held_tool() == null:
				body = "先拿海绵或喷头；瞄准餐盘按 E 拿到另一手，再按 F。"
			elif carry.selected_dish != dish:
				body = "保持工具在手，瞄准餐盘按 E 拿到另一手，再按 F。"
		Step.CLEAN_ALL:
			body = _wash_hint(ToolState.Tool.SPRAYER if _remaining(StainRegionConfig.Kind.FOOD_RESIDUE) > 0.0 else ToolState.Tool.SPONGE, "翻转检查正反面，重新按住左键清洗，整件清洁度至少95%才达标。")
			if _state() != null and _state().meets_cleanliness_requirement():
				var kind: ToolState.Tool = carry.held_tool().tool_kind if carry.held_tool() != null else ToolState.Tool.SPONGE
				body = _wash_hint(kind, "餐盘已经达标：重新按住左键，用工具接触表面确认，再冲净泡沫。")
		Step.RACK:
			if session.is_dish_racked(dish.instance_id):
				body = "餐盘已在架上：E 拿起后，再对准空架位按 G，完成固定放置练习。"
	if router.hand_mode == GameInput.HandMode.CLOSE_UP and step in [Step.WALK, Step.LOOK, Step.PICKUP, Step.DROP, Step.RACK_LOOK, Step.FAUCET, Step.WET, Step.SOAP_PICKUP, Step.WORLD_WIPE]:
		body = "先按 F 返回搬运。" + body
	if detail.text != body:
		detail.text = body
		panel.reset_size()
