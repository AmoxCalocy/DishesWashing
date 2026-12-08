extends Node
## One live read model for the screen and both original whiteboard faces.
## Requests validate current state; scores and rewards belong to final settlement.

signal settlement_requested

const INK := Color(0.13, 0.20, 0.17)

var session: Node3D
var router: GameInput
var panel: ColorRect
var title: Label
var summary: Label
var table: GridContainer
var feedback: Label
var request_button: Button
var close_button: Button
var task_panel: PanelContainer
var task_title: Label
var task_items: VBoxContainer
var paper_viewport: SubViewport
var paper_text: VBoxContainer
var paper: MeshInstance3D
var info: Dictionary = {}
var request_pending: bool = false
var _last_info: Dictionary = {}
var result_panel: ColorRect
var result_title: Label
var result_score: Label
var result_details: GridContainer
var result_points: Label
var result_balance: Label
var result_replay: Button
var result_next: Button
var result_menu: Button

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	session = get_parent() as Node3D
	router = session.get_node("GameInput") as GameInput
	_build_tasks()
	_build_panel()
	_build_result()
	_bind_paper()
	router.command_requested.connect(_on_command)
	router.mode_changed.connect(_sync_visibility)
	refresh()
	_sync_visibility()

func _label(text: String, font_size: int, parent: Node) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	parent.add_child(label)
	return label

func _build_tasks() -> void:
	task_panel = PanelContainer.new()
	task_panel.name = "OrderTasks"
	task_panel.theme = (session.get_node("GameHUD/HandStatus") as Label).theme
	task_panel.position = Vector2(24, 24)
	task_panel.custom_minimum_size.x = 350.0
	task_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.04, 0.07, 0.06, 0.58)
	style.border_width_left = 3
	style.border_color = Color(0.72, 0.86, 0.69)
	style.content_margin_left = 16.0
	style.content_margin_right = 18.0
	style.content_margin_top = 14.0
	style.content_margin_bottom = 14.0
	task_panel.add_theme_stylebox_override("panel", style)
	session.get_node("GameHUD").add_child(task_panel)
	var rows := VBoxContainer.new()
	rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rows.add_theme_constant_override("separation", 10)
	task_panel.add_child(rows)
	_label("当前任务", 18, rows).add_theme_color_override("font_color", Color(0.76, 0.86, 0.75))
	task_title = _label("", 26, rows)
	_label("将餐具洗净并放入沥水架", 18, rows)
	task_items = VBoxContainer.new()
	task_items.mouse_filter = Control.MOUSE_FILTER_IGNORE
	task_items.add_theme_constant_override("separation", 8)
	rows.add_child(task_items)
	_label("Tab 查看订单详情", 18, rows).add_theme_color_override("font_color", Color(0.76, 0.80, 0.76))

func _build_panel() -> void:
	panel = ColorRect.new()
	panel.name = "OrderPanel"
	panel.color = Color(0.04, 0.07, 0.06, 0.80)
	panel.theme = (session.get_node("GameHUD/HandStatus") as Label).theme
	session.get_node("GameHUD").add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	panel.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var box := PanelContainer.new()
	box.custom_minimum_size.x = minf(760.0, get_viewport().get_visible_rect().size.x - 32.0)
	center.add_child(box)
	var margin := MarginContainer.new()
	for edge: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + edge, 24)
	box.add_child(margin)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 12)
	margin.add_child(rows)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 24)
	rows.add_child(header)
	title = _label("", 30, header)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	summary = _label("", 20, header)
	table = GridContainer.new()
	table.columns = 4
	table.add_theme_constant_override("h_separation", 28)
	table.add_theme_constant_override("v_separation", 16)
	rows.add_child(table)
	feedback = _label("", 18, rows)
	feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 16)
	rows.add_child(buttons)
	request_button = Button.new()
	request_button.name = "RequestSettlement"
	request_button.custom_minimum_size = Vector2(300, 48)
	request_button.pressed.connect(func() -> void:
		if router.orders_open and panel.is_visible_in_tree():
			request_settlement()
	)
	buttons.add_child(request_button)
	close_button = Button.new()
	close_button.name = "Close"
	close_button.text = "返回（Tab / Esc）"
	close_button.custom_minimum_size = Vector2(220, 48)
	close_button.pressed.connect(func() -> void:
		if router.orders_open and panel.is_visible_in_tree():
			router.set_orders_open(false)
	)
	buttons.add_child(close_button)

func _build_result() -> void:
	result_panel = ColorRect.new()
	result_panel.name = "SettlementResult"
	result_panel.color = Color(0.04, 0.07, 0.06, 0.90)
	result_panel.theme = panel.theme
	session.get_node("GameHUD").add_child(result_panel)
	result_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	result_panel.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var box := PanelContainer.new()
	box.custom_minimum_size.x = minf(700.0, get_viewport().get_visible_rect().size.x - 32.0)
	center.add_child(box)
	var margin := MarginContainer.new()
	for edge: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + edge, 28)
	box.add_child(margin)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 14)
	margin.add_child(rows)
	_label("订单完成", 32, rows).add_theme_color_override("font_color", Color(0.72, 0.94, 0.75))
	result_title = _label("", 24, rows)
	result_score = _label("", 42, rows)
	result_details = GridContainer.new()
	result_details.columns = 2
	result_details.add_theme_constant_override("h_separation", 48)
	result_details.add_theme_constant_override("v_separation", 10)
	rows.add_child(result_details)
	result_points = _label("", 32, rows)
	result_points.add_theme_color_override("font_color", Color(1.0, 0.88, 0.57))
	result_balance = _label("", 18, rows)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 12)
	rows.add_child(actions)
	result_replay = Button.new()
	result_replay.text = "重玩本单"
	result_replay.pressed.connect(func() -> void:
		if result_panel.is_visible_in_tree() and session.is_settled():
			session.restart_order()
	)
	result_next = Button.new()
	result_next.pressed.connect(func() -> void:
		if result_panel.is_visible_in_tree() and not result_next.disabled:
			session.start_next_order()
	)
	result_menu = Button.new()
	result_menu.text = "返回主菜单"
	result_menu.pressed.connect(func() -> void:
		if result_panel.is_visible_in_tree() and session.is_settled():
			session.return_to_menu()
	)
	for button: Button in [result_replay, result_next, result_menu]:
		button.custom_minimum_size = Vector2(190, 44)
		actions.add_child(button)

func _show_result(result: Dictionary) -> void:
	result_title.text = result.title
	result_score.text = "冲洗评分 %.2f / 100" % result.score
	for child: Node in result_details.get_children():
		child.free()
	var seconds: int = floori(result.elapsed_seconds)
	for entry: Array in [["完成餐具", "%d/%d" % [result.completed, result.total]], ["用时", "%02d:%02d" % [floori(seconds / 60.0), seconds % 60]], ["平均清洁度", "%.1f%%" % (result.average_cleanliness * 100.0)], ["基础点数", "%d 点" % result.base_points], ["首次额外", "%d 点" % result.first_bonus], ["泡沫扣减", "−%d 点" % result.foam_deduction]]:
		_label(entry[0], 22, result_details)
		_label(entry[1], 22, result_details)
	result_points.text = "获得 %d 点" % result.awarded_points
	result_balance.text = "累计点数 %d" % result.total_points
	result_next.disabled = session.get_next_order() == null
	result_next.text = "已是最后一单" if result_next.disabled else "下一单"
	refresh()
	router.open_result()
	_sync_visibility()

func _bind_paper() -> void:
	var board: Node3D = session.get_node("Models/OrderWhiteboard")
	paper = board.find_child("Writing_Surface_Front", true, false) as MeshInstance3D
	# Reuse the existing real-triangle first-hit body, with no new hit volume.
	board.get_node("SurfaceCollision").set_meta(&"order_board", true)
	paper_viewport = SubViewport.new()
	paper_viewport.name = "OrderPaperViewport"
	paper_viewport.size = Vector2i(1400, 826)
	paper_viewport.disable_3d = true
	paper_viewport.gui_disable_input = true
	paper_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(paper_viewport)
	var background := ColorRect.new()
	background.size = Vector2(paper_viewport.size)
	background.color = Color(0.96, 0.97, 0.96)
	background.theme = panel.theme.duplicate()
	background.theme.set_color("font_color", "Label", INK)
	paper_viewport.add_child(background)
	paper_text = VBoxContainer.new()
	paper_text.position = Vector2(64, 48)
	paper_text.size = Vector2(1272, 730)
	paper_text.add_theme_constant_override("separation", 24)
	background.add_child(paper_text)
	for surface: MeshInstance3D in [paper, board.find_child("Writing_Surface_Back", true, false)]:
		var material := surface.get_active_material(0).duplicate() as StandardMaterial3D
		material.albedo_color = Color.WHITE
		material.albedo_texture = paper_viewport.get_texture()
		surface.set_surface_override_material(0, material)

func _on_command(command: StringName, pressed: bool) -> void:
	if not pressed or router.interface_open:
		return
	if command == &"show_orders" or (command == &"open_order_board" and (session.get_node("DishTargeting") as DishTargeting).query_order_board()):
		router.set_orders_open(true)

func _sync_visibility() -> void:
	task_panel.visible = not router.interface_open
	panel.visible = router.interface_open and router.orders_open and not router.result_open
	result_panel.visible = router.interface_open and router.orders_open and router.result_open
	if result_panel.visible:
		result_replay.grab_focus()
	if panel.visible:
		refresh()
		close_button.grab_focus()
	else:
		close_button.release_focus()

func _process(_delta: float) -> void:
	refresh()

func refresh() -> void:
	info = session.get_order_info()
	if info == _last_info:
		return
	_last_info = info.duplicate(true)
	task_title.text = info.title
	for child: Node in task_items.get_children():
		child.free()
	if info.items.is_empty():
		_label("订单状态未知", 22, task_items)
	for item: Dictionary in info.items:
		var done: bool = item.qualified and item.racked
		var status: String = "已完成" if done else ("状态未知" if item.cleanliness < 0 else ("待清洗" if not item.qualified else "待入架"))
		var task := _label("%s %s · %s" % ["✓" if done else "□", item.name, status], 22, task_items)
		task.add_theme_color_override("font_color", Color(0.72, 0.94, 0.75) if done else Color(0.97, 0.97, 0.91))
	task_panel.reset_size()
	request_pending = info.settled
	feedback.text = ""
	feedback.hide()
	title.text = info.title
	summary.text = "已完成 %d/%d" % [info.completed, info.total] if info.total > 0 else "进度未知"
	request_button.text = "查看结算结果" if info.settled else ("完成订单" if info.ready else "检查结算条件")
	request_button.disabled = false
	for child: Node in table.get_children():
		child.free()
	for heading: String in ["餐具", "清洁度", "泡沫", "状态"]:
		_label(heading, 18, table)
	for item: Dictionary in info.items:
		var status: String = "已完成" if item.qualified and item.racked else ("状态未知" if item.cleanliness < 0 else ("待清洗" if not item.qualified else "待入架"))
		for text: String in [item.name, "%d%%" % item.cleanliness if item.cleanliness >= 0 else "未知", "%d%%" % item.foam if item.foam >= 0 else "未知", status]:
			_label(text, 20, table)
	for child: Node in paper_text.get_children():
		child.free()
	_label("清洗订单", 30, paper_text)
	_label(info.title, 52, paper_text)
	_label(summary.text if info.total > 0 else "订单状态未知", 38, paper_text)
	for item: Dictionary in info.items:
		var line: String = "%s · %s　　清洁度 %s · %s\n泡沫残留 %s" % [item.name, item.location, "%d%%" % item.cleanliness if item.cleanliness >= 0 else "未知", "达标" if item.qualified else "未达标", "%d%%" % item.foam if item.foam >= 0 else "未知"]
		_label(line, 38, paper_text)
	var notice := _label("实际清洁度 ≥95% 且有效入架\nE / Tab 查看详情与结算条件", 27, paper_text)
	notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	paper_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE

func request_settlement() -> bool:
	var result: Dictionary = session.get_settlement_result()
	if not result.is_empty():
		_show_result(result)
		return true
	# Requery even while paused: neither rounded values nor old rack poses grant
	# settlement. Only the session can commit the validated attempt once.
	refresh()
	if not info.ready:
		feedback.show()
		feedback.text = "尚未完成：\n" + "\n".join(info.missing)
		return false
	result = session.settle_order()
	if result.is_empty():
		feedback.show()
		feedback.text = "状态已变化，请重新检查餐具。"
		return false
	settlement_requested.emit()
	_show_result(result)
	return true
