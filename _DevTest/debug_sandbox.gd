extends Node3D

## Boots the real game scene with the debug areas enabled below.

@export_group("Areas")
## Trims the hangar pile before the landing sequence counts it.
@export var apply_baggage: bool = true
## Places the AN-225 in a chosen state.
@export var apply_aircraft: bool = true
## Overrides the landing beat timing or detaches its trigger.
@export var apply_sequence: bool = true
## Applies an initial exit door state.
@export var apply_door: bool = false
## Moves the player to a chosen spot.
@export var apply_player: bool = false

@onready var _status: Label = %DebugStatus


func _enter_tree() -> void:
	# Runs before the main scene's _ready, so the sequence counts the trimmed pile.
	_prepare(apply_baggage, $Modules/Baggage)


func _ready() -> void:
	_apply(apply_aircraft, $Modules/Aircraft)
	_apply(apply_sequence, $Modules/Sequence)
	_apply(apply_door, $Modules/Door)
	_apply(apply_player, $Modules/Player)
	var lines: PackedStringArray = ["DEBUG SANDBOX (F6) — настройки применены"]
	lines.append(_describe(apply_baggage, $Modules/Baggage, "Склад: без изменений"))
	lines.append(_describe(apply_aircraft, $Modules/Aircraft, "Самолёт: без изменений"))
	lines.append(_describe(apply_sequence, $Modules/Sequence, "Тревога: без изменений"))
	lines.append(_describe(apply_door, $Modules/Door, "Дверь: без изменений"))
	lines.append(_describe(apply_player, $Modules/Player, "Игрок: без изменений"))
	_status.text = "\n".join(lines)


func _prepare(enabled: bool, module: Node) -> void:
	if enabled and module.has_method("prepare"):
		module.prepare($Main)


func _apply(enabled: bool, module: Node) -> void:
	if enabled and module.has_method("apply"):
		module.apply($Main)


func _describe(enabled: bool, module: Node, disabled_label: String) -> String:
	if not enabled or not module.has_method("describe"):
		return disabled_label
	return module.describe()
