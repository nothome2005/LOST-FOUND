extends Node

## Manages equipment and upgrades for debug sandbox runs.
## Allows booting immediately with chosen upgrades, presets, or custom selections.

enum Preset {
	CUSTOM,
	ALL,
	LOGISTICS,
	AUTOMATION_LINE,
	INSPECTION_TOOLS,
	WORKBENCH,
	AMENITIES,
	NONE,
}

const ALL_UPGRADES: Array[StringName] = [
	# Logistics
	&"turtle",
	&"turtle_capacity_2",
	&"turtle_capacity_3",
	&"turtle_speed_2",
	&"turtle_speed_3",
	&"vacuum",
	# Sorting Line
	&"conveyor",
	&"scanner",
	&"flipper",
	&"fast_motor",
	# Inspection Tools
	&"uv_light",
	&"seal_cutters",
	&"master_key",
	&"decoder",
	# Workbench
	&"opener",
	&"laser_cutter",
	&"hydraulic_cutters",
	&"confiscator",
	&"chute",
	# Amenities
	&"tape_player",
	&"cassette_set",
	&"coffee_maker",
	&"desk_fan",
]

const UPGRADE_NAMES: Dictionary = {
	&"turtle": "Baggage Turtle",
	&"turtle_capacity_2": "Turtle · Capacity II",
	&"turtle_capacity_3": "Turtle · Capacity III",
	&"turtle_speed_2": "Turtle · Drive II",
	&"turtle_speed_3": "Turtle · Drive III",
	&"vacuum": "Ground Vacuum Hopper",
	&"conveyor": "Sorting Conveyor Line",
	&"scanner": "Conveyor Analyzer",
	&"flipper": "Pneumatic Flipper",
	&"fast_motor": "High-Speed Motor",
	&"uv_light": "UV Inspection Lamp",
	&"seal_cutters": "Seal Cutters",
	&"master_key": "Customs Master Key",
	&"decoder": "Dial Decoder",
	&"opener": "Bench Opener (Pedal)",
	&"laser_cutter": "Laser Cutter Attachment",
	&"hydraulic_cutters": "Hydraulic Cutters",
	&"confiscator": "Auto-Confiscator Arm",
	&"chute": "Workbench Archive Chute",
	&"tape_player": "Tape Deck & Cassette 01",
	&"cassette_set": "Cassettes (Jazz/Synth)",
	&"coffee_maker": "Electric Coffee Maker",
	&"desk_fan": "Desk Fan & Souvenirs",
}

@export_group("Configuration")
## Which preset of upgrades to activate on startup.
@export var preset: Preset = Preset.ALL
## If true, equipment is immediately active without waiting for the aircraft unload sequence.
@export var force_equipment_active: bool = true
## If true, signals aircraft unloaded to sorting operation to start continuous apron conveyor feed.
@export var unlock_apron_feed: bool = false

@export_group("Logistics")
@export var turtle: bool = true
@export var turtle_capacity_2: bool = true
@export var turtle_capacity_3: bool = true
@export var turtle_speed_2: bool = true
@export var turtle_speed_3: bool = true
@export var vacuum: bool = true

@export_group("Sorting Line")
@export var conveyor: bool = true
@export var scanner: bool = true
@export var flipper: bool = true
@export var fast_motor: bool = true

@export_group("Inspection Tools")
@export var uv_light: bool = true
@export var seal_cutters: bool = true
@export var master_key: bool = true
@export var decoder: bool = true

@export_group("Workbench")
@export var opener: bool = true
@export var laser_cutter: bool = true
@export var hydraulic_cutters: bool = true
@export var confiscator: bool = true
@export var chute: bool = true

@export_group("Amenities")
@export var tape_player: bool = true
@export var cassette_set: bool = true
@export var coffee_maker: bool = true
@export var desk_fan: bool = true

var _active_overrides: Dictionary = {}
var _has_applied: bool = false


func _ready() -> void:
	pass


## Prepares the economy dictionary before child scenes initialize their ready handlers.
func prepare(main: Node) -> void:
	var economy: DirectiveEconomy = _get_directives(main)
	if economy == null:
		return
	if force_equipment_active:
		economy.equipment_available = true

	var map: Dictionary = get_configured_upgrades()
	for id: StringName in ALL_UPGRADES:
		if map.get(id, false):
			economy.owned_equipment[id] = true
		else:
			economy.owned_equipment.erase(id)


## Applies and signals all active equipment after Main is fully in the tree.
func apply(main: Node) -> void:
	var economy: DirectiveEconomy = _get_directives(main)
	if economy == null:
		return

	if force_equipment_active:
		economy.set_equipment_available(true)

	var map: Dictionary = get_configured_upgrades()
	for id: StringName in ALL_UPGRADES:
		if map.get(id, false):
			economy.owned_equipment[id] = true
			economy.equipment_purchased.emit(id)
		else:
			economy.owned_equipment.erase(id)

	economy.equipment_availability_changed.emit()

	if unlock_apron_feed and main != null:
		var sorting_op: Node = main.get_node_or_null("SortingOperation")
		if sorting_op != null and sorting_op.has_method("_on_aircraft_unloaded"):
			sorting_op.call("_on_aircraft_unloaded")

	_has_applied = true


## Returns the map of upgrade ID to enabled state according to current preset or custom booleans.
func get_configured_upgrades() -> Dictionary:
	var result: Dictionary = {}
	match preset:
		Preset.ALL:
			for id: StringName in ALL_UPGRADES:
				result[id] = true
		Preset.NONE:
			for id: StringName in ALL_UPGRADES:
				result[id] = false
		Preset.LOGISTICS:
			for id: StringName in ALL_UPGRADES:
				result[id] = false
			result[&"turtle"] = true
			result[&"turtle_capacity_2"] = true
			result[&"turtle_capacity_3"] = true
			result[&"turtle_speed_2"] = true
			result[&"turtle_speed_3"] = true
			result[&"vacuum"] = true
		Preset.AUTOMATION_LINE:
			for id: StringName in ALL_UPGRADES:
				result[id] = false
			result[&"conveyor"] = true
			result[&"scanner"] = true
			result[&"flipper"] = true
			result[&"fast_motor"] = true
			result[&"vacuum"] = true
			result[&"opener"] = true
			result[&"laser_cutter"] = true
			result[&"hydraulic_cutters"] = true
			result[&"confiscator"] = true
			result[&"chute"] = true
		Preset.INSPECTION_TOOLS:
			for id: StringName in ALL_UPGRADES:
				result[id] = false
			result[&"uv_light"] = true
			result[&"seal_cutters"] = true
			result[&"master_key"] = true
			result[&"decoder"] = true
		Preset.WORKBENCH:
			for id: StringName in ALL_UPGRADES:
				result[id] = false
			result[&"opener"] = true
			result[&"laser_cutter"] = true
			result[&"hydraulic_cutters"] = true
			result[&"confiscator"] = true
			result[&"chute"] = true
		Preset.AMENITIES:
			for id: StringName in ALL_UPGRADES:
				result[id] = false
			result[&"tape_player"] = true
			result[&"cassette_set"] = true
			result[&"coffee_maker"] = true
			result[&"desk_fan"] = true
		Preset.CUSTOM:
			result[&"turtle"] = turtle
			result[&"turtle_capacity_2"] = turtle_capacity_2
			result[&"turtle_capacity_3"] = turtle_capacity_3
			result[&"turtle_speed_2"] = turtle_speed_2
			result[&"turtle_speed_3"] = turtle_speed_3
			result[&"vacuum"] = vacuum
			result[&"conveyor"] = conveyor
			result[&"scanner"] = scanner
			result[&"flipper"] = flipper
			result[&"fast_motor"] = fast_motor
			result[&"uv_light"] = uv_light
			result[&"seal_cutters"] = seal_cutters
			result[&"master_key"] = master_key
			result[&"decoder"] = decoder
			result[&"opener"] = opener
			result[&"laser_cutter"] = laser_cutter
			result[&"hydraulic_cutters"] = hydraulic_cutters
			result[&"confiscator"] = confiscator
			result[&"chute"] = chute
			result[&"tape_player"] = tape_player
			result[&"cassette_set"] = cassette_set
			result[&"coffee_maker"] = coffee_maker
			result[&"desk_fan"] = desk_fan

	# Apply runtime overrides if any
	for id: StringName in _active_overrides:
		result[id] = _active_overrides[id]

	_resolve_dependencies(result)
	return result


## Resolves prerequisite upgrade chains.
func _resolve_dependencies(map: Dictionary) -> void:
	if map.get(&"turtle_capacity_3", false) or map.get(&"turtle_capacity_2", false):
		map[&"turtle"] = true
	if map.get(&"turtle_capacity_3", false):
		map[&"turtle_capacity_2"] = true
	if map.get(&"turtle_speed_3", false) or map.get(&"turtle_speed_2", false):
		map[&"turtle"] = true
	if map.get(&"turtle_speed_3", false):
		map[&"turtle_speed_2"] = true
	if map.get(&"vacuum", false):
		map[&"turtle"] = true
		map[&"conveyor"] = true
	if map.get(&"scanner", false) or map.get(&"flipper", false) or map.get(&"fast_motor", false):
		map[&"conveyor"] = true
	if map.get(&"laser_cutter", false) or map.get(&"hydraulic_cutters", false):
		map[&"opener"] = true
	if map.get(&"cassette_set", false):
		map[&"tape_player"] = true


## Runtime helper: toggles an upgrade live during gameplay.
func set_equipment_enabled(id: StringName, enabled: bool) -> void:
	preset = Preset.CUSTOM
	_active_overrides[id] = enabled
	_sync_property_from_id(id, enabled)

	var economy: DirectiveEconomy = _get_directives()
	if economy == null:
		return

	if enabled:
		economy.owned_equipment[id] = true
		economy.equipment_purchased.emit(id)
		# Auto-enable parent if needed
		if id in [&"turtle_capacity_2", &"turtle_capacity_3", &"turtle_speed_2", &"turtle_speed_3"]:
			economy.owned_equipment[&"turtle"] = true
			economy.equipment_purchased.emit(&"turtle")
		if id == &"vacuum":
			economy.owned_equipment[&"turtle"] = true
			economy.equipment_purchased.emit(&"turtle")
			economy.owned_equipment[&"conveyor"] = true
			economy.equipment_purchased.emit(&"conveyor")
		if id in [&"scanner", &"flipper", &"fast_motor"]:
			economy.owned_equipment[&"conveyor"] = true
			economy.equipment_purchased.emit(&"conveyor")
		if id in [&"laser_cutter", &"hydraulic_cutters"]:
			economy.owned_equipment[&"opener"] = true
			economy.equipment_purchased.emit(&"opener")
		if id == &"cassette_set":
			economy.owned_equipment[&"tape_player"] = true
			economy.equipment_purchased.emit(&"tape_player")
	else:
		economy.owned_equipment.erase(id)
		economy.equipment_purchased.emit(id)

	economy.equipment_availability_changed.emit()


## Runtime helper: applies a preset live during gameplay.
func apply_preset(new_preset: Preset) -> void:
	preset = new_preset
	_active_overrides.clear()
	var map: Dictionary = get_configured_upgrades()
	for id: StringName in map:
		_sync_property_from_id(id, map[id])

	var economy: DirectiveEconomy = _get_directives()
	if economy == null:
		return

	for id: StringName in ALL_UPGRADES:
		if map.get(id, false):
			economy.owned_equipment[id] = true
			economy.equipment_purchased.emit(id)
		else:
			economy.owned_equipment.erase(id)

	economy.equipment_availability_changed.emit()


func is_equipment_enabled(id: StringName) -> bool:
	var economy: DirectiveEconomy = _get_directives()
	if economy != null:
		return economy.owns_equipment(id)
	return get_configured_upgrades().get(id, false)


func get_active_count() -> int:
	var economy: DirectiveEconomy = _get_directives()
	if economy == null:
		return 0
	var count: int = 0
	for id: StringName in ALL_UPGRADES:
		if economy.is_equipment_active(id):
			count += 1
	return count


func describe() -> String:
	var economy: DirectiveEconomy = _get_directives()
	if economy == null:
		return "Upgrades: unavailable"
	var count: int = 0
	for id: StringName in ALL_UPGRADES:
		if economy.is_equipment_active(id):
			count += 1
	var active_str: String = "ACTIVE" if economy.equipment_available else "dormant"
	var preset_name: String = "ALL" if count == ALL_UPGRADES.size() else ("NONE" if count == 0 else "Custom")
	return "Upgrades: %d/%d (%s, %s) [F1: Menu]" % [count, ALL_UPGRADES.size(), preset_name, active_str]


func _sync_property_from_id(id: StringName, value: bool) -> void:
	match id:
		&"turtle": turtle = value
		&"turtle_capacity_2": turtle_capacity_2 = value
		&"turtle_capacity_3": turtle_capacity_3 = value
		&"turtle_speed_2": turtle_speed_2 = value
		&"turtle_speed_3": turtle_speed_3 = value
		&"vacuum": vacuum = value
		&"conveyor": conveyor = value
		&"scanner": scanner = value
		&"flipper": flipper = value
		&"fast_motor": fast_motor = value
		&"uv_light": uv_light = value
		&"seal_cutters": seal_cutters = value
		&"master_key": master_key = value
		&"decoder": decoder = value
		&"opener": opener = value
		&"laser_cutter": laser_cutter = value
		&"hydraulic_cutters": hydraulic_cutters = value
		&"confiscator": confiscator = value
		&"chute": chute = value
		&"tape_player": tape_player = value
		&"cassette_set": cassette_set = value
		&"coffee_maker": coffee_maker = value
		&"desk_fan": desk_fan = value


func _get_directives(main: Node = null) -> DirectiveEconomy:
	if is_inside_tree():
		return get_node_or_null("/root/Directives") as DirectiveEconomy
	if main != null and main.is_inside_tree():
		return main.get_node_or_null("/root/Directives") as DirectiveEconomy
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree != null and tree.root != null:
		return tree.root.get_node_or_null("Directives") as DirectiveEconomy
	return null
