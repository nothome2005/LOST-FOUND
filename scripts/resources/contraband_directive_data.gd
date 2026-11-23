class_name ContrabandDirectiveData
extends Resource

## Directive dispatch package from command (Aviation Security Service).

@export_group("Identity")
@export var id: StringName = &""
@export var code_name: String = "CIRCULAR #01-SEC"
@export var sender: String = "Aviation Security Service"
@export var subject: String = "Notice: Undeclared Items"
@export var date_str: String = "23.11.2026 / Shift 1"

@export_group("Content")
@export_multiline var memo_text: String = ""
@export var entries: Array[ContrabandEntry] = []
@export var completion_bonus: int = 150
@export var is_completed: bool = false

func check_completion() -> bool:
	if is_completed:
		return true
	for entry: ContrabandEntry in entries:
		if not entry.is_fulfilled:
			return false
	is_completed = true
	return true

func get_entry_for_item(item_id: StringName) -> ContrabandEntry:
	for entry: ContrabandEntry in entries:
		if entry.item_id == item_id:
			return entry
	return null
