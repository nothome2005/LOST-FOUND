class_name EquipmentProduct
extends Resource

## Store entry and purchase price shown on the service terminal.

@export var id: StringName
@export var display_name: String
@export_range(0, 9999, 1, "suffix:CR") var price: int
@export var category: String
@export var required_equipment: StringName = &""
## Optional hand tool that must be owned before ordering this automation module.
@export var required_tool: StringName = &""
## Optional usage-experience stat key tracked in DirectiveEconomy.tool_experience.
@export var required_stat_key: StringName = &""
## Minimum usage count needed to unlock this automation module.
@export_range(0, 500, 1) var required_stat_count: int = 0
## Human-readable label for the usage-experience requirement.
@export var required_stat_label: String = ""
@export_multiline var description: String
