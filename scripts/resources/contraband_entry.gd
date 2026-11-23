class_name ContrabandEntry
extends Resource

## Entry for an individual prohibited item in a command notice.

@export var item_id: StringName = &""
@export var display_name: String = "Item"
@export var target_count: int = 1
@export var confiscated_count: int = 0
@export var reward_per_unit: int = 50
@export var is_fulfilled: bool = false
@export_file("*.png", "*.svg") var icon_path: String = ""

func add_confiscated() -> bool:
	if is_fulfilled:
		return false
	confiscated_count += 1
	if confiscated_count >= target_count:
		is_fulfilled = true
	return true

func get_progress_string() -> String:
	return "%d / %d" % [confiscated_count, target_count]
