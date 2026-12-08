extends Node3D
## The menu owns no gameplay subtree. Each launch prepares a fresh kitchen.

signal replaced(scene: Node3D)

const Session = preload("res://Scripts/Orders/order_session.gd")
const Progress = preload("res://Scripts/State/player_progress.gd")

var player_progress: Progress = Progress.new()
var selected_order: OrderConfig = Session.FIRST_WASH
var buttons: Dictionary[StringName, Button] = {}
var pages: Dictionary[StringName, VBoxContainer] = {}
var current_page: StringName = &"Home"
var error_label: Label
var backdrop: ColorRect
var _replacement_pending: bool = false
var _game_scene: PackedScene

func _label(text: String, size: int, parent: Node) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label

func _button(id: StringName, text: String, parent: Node, callback: Callable) -> void:
	var button := Button.new()
	button.name = str(id)
	button.text = text
	button.custom_minimum_size.y = 52.0
	button.pressed.connect(func() -> void:
		if button.is_visible_in_tree() and not button.disabled and not _replacement_pending:
			callback.call()
	)
	parent.add_child(button)
	buttons[id] = button

func _ready() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var canvas := CanvasLayer.new()
	add_child(canvas)
	backdrop = ColorRect.new()
	backdrop.color = Color(0.04, 0.09, 0.075)
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei", "Noto Sans CJK SC", "sans-serif"])
	backdrop.theme = Theme.new()
	backdrop.theme.default_font = font
	backdrop.theme.default_font_size = 24
	canvas.add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	backdrop.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var box := PanelContainer.new()
	box.custom_minimum_size.x = minf(560.0, get_viewport().get_visible_rect().size.x - 32.0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.14, 0.12)
	for edge: String in ["left", "right", "top", "bottom"]:
		style.set("content_margin_" + edge, 32.0)
	box.add_theme_stylebox_override("panel", style)
	center.add_child(box)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 16)
	box.add_child(content)
	for id: StringName in [&"Home", &"Orders", &"Settings"]:
		var page := VBoxContainer.new()
		page.name = str(id)
		page.add_theme_constant_override("separation", 14)
		content.add_child(page)
		pages[id] = page
	_label("洗碗时光", 48, pages[&"Home"]).add_theme_color_override("font_color", Color(0.76, 0.94, 0.80))
	_label("清洗、冲净，放入沥水架", 20, pages[&"Home"])
	_button(&"Start", "开始游戏", pages[&"Home"], func() -> void: start_order(selected_order))
	_button(&"Orders", "订单选择", pages[&"Home"], func() -> void: show_page(&"Orders"))
	_button(&"Settings", "设置", pages[&"Home"], func() -> void: show_page(&"Settings"))
	_button(&"Quit", "退出游戏", pages[&"Home"], func() -> void: get_tree().quit())
	_label("选择订单", 32, pages[&"Orders"])
	_button(&"FirstWash", "初次清洗 · 1 盘教学", pages[&"Orders"], func() -> void: start_order(Session.FIRST_WASH))
	_button(&"AfterBreakfast", "早餐之后 · 2 盘 1 杯", pages[&"Orders"], func() -> void: start_order(Session.AFTER_BREAKFAST))
	_button(&"OrdersBack", "返回", pages[&"Orders"], func() -> void: show_page(&"Home"))
	_label("设置", 32, pages[&"Settings"])
	_label("暂无可调整的设置", 20, pages[&"Settings"])
	_button(&"SettingsBack", "返回", pages[&"Settings"], func() -> void: show_page(&"Home"))
	error_label = _label("", 18, content)
	error_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	show_page(&"Home")

func show_page(id: StringName) -> void:
	if not player_progress.is_order_unlocked(selected_order):
		selected_order = Session.FIRST_WASH
	buttons[&"FirstWash"].text = "重玩教学 · 1 个餐盘" if player_progress.tutorial_completed or player_progress.tutorial_skipped else "初次清洗 · 1 盘教学"
	buttons[&"AfterBreakfast"].disabled = not player_progress.is_order_unlocked(Session.AFTER_BREAKFAST)
	buttons[&"AfterBreakfast"].text = "早餐之后 · 完成或跳过教学后解锁" if buttons[&"AfterBreakfast"].disabled else "早餐之后 · 2 盘 1 杯"
	current_page = id
	for key: StringName in pages:
		pages[key].visible = key == id
	error_label.hide()
	var focus: StringName = &"Start" if id == &"Home" else (&"FirstWash" if id == &"Orders" else &"SettingsBack")
	buttons[focus].grab_focus()

func _unhandled_key_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"game_menu") and not event.is_echo():
		show_page(&"Home")
		get_viewport().set_input_as_handled()

func start_order(config: OrderConfig) -> bool:
	if _replacement_pending or not is_inside_tree():
		return false
	if not player_progress.is_order_unlocked(config):
		error_label.text = "请先完成教学，或进入教学后按 Esc 跳过。"
		error_label.show()
		return false
	# Keep the loaded source alive across rejected preflights and later retries.
	if _game_scene == null:
		_game_scene = load(Session.GAME_SCENE) as PackedScene
	var next := _game_scene.instantiate() as Node3D
	var prepared: RefCounted = next._prepare(config)
	if not prepared.is_valid():
		error_label.text = "\n".join(prepared.errors)
		error_label.show()
		next.free()
		return false
	next.initial_order = config
	next._prepared = prepared
	next.player_progress = player_progress
	_replacement_pending = true
	call_deferred("_replace_with", next)
	return true

func _replace_with(next: Node3D) -> void:
	var tree: SceneTree = get_tree()
	var parent: Node = get_parent()
	var was_current: bool = tree.current_scene == self
	parent.remove_child(self)
	queue_free()
	parent.add_child(next)
	if was_current:
		tree.current_scene = next
	replaced.emit(next)
