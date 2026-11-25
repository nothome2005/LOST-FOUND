class_name GroundVacuum
extends AutomationStation

signal bag_ready

## Maximum number of cases drawn into the hopper in one cycle.
@export_range(1, 8, 1) var batch_capacity: int = 4
## Travel speed from the hold to the intake.
@export_range(2.0, 20.0, 0.5, "suffix:m/s") var suction_speed: float = 10.0
## Keeps the bags in separate lanes while they travel down the ramp.
@export_range(0.0, 0.5, 0.05, "suffix:m") var lane_spacing: float = 0.35
## Time for the final drop into the hopper.
@export_range(0.05, 0.5, 0.01, "suffix:s") var intake_duration: float = 0.16
## Total capacity of the hopper and its approach while the fast motor is installed.
@export_range(8, 32, 1) var continuous_capacity: int = 20
## Speed for sustained waves of arriving cases.
@export_range(8.0, 22.0, 0.5, "suffix:m/s") var continuous_speed: float = 15.0

@onready var _approach: Marker3D = %IntakeApproach
@onready var _mouth: Marker3D = %IntakeMouth
@onready var _wave_timer: Timer = %WaveTimer

var _buffer: Array[BaggageBase] = []
var _in_flight: int = 0


## Claims one batch of physical bags, regardless of whether the belt is available.
func pull_from(aircraft: An225Mriya, continuous: bool) -> void:
	_prune_buffer()
	if not installed or not _wave_timer.is_stopped():
		return
	if not continuous and (_in_flight > 0 or not _buffer.is_empty()):
		return
	var count: int = mini(batch_capacity, continuous_capacity - _in_flight - _buffer.size()) if continuous else batch_capacity
	var speed: float = continuous_speed if continuous else suction_speed
	var previous: int = _in_flight
	for index: int in range(count):
		var bag: BaggageBase = aircraft.nearest_cargo()
		if bag == null:
			break
		_in_flight += 1
		var lateral: float = (float(index) - (batch_capacity - 1) * 0.5) * lane_spacing
		_pull_bag(bag, aircraft.cargo_exit, aircraft.ramp_foot, lateral, index * 0.08, speed)
	if _in_flight > previous:
		_wave_timer.start()
		if not _audio.playing:
			run_cycle()


## Returns the next valid bag waiting inside the hopper.
func next_delivery() -> BaggageBase:
	_prune_buffer()
	return _buffer.front() if not _buffer.is_empty() else null


## Removes a bag from the hopper after the conveyor accepts it.
func finish_delivery() -> void:
	if not _buffer.is_empty():
		_buffer.pop_front()


func _prune_buffer() -> void:
	var valid_buffer: Array[BaggageBase] = []
	for item: BaggageBase in _buffer:
		if is_instance_valid(item) and not item.is_queued_for_deletion():
			valid_buffer.append(item)
	_buffer = valid_buffer


func _pull_bag(bag: BaggageBase, cargo_exit: Marker3D, ramp_foot: Marker3D, lane: float, delay: float, speed: float) -> void:
	bag.begin_automatic_transfer(self)
	var full_size: Vector3 = bag.scale
	var exit_point: Vector3 = cargo_exit.to_global(Vector3(lane, 0, 0))
	var foot_point: Vector3 = ramp_foot.to_global(Vector3(lane, 0, 0))
	var approach_point: Vector3 = _approach.global_position
	var exit_time: float = bag.global_position.distance_to(exit_point) / speed
	var ramp_time: float = exit_point.distance_to(foot_point) / speed
	var approach_time: float = foot_point.distance_to(approach_point) / speed
	var flat: Vector3 = Vector3(0, bag.global_rotation.y, 0)
	var banked: Vector3 = flat + Vector3(lane * 0.35, 0, 0.42)
	var pull: Tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	pull.tween_property(bag, "global_position", exit_point, exit_time).set_delay(delay).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)
	pull.tween_property(bag, "global_position", foot_point, ramp_time)
	pull.parallel().tween_property(bag, "global_rotation", banked, ramp_time * 0.45).set_trans(Tween.TRANS_SINE)
	pull.tween_property(bag, "global_position", approach_point, approach_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	pull.parallel().tween_property(bag, "global_rotation", flat, approach_time).set_trans(Tween.TRANS_SINE)
	pull.tween_property(bag, "global_position", _mouth.global_position, intake_duration).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	pull.parallel().tween_property(bag, "scale", full_size * 0.2, intake_duration)
	pull.tween_callback(_store_bag.bind(bag, full_size))


func _store_bag(bag: BaggageBase, full_size: Vector3) -> void:
	_in_flight = maxi(0, _in_flight - 1)
	if is_instance_valid(bag) and not bag.is_queued_for_deletion():
		bag.hide()
		bag.scale = full_size
		_buffer.append(bag)
		bag_ready.emit()
