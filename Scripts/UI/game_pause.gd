class_name GamePause
extends Node
## The gameplay scene owns pausing; GameInput continues to route the menu.

@export var input_path: NodePath
@onready var game_input: GameInput = get_node(input_path) as GameInput

var _menu_paused: bool = false

func _ready() -> void:
	game_input.mode_changed.connect(_sync_pause)
	_sync_pause()

func _sync_pause() -> void:
	if _menu_paused == game_input.interface_open:
		return
	_menu_paused = game_input.interface_open
	get_tree().paused = _menu_paused

func _exit_tree() -> void:
	# A scene removed from its pause menu must not leave the next scene frozen.
	if _menu_paused:
		get_tree().paused = false
