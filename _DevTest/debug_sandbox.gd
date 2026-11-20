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


func _ready() -> void:
	_apply(apply_aircraft, $Modules/Aircraft)
	_apply(apply_sequence, $Modules/Sequence)
	_apply(apply_door, $Modules/Door)
	_apply(apply_player, $Modules/Player)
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
	lines.append(_describe(apply_baggage, $Modules/Baggage, "Ангар: без изменений"))
	lines.append(_describe(apply_aircraft, $Modules/Aircraft, "Самолёт: без изменений"))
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
