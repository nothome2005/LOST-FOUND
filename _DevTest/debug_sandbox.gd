extends Node3D

## Boots the real game scene with the debug areas enabled below.

@export_group("Areas")
## Trims or expands the hangar pile before the landing sequence counts it.
@export var apply_baggage: bool = true
## Places the AN-225 in a chosen state and configures its cargo hold.
@export var apply_aircraft: bool = true
## Overrides the landing beat timing or detaches its trigger.
@export var apply_sequence: bool = true
## Applies an initial exit door state.
@export var apply_door: bool = false
## Moves the player to a chosen spot.
@export var apply_player: bool = false

@export_group("Baggage in Hangar (Ангар)")
## Maximum luggage pieces left on the hangar floor (2..200).
## Landing sequence triggers when the penultimate bag is lifted.
@export_range(2, 200, 1) var max_hangar_baggage: int = 3
## Removes the decorative static pile mesh when trimming hangar luggage.
@export var remove_hangar_pile_decor: bool = true

@export_group("Baggage in Aircraft (Ан-225)")
## Maximum luggage pieces inside the AN-225 cargo hold (0..5000).
@export_range(0, 5000, 1) var max_aircraft_baggage: int = 15

## Aliases for backwards compatibility
var max_baggage: int:
	get:
		return max_hangar_baggage
	set(value):
		max_hangar_baggage = value

var remove_pile_decor: bool:
	get:
		return remove_hangar_pile_decor
	set(value):
		remove_hangar_pile_decor = value

@onready var _status: Label = %DebugStatus


func _enter_tree() -> void:
	# Sync hangar baggage settings to Modules/Baggage
	if has_node("Modules/Baggage"):
		var baggage_mod: Node = $Modules/Baggage
		if baggage_mod != null:
			if max_hangar_baggage != 3 or baggage_mod.max_hangar_baggage == 3:
				baggage_mod.set("max_hangar_baggage", max_hangar_baggage)
				baggage_mod.set("remove_decor", remove_hangar_pile_decor)
			else:
				max_hangar_baggage = baggage_mod.get("max_hangar_baggage")
				remove_hangar_pile_decor = baggage_mod.get("remove_decor")

	# Sync aircraft cargo settings to Modules/Aircraft
	if has_node("Modules/Aircraft"):
		var aircraft_mod: Node = $Modules/Aircraft
		if aircraft_mod != null:
			if max_aircraft_baggage != 15 or aircraft_mod.max_aircraft_baggage == 15:
				aircraft_mod.set("max_aircraft_baggage", max_aircraft_baggage)
			else:
				max_aircraft_baggage = aircraft_mod.get("max_aircraft_baggage")

	# Runs before the main scene's _ready, so the sequence counts the trimmed pile.
	_prepare(apply_baggage, $Modules/Baggage)
	_prepare(true, $Modules/Aircraft)


func _ready() -> void:
	_apply(apply_aircraft, $Modules/Aircraft)
	_apply(apply_sequence, $Modules/Sequence)
	_apply(apply_door, $Modules/Door)
	_apply(apply_player, $Modules/Player)
	var lines: PackedStringArray = ["DEBUG SANDBOX (F6) — настройки применены"]
	lines.append(_describe(apply_baggage, $Modules/Baggage, "Ангар: без изменений"))
	lines.append(_describe(true, $Modules/Aircraft, "Самолёт: без изменений"))
	lines.append(_describe(apply_sequence, $Modules/Sequence, "Тревога: без изменений"))
	lines.append(_describe(apply_door, $Modules/Door, "Дверь: без изменений"))
	lines.append(_describe(apply_player, $Modules/Player, "Игрок: без изменений"))
	_status.text = "\n".join(lines)


func _prepare(enabled: bool, module: Node) -> void:
	if enabled and module != null and module.has_method("prepare"):
		module.prepare($Main)


func _apply(enabled: bool, module: Node) -> void:
	if enabled and module != null and module.has_method("apply"):
		module.apply($Main)


func _describe(enabled: bool, module: Node, disabled_label: String) -> String:
	if not enabled or module == null or not module.has_method("describe"):
		return disabled_label
	return module.describe()
