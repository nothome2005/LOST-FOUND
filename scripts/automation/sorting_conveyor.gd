class_name SortingConveyor
extends StaticBody3D

## The conveyor can accumulate a spaced queue behind an occupied exit.
signal bag_at_analyzer(bag: Suitcase)
signal bag_at_exit(bag: Suitcase)
signal entry_available

@export_range(0.1, 8.0, 0.1, "suffix:m/s") var belt_speed: float = 1.3
@export_range(1.0, 5.0, 0.1) var upgraded_multiplier: float = 4.0
## Minimum distance between consecutive cases on the base belt.
@export_range(0.65, 1.5, 0.05, "suffix:m") var bag_spacing: float = 0.95
## Tighter spacing unlocked by the High-Speed Conveyor Motor overdrive.
@export_range(0.55, 1.2, 0.05, "suffix:m") var fast_bag_spacing: float = 0.72

@onready var _economy: DirectiveEconomy = get_node("/root/Directives") as DirectiveEconomy
@onready var _entry: Marker3D = %Entry
@onready var _analysis: Marker3D = %Analysis
@onready var _exit: Marker3D = %Exit
@onready var _output: Marker3D = %Output
@onready var _belt_animation: AnimationPlayer = %BeltAnimation
@onready var _entry_manual: Node3D = %EntryManual
@onready var _rail_solid: Node3D = %RailSolid
@onready var _diverter_bay: Node3D = %DiverterBay
@onready var _tray_bridge: Node3D = %TrayBridge
@onready var _intake_sensor: Area3D = %IntakeSensor

class Position:
	var luggage: Suitcase
	var distance: float
	var scanned: bool
	var infeed_offset: Vector3
	var shadow_suppressed: bool
	var base_scale: Vector3 = Vector3.ONE

var bag: Suitcase:
	get:
		return _positions.front().luggage if not _positions.is_empty() else null
var installed: bool = false
var waiting_at_exit: bool
var _positions: Array[Position] = []
var _travel_direction: Vector3
var _exit_distance: float
var _analysis_distance: float
var _powered: bool


func _ready() -> void:
	_travel_direction = _entry.global_position.direction_to(_exit.global_position)
	_exit_distance = _entry.global_position.distance_to(_exit.global_position)
	_analysis_distance = _entry.global_position.distance_to(_analysis.global_position)
	_economy.equipment_purchased.connect(_refresh_drive)
	_economy.equipment_availability_changed.connect(_refresh_drive)
	set_installed(_economy.is_equipment_active(&"conveyor"))
	_refresh_drive(&"fast_motor")


## Shows or hides the physical conveyor line based on shop ownership.
func set_installed(value: bool) -> void:
	installed = value
	visible = value
	collision_layer = 1 if value else 0
	if _intake_sensor != null:
		_intake_sensor.monitoring = value
	set_physics_process(value)
	if not value:
		_belt_animation.pause()
	elif not _belt_animation.is_playing():
		_belt_animation.play(&"Idle")


func _refresh_drive(id: StringName = &"fast_motor") -> void:
	if id in [&"conveyor", &"fast_motor", &"flipper", &"vacuum"]:
		var has_conveyor: bool = _economy.is_equipment_active(&"conveyor")
		set_installed(has_conveyor)
		_powered = _economy.is_equipment_active(&"fast_motor")
		_belt_animation.speed_scale = upgraded_multiplier if _powered else 1.0
		var has_flipper: bool = has_conveyor and _economy.is_equipment_active(&"flipper")
		var has_vacuum: bool = has_conveyor and _economy.is_equipment_active(&"vacuum")
		_entry_manual.visible = not has_vacuum
		_rail_solid.visible = not has_flipper
		_diverter_bay.visible = has_flipper
		_tray_bridge.visible = has_conveyor and not has_flipper


func _active_spacing() -> float:
	return fast_bag_spacing if _powered else bag_spacing


## The physical feed surface accepts the existing interact-to-place action.
func can_accept(candidate: RigidBody3D) -> bool:
	return installed and candidate is BaggageBase and _entry_is_clear()


func has_capacity_for_feed() -> bool:
	return installed and _entry_is_clear()


func _entry_is_clear() -> bool:
	return _positions.is_empty() or _positions.back().distance >= _active_spacing()


## Describes the feed from the player interaction ray.
func get_placement_prompt(candidate: RigidBody3D) -> String:
	if not can_accept(candidate):
		return "Conveyor entry full"
	if candidate is Suitcase and (candidate as Suitcase).is_archivable_for_credit():
		return "E  ·  Feed the conveyor (express archive)"
	return "E  ·  Feed the conveyor"


func _on_intake_sensor_body_entered(body: Node3D) -> void:
	if not installed or not (body is BaggageBase):
		return
	var candidate: BaggageBase = body as BaggageBase
	if candidate.freeze or candidate.is_queued_for_deletion():
		return
	if candidate.has_meta(&"automation_handled") or candidate.has_meta(&"archive_in_transit") or candidate.inspection_view != null:
		return
	if can_accept(candidate):
		place_item.call_deferred(candidate)


func place_item(candidate: RigidBody3D, nozzle: Marker3D = null) -> bool:
	if not can_accept(candidate):
		return false
	var luggage: Suitcase = candidate as Suitcase
	if candidate is PileBag:
		luggage = (candidate as PileBag).prepare_live() as Suitcase
		if luggage != null:
			candidate.queue_free()
	if luggage == null:
		return false
	var slot: Position = Position.new()
	slot.luggage = luggage
	slot.base_scale = luggage.scale
	if nozzle != null:
		slot.infeed_offset = nozzle.global_position - _entry.global_position
		slot.shadow_suppressed = true
		_set_luggage_cast_shadow(luggage, false)
	luggage.begin_automatic_transfer(_entry)
	luggage.global_transform = _entry.global_transform
	luggage.global_position += slot.infeed_offset
	if nozzle != null:
		luggage.scale = slot.base_scale * 0.25
	luggage.show()
	_positions.append(slot)
	return true


func _physics_process(delta: float) -> void:
	if _positions.is_empty():
		return
	var entry_was_clear: bool = _entry_is_clear()
	var spacing: float = _active_spacing()
	var limit: float = _exit_distance
	var travel: float = belt_speed * (upgraded_multiplier if _powered else 1.0) * delta
	for slot: Position in _positions.duplicate():
		if not is_instance_valid(slot.luggage) or slot.luggage.is_queued_for_deletion():
			if slot == _positions.front():
				waiting_at_exit = false
			_positions.erase(slot)
			continue
		if slot.distance < limit:
			slot.distance = minf(slot.distance + travel, limit)
			var infeed_t: float = 1.0 - smoothstep(0.0, spacing * 0.5, slot.distance)
			var infeed: Vector3 = slot.infeed_offset * infeed_t
			if slot.shadow_suppressed and slot.distance >= 1.05:
				slot.shadow_suppressed = false
				_set_luggage_cast_shadow(slot.luggage, true)
			if slot.infeed_offset != Vector3.ZERO:
				slot.luggage.scale = slot.base_scale * lerpf(1.0, 0.25, infeed_t)
			slot.luggage.global_position = _entry.global_position + _travel_direction * slot.distance + infeed
		limit = slot.distance - spacing
		if not slot.scanned and slot.distance >= _analysis_distance:
			slot.scanned = true
			slot.luggage.mark_conveyor_checked()
			bag_at_analyzer.emit(slot.luggage)
	if not waiting_at_exit and not _positions.is_empty() and _positions.front().distance >= _exit_distance:
		waiting_at_exit = true
		bag_at_exit.emit(bag)
	if not entry_was_clear and _entry_is_clear():
		entry_available.emit()


## Releases the exit slot after a successful downstream handoff.
func release() -> void:
	waiting_at_exit = false
	var popped: Position = _positions.pop_front()
	if popped != null and is_instance_valid(popped.luggage):
		popped.luggage.scale = popped.base_scale
		if popped.shadow_suppressed:
			_set_luggage_cast_shadow(popped.luggage, true)
	if _entry_is_clear():
		entry_available.emit()


func _set_luggage_cast_shadow(root_node: Node, enabled: bool) -> void:
	var mode: GeometryInstance3D.ShadowCastingSetting = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if enabled else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child: Node in root_node.find_children("*", "GeometryInstance3D", true, false):
		(child as GeometryInstance3D).cast_shadow = mode


## Drops or stages the current bag onto the multi-slot IntakeTray buffer.
func unload_manually() -> bool:
	if not is_instance_valid(bag):
		return false
	var tray: IntakeTray = get_tree().get_first_node_in_group(&"intake_tray") as IntakeTray
	if is_instance_valid(tray):
		if not tray.can_accept_stack():
			return false
		var delivered: Suitcase = bag
		if tray.enqueue(delivered):
			release()
			return true
		return false
	for luggage: Node in get_tree().get_nodes_in_group(&"luggage"):
		var other: RigidBody3D = luggage as RigidBody3D
		if other != null and other != bag and other.collision_layer != 0 and other.global_position.distance_squared_to(_output.global_position) < 0.48:
			return false
	bag.place(_output.global_transform)
	release()
	return true
