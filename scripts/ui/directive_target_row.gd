class_name DirectiveTargetRow
extends PanelContainer

## Displays a single wanted contraband target inside a TerminalPCUI directive dossier.

const ContrabandEntry = preload("res://scripts/resources/contraband_entry.gd")

@export var active_style: StyleBoxFlat
@export var fulfilled_style: StyleBoxFlat

@onready var _name_label: Label = %TargetNameLabel
@onready var _progress_bar: ProgressBar = %TargetProgressBar
@onready var _progress_label: Label = %TargetProgressLabel
@onready var _reward_label: Label = %TargetRewardLabel
@onready var _status_label: Label = %TargetStatusLabel


## Populates the row from a ContrabandEntry resource.
func setup(entry: ContrabandEntry) -> void:
	_name_label.text = entry.display_name.to_upper()
	_progress_bar.max_value = maxi(1, entry.target_count)
	_progress_bar.value = clampi(entry.confiscated_count, 0, entry.target_count)
	_progress_label.text = entry.get_progress_string()
	_reward_label.text = "+%d CR" % entry.reward_per_unit
	if entry.is_fulfilled:
		_status_label.text = "CONFISCATED"
		_status_label.modulate = Color(0.35, 0.96, 0.54)
		_name_label.modulate = Color(0.76, 0.96, 0.82)
		if fulfilled_style != null:
			add_theme_stylebox_override(&"panel", fulfilled_style)
	else:
		_status_label.text = "WANTED"
		_status_label.modulate = Color(0.98, 0.42, 0.34)
		_name_label.modulate = Color(0.96, 0.98, 0.94)
		if active_style != null:
			add_theme_stylebox_override(&"panel", active_style)
