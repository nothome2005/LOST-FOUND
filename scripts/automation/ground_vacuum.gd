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

@export_group("Apron Sweep")
## Also pulls loose/touched bags dropped outside the hangar on the apron, yard, ramp, or hold.
@export var sweep_apron: bool = true
## Minimum world X coordinate eligible for loose bag sweeping (outside the hangar east wall at X = 4.0).
@export_range(0.0, 40.0, 0.2, "suffix:m") var min_sweep_x: float = 4.6
## Maximum distance from the hopper mouth for sweeping loose outdoor bags.
@export_range(10.0, 140.0, 2.0, "suffix:m") var max_sweep_distance: float = 85.0

@onready var _approach: Marker3D = %IntakeApproach
@onready var _mouth: Marker3D = %IntakeMouth
@onready var _wave_timer: Timer = %WaveTimer

var _buffer: Array[BaggageBase] = []
var _in_flight: int = 0


## Claims one batch of physical bags (loose apron/hold bags first, then aircraft cargo shell).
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
		var bag: BaggageBase = _claim_next_bag(aircraft)
		if bag == null:
			break
		_in_flight += 1
		var lateral: float = (float(index) - (batch_capacity - 1) * 0.5) * lane_spacing
		_pull_bag(bag, aircraft, lateral, index * 0.08, speed)
	if _in_flight > previous:
		_wave_timer.start()
		if not _audio.playing:
			run_cycle()


func _claim_next_bag(aircraft: An225Mriya) -> BaggageBase:
	if sweep_apron:
		var loose: BaggageBase = _nearest_loose_outdoor_bag(aircraft)
		if loose != null:
			return loose
	return aircraft.nearest_cargo() if aircraft != null else null


func _nearest_loose_outdoor_bag(aircraft: An225Mriya) -> BaggageBase:
	var origin: Vector3 = _approach.global_position
	var max_dist_sq: float = max_sweep_distance * max_sweep_distance
	var nearest: BaggageBase
	var closest: float = max_dist_sq
	var tree: SceneTree = get_tree()
	if tree == null:
		return null

	for node: Node in tree.get_nodes_in_group(&"luggage"):
		var bag: BaggageBase = node as BaggageBase
		if not _is_sweepable_loose_bag(bag):
			continue
		if bag.global_position.x < min_sweep_x:
			continue
		if aircraft != null and not aircraft.cargo_accessible and aircraft.is_point_in_hold(bag.global_position):
			continue
		var dist_sq: float = origin.distance_squared_to(bag.global_position)
		if dist_sq < closest:
			closest = dist_sq
			nearest = bag

	var optimizer: Node = tree.get_first_node_in_group(&"world_baggage_optimizer")
	if optimizer != null and optimizer.has_method(&"peek_nearest_record_dist_sq") and optimizer.has_method(&"claim_nearest_record"):
		var record_dist_sq: float = float(optimizer.call(&"peek_nearest_record_dist_sq", origin, min_sweep_x, closest))
		if record_dist_sq < closest:
			var expanded: BaggageBase = optimizer.call(&"claim_nearest_record", origin, min_sweep_x, closest) as BaggageBase
			if expanded != null:
				return expanded
	return nearest


func _is_sweepable_loose_bag(bag: BaggageBase) -> bool:
	if not is_instance_valid(bag) or bag.is_queued_for_deletion() or not bag.visible or bag.collision_layer == 0 or bag.freeze:
		return false
	if bag.has_meta(&"cargo_coord") or bag.get_collision_layer_value(BaggageBase.PILE_DECOR_LAYER):
		return false
	if not bag.can_pick_up() or bag.inspection_view != null or bag.is_in_group(&"tutorial_starter"):
		return false
	if bag.has_meta(&"automation_handled") or bag.has_meta(&"archive_in_transit"):
		return false
	if _is_on_any_cart(bag):
		return false
	return true


func _is_on_any_cart(bag: BaggageBase) -> bool:
	var cursor: Node = bag.get_parent()
	while is_instance_valid(cursor):
		if cursor.is_in_group(&"luggage_cart") or cursor.is_in_group(&"push_cart"):
			return true
		cursor = cursor.get_parent()
	var tree: SceneTree = get_tree()
	if tree != null:
		for cart: Node in tree.get_nodes_in_group(&"push_cart"):
			if is_instance_valid(cart) and cart.has_method(&"is_bag_on_cart") and bool(cart.call(&"is_bag_on_cart", bag)):
				return true
	return false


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


func _pull_bag(bag: BaggageBase, aircraft: An225Mriya, lane: float, delay: float, speed: float) -> void:
	var start_pos: Vector3 = bag.global_position
	var in_hold: bool = aircraft != null and aircraft.is_point_in_hold(start_pos)
	var on_ramp: bool = not in_hold and aircraft != null and aircraft.is_point_on_ramp(start_pos)

	bag.begin_automatic_transfer(self)
	var full_size: Vector3 = bag.scale
	var approach_point: Vector3 = _approach.global_position
	var flat: Vector3 = Vector3(0, bag.global_rotation.y, 0)
	var banked: Vector3 = flat + Vector3(lane * 0.35, 0, 0.42)
	var pull: Tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)

	if in_hold and aircraft.cargo_exit != null and aircraft.ramp_foot != null:
		var exit_point: Vector3 = aircraft.cargo_exit.to_global(Vector3(lane, 0, 0))
		var foot_point: Vector3 = aircraft.ramp_foot.to_global(Vector3(lane, 0, 0))
		var exit_time: float = maxf(0.08, start_pos.distance_to(exit_point) / speed)
		var ramp_time: float = maxf(0.08, exit_point.distance_to(foot_point) / speed)
		var approach_time: float = maxf(0.08, foot_point.distance_to(approach_point) / speed)
		pull.tween_property(bag, "global_position", exit_point, exit_time).set_delay(delay).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_CUBIC)
		pull.tween_property(bag, "global_position", foot_point, ramp_time)
		pull.parallel().tween_property(bag, "global_rotation", banked, ramp_time * 0.45).set_trans(Tween.TRANS_SINE)
		pull.tween_property(bag, "global_position", approach_point, approach_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		pull.parallel().tween_property(bag, "global_rotation", flat, approach_time).set_trans(Tween.TRANS_SINE)
	elif on_ramp and aircraft.ramp_foot != null:
		var foot_point: Vector3 = aircraft.ramp_foot.to_global(Vector3(lane, 0, 0))
		var ramp_time: float = maxf(0.08, start_pos.distance_to(foot_point) / speed)
		var approach_time: float = maxf(0.08, foot_point.distance_to(approach_point) / speed)
		pull.tween_property(bag, "global_position", foot_point, ramp_time).set_delay(delay).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		pull.parallel().tween_property(bag, "global_rotation", banked, ramp_time * 0.5).set_trans(Tween.TRANS_SINE)
		pull.tween_property(bag, "global_position", approach_point, approach_time).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		pull.parallel().tween_property(bag, "global_rotation", flat, approach_time).set_trans(Tween.TRANS_SINE)
	else:
		var dist: float = start_pos.distance_to(approach_point)
		var arc_h: float = clampf(dist * 0.12, 0.9, 2.8)
		var lift_point: Vector3 = start_pos.lerp(approach_point, 0.45) + Vector3(0.0, arc_h, lane * 0.5)
		var lift_time: float = maxf(0.10, start_pos.distance_to(lift_point) / speed)
		var drop_time: float = maxf(0.10, lift_point.distance_to(approach_point) / speed)
		pull.tween_property(bag, "global_position", lift_point, lift_time).set_delay(delay).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		pull.parallel().tween_property(bag, "global_rotation", banked, lift_time).set_trans(Tween.TRANS_SINE)
		pull.tween_property(bag, "global_position", approach_point, drop_time).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_SINE)
		pull.parallel().tween_property(bag, "global_rotation", flat, drop_time).set_trans(Tween.TRANS_SINE)

	pull.tween_property(bag, "global_position", _mouth.global_position, intake_duration).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	pull.parallel().tween_property(bag, "scale", full_size * 0.2, intake_duration)
	pull.tween_callback(_store_bag.bind(bag, full_size))


func _store_bag(bag: Variant, full_size: Vector3) -> void:
	_in_flight = maxi(0, _in_flight - 1)
	if is_instance_valid(bag) and bag is BaggageBase and not (bag as BaggageBase).is_queued_for_deletion():
		var live_bag: BaggageBase = bag as BaggageBase
		live_bag.hide()
		live_bag.scale = full_size
		_buffer.append(live_bag)
		bag_ready.emit()
