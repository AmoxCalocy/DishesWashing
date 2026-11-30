class_name StainRegionConfig
extends Resource
## Shared starting data. Cleaning progress belongs to StainRegionState.

enum Kind { FOOD_RESIDUE, OIL }

@export var region_id: StringName
@export var stain_type: Kind = Kind.FOOD_RESIDUE
@export var initial_amount: float = 1.0
@export var foam_weight: float = 1.0
## Dish-local surface footprint. Example data may omit these placement fields.
@export var surface_id: StringName
@export var surface_mesh: StringName
@export var surface_position: Vector3
@export var surface_normal: Vector3 = Vector3.UP
@export var surface_radius: Vector2 = Vector2(0.015, 0.012)
