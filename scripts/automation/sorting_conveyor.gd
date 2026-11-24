class_name SortingConveyor
extends StaticBody3D

## A single-lane belt keeps custody of a bag until its destination accepts it.
signal bag_at_analyzer(bag: Suitcase)
signal bag_at_exit(bag: Suitcase)

@export_range(0.1, 8.0, 0.1, "suffix:m/s") var belt_speed: float = 1.3
@export_range(1.0, 4.0, 0.1) var upgraded_multiplier: float = 2.0

@onready var _economy: DirectiveEconomy = get_node("/root/Directives") as DirectiveEconomy
@onready var _entry: Marker3D = %Entry
@onready var _analysis: Marker3D = %Analysis
@onready var _exit: Marker3D = %Exit
@onready var _output: Marker3D = %Output
@onready var _belt_animation: AnimationPlayer = %BeltAnimation

var bag: Suitcase
var waiting_at_exit: bool
var _entry_reserved: bool


func _ready() -> void:
	_economy.equipment_purchased.connect(_refresh_drive)
	_economy.equipment_availability_changed.connect(_refresh_drive)
	_refresh_drive(&"fast_motor")


func _refresh_drive(id: StringName = &"fast_motor") -> void:
	if id == &"fast_motor":
		_belt_animation.speed_scale = upgraded_multiplier if _economy.is_equipment_active(id) else 1.0


## The physical feed surface accepts the existing interact-to-place action.
func can_accept(candidate: RigidBody3D) -> bool:
	return candidate is BaggageBase and not _entry_reserved and not is_instance_valid(bag)


## Prevents other feeders from occupying the belt during a vacuum delivery.
func reserve_entry() -> bool:
	if _entry_reserved or is_instance_valid(bag):
		return false
	_entry_reserved = true
	return true


func cancel_entry_reservation() -> void:
	_entry_reserved = false


## Describes the feed from the player interaction ray.
func get_placement_prompt(candidate: RigidBody3D) -> String:
	return "E  ·  Feed the conveyor" if can_accept(candidate) else "Conveyor occupied"


func place_item(candidate: RigidBody3D) -> bool:
	if not can_accept(candidate):
		return false
	var luggage: Suitcase = candidate as Suitcase
	if candidate is PileBag:
		luggage = (candidate as PileBag).prepare_live() as Suitcase
		if luggage != null:
			candidate.queue_free()
	if luggage == null:
		return false
	bag = luggage
	bag.begin_automatic_transfer(_entry)
	bag.global_transform = _entry.global_transform
	_run_belt(bag)
	return true


func _run_belt(luggage: Suitcase) -> void:
	await _travel(luggage, _analysis)
	if luggage != bag or not is_instance_valid(luggage):
		return
	bag_at_analyzer.emit(luggage)
	await _travel(luggage, _exit)
	if luggage != bag or not is_instance_valid(luggage):
		return
	waiting_at_exit = true
	bag_at_exit.emit(luggage)


func _travel(luggage: Suitcase, destination: Marker3D) -> void:
	var rate: float = belt_speed
	if _economy.is_equipment_active(&"fast_motor"):
		rate *= upgraded_multiplier
	var distance: float = luggage.global_position.distance_to(destination.global_position)
	var travel: Tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	travel.tween_property(luggage, "global_position", destination.global_position, distance / rate)
	await travel.finished


## Releases the exit slot after a successful downstream handoff.
func release() -> void:
	waiting_at_exit = false
	bag = null


## Drops the current bag into the manual collection area.
func unload_manually() -> bool:
	if not is_instance_valid(bag):
		return false
	for luggage: Node in get_tree().get_nodes_in_group(&"luggage"):
		var other: RigidBody3D = luggage as RigidBody3D
		if other != null and other != bag and other.collision_layer != 0 and other.global_position.distance_squared_to(_output.global_position) < 0.48:
			return false
	bag.place(_output.global_transform)
	release()
	return true
