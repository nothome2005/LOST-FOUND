class_name EquipmentProduct
extends Resource

## Store entry and purchase price shown on the service terminal.

@export var id: StringName
@export var display_name: String
@export_range(0, 9999, 1, "suffix:CR") var price: int
@export var category: String
@export var required_equipment: StringName = &""
@export_multiline var description: String
