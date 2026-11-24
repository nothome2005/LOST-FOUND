class_name GroundVacuum
extends AutomationStation

## Maximum number of cases drawn into the hopper in one cycle.
@export_range(1, 8, 1) var batch_capacity: int = 4
## Travel speed from the hold to the intake.
@export_range(2.0, 20.0, 0.5, "suffix:m/s") var suction_speed: float = 10.0
## Keeps the bags in separate lanes while they travel down the ramp.
@export_range(0.0, 0.5, 0.05, "suffix:m") var lane_spacing: float = 0.35
## Time for the final drop into the hopper.
@export_range(0.05, 0.5, 0.01, "suffix:s") var intake_duration: float = 0.16

@onready var _approach: Marker3D = %IntakeApproach
@onready var _mouth: Marker3D = %IntakeMouth

var _buffer: Array[BaggageBase] = []
var _in_flight: int = 0


## Claims one batch of physical bags, regardless of whether the belt is available.
func pull_from(aircraft: An225Mriya) -> void:
	if not installed or _in_flight > 0 or not _buffer.is_empty():
		return
	for index: int in range(batch_capacity):
		var bag: BaggageBase = aircraft.nearest_cargo()
		if bag == null:
			break
		_in_flight += 1
		var lateral: float = (float(index) - (batch_capacity - 1) * 0.5) * lane_spacing
		_pull_bag(bag, aircraft.cargo_exit, aircraft.ramp_foot, lateral, index * 0.08)
	if _in_flight > 0:
		run_cycle()


## Returns the next bag waiting inside the hopper.
func next_delivery() -> BaggageBase:
	return _buffer.front() if not _buffer.is_empty() else null


## Removes a bag from the hopper after the conveyor accepts it.
func finish_delivery() -> void:
	_buffer.pop_front()


func _pull_bag(bag: BaggageBase, cargo_exit: Marker3D, ramp_foot: Marker3D, lane: float, delay: float) -> void:
	bag.begin_automatic_transfer(self)
	var full_size: Vector3 = bag.scale
	var exit_point: Vector3 = cargo_exit.to_global(Vector3(lane, 0, 0))
	var foot_point: Vector3 = ramp_foot.to_global(Vector3(lane, 0, 0))
	var approach_point: Vector3 = _approach.global_position
	var exit_time: float = bag.global_position.distance_to(exit_point) / suction_speed
	var ramp_time: float = exit_point.distance_to(foot_point) / suction_speed
	var approach_time: float = foot_point.distance_to(approach_point) / suction_speed
	var pull: Tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	pull.tween_property(bag, "global_position", exit_point, exit_time).set_delay(delay).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)
	pull.tween_property(bag, "global_position", foot_point, ramp_time)
	pull.tween_property(bag, "global_position", approach_point, approach_time)
	pull.tween_property(bag, "global_position", _mouth.global_position, intake_duration).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	pull.parallel().tween_property(bag, "scale", full_size * 0.2, intake_duration)
	pull.tween_callback(_store_bag.bind(bag, full_size))


func _store_bag(bag: BaggageBase, full_size: Vector3) -> void:
	_in_flight -= 1
	if is_instance_valid(bag):
		bag.hide()
		bag.scale = full_size
		_buffer.append(bag)
