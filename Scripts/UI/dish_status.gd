extends PanelContainer
## A passive view of the existing authoritative values; never grants progress.

@onready var dish_name: Label = $Rows/Header/Title
@onready var dose: Label = $Rows/Header/Dose
@onready var clean_value: Label = $Rows/CleanLabels/Value
@onready var foam_value: Label = $Rows/FoamLabels/Value
@onready var clean_bar: ProgressBar = $Rows/CleanBar
@onready var foam_bar: ProgressBar = $Rows/FoamBar
@onready var threshold: ColorRect = $Rows/CleanBar/Threshold

var dish_id: StringName

func _ready() -> void:
	threshold.anchor_left = DishState.REQUIRED_CLEANLINESS
	threshold.anchor_right = DishState.REQUIRED_CLEANLINESS

func show_dish(dish: DishBody, role: String, state: DishState) -> void:
	dish_id = dish.instance_id
	dish_name.text = "%s（%s）" % [dish.display_name, role]
	var known: bool = state != null
	clean_bar.visible = known
	foam_bar.visible = known
	if known:
		# Fill uses the actual fraction; only the small numerical label rounds.
		clean_bar.value = state.get_cleanliness() * 100.0
		foam_bar.value = state.get_foam_fraction() * 100.0
		var qualified: bool = state.meets_cleanliness_requirement()
		clean_value.text = "%d%% · %s" % [state.get_cleanliness_percent(), "已达标" if qualified else "未达标"]
		clean_value.add_theme_color_override("font_color", Color(0.72, 0.94, 0.75) if qualified else Color(0.97, 0.97, 0.91))
		foam_value.text = "%d%%" % state.get_foam_percent()
		dose.text = "已施液" if state.detergent_applied else "未施液"
	else:
		clean_bar.value = 0.0
		foam_bar.value = 0.0
		clean_value.text = "未知"
		foam_value.text = "未知"
		dose.text = "状态未知"
		clean_value.add_theme_color_override("font_color", Color(0.97, 0.97, 0.91))
	show()
