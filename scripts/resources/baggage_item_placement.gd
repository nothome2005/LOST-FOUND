class_name BaggageItemPlacement
extends Resource

## Individual packing rules for a single item inside a specific baggage type.
## Configured per-item in FindItemData.baggage_placements in the Godot Inspector.

@export_group("Target Baggage")
## Baggage type this placement applies to ("default" acts as fallback).
@export_enum("default", "duck_bag", "travel_duffel", "metal_case", "leather_trunk", "spinner_suitcase")
var bag_kind: String = "default"

@export_group("Orientation")
## Resting Euler rotation in degrees (Godot YXZ order: pitch X, roll Z, then yaw Y on bag floor).
@export var rotation_deg: Vector3 = Vector3.ZERO
## Optional random yaw variation in degrees (±) around vertical Y for organic placement.
@export_range(0.0, 15.0, 0.5, "suffix:deg") var yaw_jitter_deg: float = 1.5

@export_group("Wall & Floor Positioning")
## Preferred wall alignment inside the compartment.
@export_enum("auto", "center", "rear_wall", "front_wall", "left_wall", "right_wall", "along_long_wall")
var wall_alignment: String = "auto"
## Minimum clearance margin from the inner walls along X and Z (meters).
@export var wall_margin: Vector2 = Vector2(0.008, 0.008)
## Fine vertical offset from the bag compartment floor (meters).
@export_range(-0.04, 0.04, 0.001, "suffix:m") var floor_offset_y: float = 0.0
## Optional local XZ position bias relative to the item's assigned slot (meters).
@export var position_offset_xz: Vector2 = Vector2.ZERO
