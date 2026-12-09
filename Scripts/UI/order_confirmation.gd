extends Node
## A paused UI request only; the session revalidates and executes on confirmation.

const Router = preload("res://Scripts/Input/game_input.gd")

var session: Node3D
var router: Router
var panel: ColorRect
var title: Label
var detail: Label
var error: Label
var confirm_button: Button
var cancel_button: Button
var _action: StringName = &""
var _order: OrderConfig
var _previous_focus: Control

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	session = get_parent() as Node3D
	router = session.get_node("GameInput") as Router
	panel = ColorRect.new()
	panel.name = "OrderConfirmation"
	panel.theme = session.get_node("GameHUD/HandStatus").theme
	panel.color = Color(0.04, 0.07, 0.06, 0.88)
	panel.hide()
	session.get_node("GameHUD").add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	panel.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var box := PanelContainer.new()
	box.custom_minimum_size.x = 620
	center.add_child(box)
	var margin := MarginContainer.new()
	for edge: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + edge, 28)
	box.add_child(margin)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 18)
	margin.add_child(rows)
	title = _label(30, rows)
	detail = _label(22, rows)
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	error = _label(18, rows)
	error.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	error.hide()
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 16)
	rows.add_child(buttons)
	cancel_button = Button.new()
	cancel_button.text = "取消（Esc）"
	cancel_button.pressed.connect(cancel)
	confirm_button = Button.new()
	confirm_button.pressed.connect(confirm)
	for button: Button in [cancel_button, confirm_button]:
		button.custom_minimum_size = Vector2(260, 48)
		buttons.add_child(button)
	router.confirmation_cancel_requested.connect(cancel)
	rows.minimum_size_changed.connect(box.reset_size)

func _label(font_size: int, parent: Node) -> Label:
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	parent.add_child(label)
	return label

func is_open() -> bool:
	return not _action.is_empty()

func request(action: StringName, order: OrderConfig = null) -> bool:
	if is_open() or session._replacement_pending or session.is_settled() or not router.interface_open or router.orders_open:
		return false
	_previous_focus = get_viewport().gui_get_focus_owner()
	if not router.set_confirmation_open(true):
		return false
	_action = action
	_order = order
	var resetting: bool = action == &"start" and order == session.initial_order
	title.text = "重置当前订单？" if resetting else ("返回主菜单？" if action == &"menu" else ("跳过教学？" if action == &"skip" else "切换订单？"))
	detail.text = "本局清洗进度不会保存。\n已获得的点数、解锁及教学记录会保留。"
	if action == &"skip":
		detail.text += "\n将开始早餐之后，本次不结算教学奖励。"
	elif action == &"start":
		detail.text += "\n将重新开始：" + order.display_name
	confirm_button.text = "确认重置" if resetting else ("确认退出" if action == &"menu" else ("确认跳过" if action == &"skip" else "确认切换"))
	error.hide()
	panel.show()
	cancel_button.grab_focus()
	return true

func _valid_context() -> bool:
	return is_open() and panel.is_visible_in_tree() and router.confirmation_open and router.interface_open and not router.orders_open and not session.is_settled() and not session._replacement_pending

func cancel() -> void:
	if _valid_context():
		_close()

func confirm() -> void:
	if not _valid_context():
		return
	if session._confirm_order_action(_action, _order):
		_close()
	else:
		error.text = "\n".join(session.last_errors)
		error.show()

func _close() -> void:
	_action = &""
	_order = null
	panel.hide()
	router.set_confirmation_open(false)
	if is_instance_valid(_previous_focus) and _previous_focus.is_visible_in_tree():
		_previous_focus.grab_focus()
