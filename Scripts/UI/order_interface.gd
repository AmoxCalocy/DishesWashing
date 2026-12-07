extends Node
## One live read model for the screen and both original whiteboard faces.
## Requests validate current state; scoring and reward commits are later steps.

signal settlement_requested

const FOAM_NOTICE: String = "泡沫残留会降低冲洗评分和实际点数；冲净可得满分全奖。\n泡沫不阻止入架或提交结算请求，扣减只在成功结算时执行。"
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

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	session = get_parent() as Node3D
	router = session.get_node("GameInput") as GameInput
	_build_tasks()
	_build_panel()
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
	box.custom_minimum_size.x = minf(920.0, get_viewport().get_visible_rect().size.x - 32.0)
	center.add_child(box)
	var margin := MarginContainer.new()
	for edge: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + edge, 24)
	box.add_child(margin)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 16)
	margin.add_child(rows)
	title = _label("", 30, rows)
	summary = _label("", 24, rows)
	_label("清洁度要求实际至少 95%，且当前有效入架；显示百分比为四舍五入。", 18, rows)
	table = GridContainer.new()
	table.columns = 4
	table.add_theme_constant_override("h_separation", 28)
	table.add_theme_constant_override("v_separation", 16)
	rows.add_child(table)
	var notice := _label(FOAM_NOTICE, 18, rows)
	notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	notice.custom_minimum_size.x = 680.0
	feedback = _label("", 18, rows)
	feedback.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	feedback.custom_minimum_size.y = 76.0
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 16)
	rows.add_child(buttons)
	request_button = Button.new()
	request_button.name = "RequestSettlement"
	request_button.custom_minimum_size = Vector2(340, 48)
	request_button.pressed.connect(func() -> void:
		if router.orders_open and panel.is_visible_in_tree():
			request_settlement()
	)
	buttons.add_child(request_button)
	close_button = Button.new()
	close_button.name = "Close"
	close_button.text = "返回清洗（Tab / Esc）"
	close_button.custom_minimum_size = Vector2(300, 48)
	close_button.pressed.connect(func() -> void:
		if router.orders_open and panel.is_visible_in_tree():
			router.set_orders_open(false)
	)
	buttons.add_child(close_button)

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
	panel.visible = router.interface_open and router.orders_open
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
	request_pending = false
	feedback.text = "全部餐具达标并入架后可提交结算请求。" if not info.ready else "餐具已全部达标入架。提交前请检查泡沫残留。"
	title.text = info.title
	summary.text = "已完成 %d/%d · 剩余 %d 件" % [info.completed, info.total, info.total - info.completed] if info.total > 0 else "订单状态未知 · 无法确认完成数量"
	request_button.text = "提交结算请求" if info.ready else "检查结算条件"
	request_button.disabled = false
	for child: Node in table.get_children():
		child.free()
	for heading: String in ["餐具", "清洁度", "泡沫残留", "当前位置"]:
		_label(heading, 18, table)
	for item: Dictionary in info.items:
		for text: String in [item.name, ("%d%% · %s" % [item.cleanliness, "达标" if item.qualified else "未达标"]) if item.cleanliness >= 0 else "未知", "%d%%" % item.foam if item.foam >= 0 else "未知", item.location]:
			_label(text, 20, table)
	for child: Node in paper_text.get_children():
		child.free()
	_label("清洗订单", 30, paper_text)
	_label(info.title, 52, paper_text)
	_label(summary.text if info.total > 0 else "订单状态未知", 38, paper_text)
	for item: Dictionary in info.items:
		var line: String = "%s · %s　　清洁度 %s · %s\n泡沫残留 %s" % [item.name, item.location, "%d%%" % item.cleanliness if item.cleanliness >= 0 else "未知", "达标" if item.qualified else "未达标", "%d%%" % item.foam if item.foam >= 0 else "未知"]
		_label(line, 38, paper_text)
	var notice := _label("实际清洁度 ≥95% 且有效入架；泡沫会降低评分和实际点数\nE / Tab 查看详情与结算条件", 27, paper_text)
	notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	paper_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE

func request_settlement() -> bool:
	# Requery even while paused: never authorize from a displayed rounded value
	# or a previously valid rack. No dirt, foam, points or order state is changed.
	refresh()
	if not info.ready:
		feedback.text = "尚未完成（本次不结算、不扣分扣点）：\n" + "\n".join(info.missing)
		return false
	if request_pending:
		return true
	request_pending = true
	request_button.disabled = true
	request_button.text = "请求已提交"
	feedback.text = "结算条件检查通过，请求已提交。泡沫会影响最终评分与点数，可返回继续冲洗。"
	settlement_requested.emit()
	return true
