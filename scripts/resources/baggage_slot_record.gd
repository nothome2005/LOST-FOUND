class_name BaggageSlotRecord
extends Resource

## Records a single item slot inside a baggage instance.

@export var item_id: StringName = &""
@export var local_transform: Transform3D = Transform3D.IDENTITY
@export var is_removed: bool = false

func _init(p_item_id: StringName = &"", p_transform: Transform3D = Transform3D.IDENTITY, p_is_removed: bool = false) -> void:
	item_id = p_item_id
	local_transform = p_transform
	is_removed = p_is_removed
