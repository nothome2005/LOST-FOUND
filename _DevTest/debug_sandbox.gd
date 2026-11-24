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
## Overrides the player's starting money (credits) balance.
@export var apply_economy: bool = true

@export_group("Economy")
## Starting money (credits) balance when apply_economy is enabled.
@export_range(0, 999999, 10, "suffix:CR") var starting_money: int = 1000:
	get:
		var mod: Node = get_node_or_null("Modules/Economy")
		return mod.starting_money if (mod != null and "starting_money" in mod) else _starting_money
	set(value):
		_starting_money = value
		var mod: Node = get_node_or_null("Modules/Economy")
		if mod != null and "starting_money" in mod:
			mod.starting_money = value

var _starting_money: int = 1000

## Backwards compatibility aliases for economy
var starting_balance: int:
	get:
		return starting_money
	set(value):
		starting_money = value

var starting_credits: int:
	get:
		return starting_money
	set(value):
		starting_money = value

## Programmatic aliases forwarding to Modules (not exposed in the Inspector)
var max_hangar_baggage: int:
	get:
		var mod: Node = get_node_or_null("Modules/Baggage")
		return mod.max_hangar_baggage if mod != null else 3
	set(value):
		var mod: Node = get_node_or_null("Modules/Baggage")
		if mod != null:
			mod.max_hangar_baggage = value

var max_aircraft_baggage: int:
	get:
		var mod: Node = get_node_or_null("Modules/Aircraft")
		return mod.max_aircraft_baggage if mod != null else 15
	set(value):
		var mod: Node = get_node_or_null("Modules/Aircraft")
		if mod != null:
			mod.max_aircraft_baggage = value

var max_baggage: int:
	get:
		return max_hangar_baggage
	set(value):
		max_hangar_baggage = value

var remove_hangar_pile_decor: bool:
	get:
		var mod: Node = get_node_or_null("Modules/Baggage")
		return mod.remove_decor if mod != null else true
	set(value):
		var mod: Node = get_node_or_null("Modules/Baggage")
		if mod != null:
			mod.remove_decor = value

var remove_pile_decor: bool:
	get:
		return remove_hangar_pile_decor
	set(value):
		remove_hangar_pile_decor = value

@onready var _status: Label = %DebugStatus


func _enter_tree() -> void:
	# Trims the hangar pile before Main._ready(), so LandingSequence counts correctly
	_prepare(apply_baggage, $Modules/Baggage)
	var economy_mod: Node = get_node_or_null("Modules/Economy")
	if economy_mod != null and "starting_money" in economy_mod:
		economy_mod.starting_money = starting_money
	_prepare(apply_economy, $Modules/Economy)


func _ready() -> void:
	_apply(apply_aircraft, $Modules/Aircraft)
	_apply(apply_sequence, $Modules/Sequence)
	_apply(apply_door, $Modules/Door)
	_apply(apply_player, $Modules/Player)
	_apply(apply_economy, $Modules/Economy)
	_update_status_overlay()


var _fps_timer: float = 0.0


func _process(delta: float) -> void:
	_fps_timer += delta
	var aircraft_module: Node = $Modules/Aircraft
	var is_spawning: bool = false
	if aircraft_module != null:
		is_spawning = bool(aircraft_module.get("is_spawning_background")) or bool(aircraft_module.get("is_measuring_fps"))

	if is_spawning or _fps_timer >= 0.1:
		_fps_timer = 0.0
		_update_status_overlay()


func _update_status_overlay() -> void:
	if _status == null:
		return
	var fps: int = roundi(Engine.get_frames_per_second())
	var lines: PackedStringArray = ["DEBUG SANDBOX (F6) — FPS: %d" % fps]
	lines.append(_describe(apply_baggage, $Modules/Baggage, "Hangar: unchanged"))
	lines.append(_describe(apply_aircraft, $Modules/Aircraft, "Aircraft: unchanged"))
	lines.append(_describe(apply_sequence, $Modules/Sequence, "Alert: unchanged"))
	lines.append(_describe(apply_door, $Modules/Door, "Door: unchanged"))
	lines.append(_describe(apply_player, $Modules/Player, "Player: unchanged"))
	lines.append(_describe(apply_economy, $Modules/Economy, "Economy: unchanged"))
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
