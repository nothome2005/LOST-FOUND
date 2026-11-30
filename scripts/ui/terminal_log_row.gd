class_name TerminalLogRow
extends PanelContainer

## Displays a single chronological audit entry inside the TerminalPCUI Shift Log tab.

@onready var _time_label: Label = %LogTimeLabel
@onready var _type_label: Label = %LogTypeLabel
@onready var _message_label: Label = %LogMessageLabel
@onready var _delta_label: Label = %LogDeltaLabel


## Populates the row from a DirectivesManager confiscation_log dictionary.
func setup(record: Dictionary) -> void:
	var item_name: String = String(record.get("name", "Unknown"))
	var reward: int = int(record.get("reward", 0))
	var time_str: String = String(record.get("time", "--:--"))
	_time_label.text = "[%s]" % time_str

	if reward < 0 or "(Wrong Tube)" in item_name:
		_type_label.text = "PENALTY"
		_type_label.modulate = Color(0.98, 0.42, 0.34)
		_delta_label.text = "%d CR" % reward
		_delta_label.modulate = Color(0.98, 0.42, 0.34)
	elif "(Processed)" in item_name:
		_type_label.text = "RECYCLED"
		_type_label.modulate = Color(0.48, 0.85, 0.92)
		_delta_label.text = "+%d CR" % reward
		_delta_label.modulate = Color(0.48, 0.85, 0.92)
	else:
		_type_label.text = "SEIZED"
		_type_label.modulate = Color(0.38, 0.95, 0.54)
		_delta_label.text = "+%d CR" % reward
		_delta_label.modulate = Color(0.38, 0.95, 0.54)

	_message_label.text = item_name
