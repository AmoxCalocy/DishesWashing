class_name OrderItemConfig
extends Resource

@export var instance_id: StringName
@export var dish: DishConfig
## Original physical wrapper; its stain_config must be the same dish resource.
@export var scene: PackedScene
@export var initial_slot_id: StringName
