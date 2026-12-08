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
@export_range(30.0, 600.0, 10.0, "suffix:s") var duration_seconds: float = 180.0
@export var is_completed: bool = false

var time_remaining: float = 180.0


## Returns a coarse, low-frequency time-remaining label for the 3D board.
func get_time_band_label() -> String:
	if time_remaining <= 25.0:
		return "EXPIRING SOON"
	var mins: int = maxi(1, int(ceil(time_remaining / 60.0)))
	return "~%d MIN LEFT" % mins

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
