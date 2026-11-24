extends Node3D

## Coordinates bag handoffs between the installed machinery in the hangar.
signal source_bag_collected(bag: RigidBody3D)

@export var original_pile: Node3D
@export var aircraft: An225Mriya
@export var service_door: HangarDoor
## Minimum interval between new cargo consignments with the powered feeder installed.
@export_range(1.0, 23.0, 0.1, "suffix:s") var powered_shipment_interval: float = 9.6

@onready var _economy: DirectiveEconomy = get_node("/root/Directives") as DirectiveEconomy
@onready var _line: SortingConveyor = %Conveyor
@onready var _turtle: BaggageTurtle = %BaggageTurtle
@onready var _charge_dock: Node3D = %ChargingStation
@onready var _vacuum_outlet: Node3D = %VacuumOutlet
@onready var _vacuum_nozzle: Marker3D = %VacuumNozzle
@onready var _vacuum: GroundVacuum = %Vacuum
@onready var _scanner: AutomationStation = %Analyzer
@onready var _flipper: AutomationStation = %Flipper
@onready var _bench: BenchAutomation = %BenchAutomation
@onready var _green: OmniLight3D = %PassLamp
@onready var _red: OmniLight3D = %HoldLamp
@onready var _alarm: AudioStreamPlayer3D = %QualityAlarm
@onready var _turtle_pickup: Marker3D = %TurtlePickup
@onready var _arrival_timer: Timer = %ShipmentTimer
@onready var _turtle_drop: Marker3D = %TurtleDrop
@onready var _bench_transfer: Marker3D = %BenchTransfer
@onready var _review_queue: ManualReviewQueue = %ManualReviewQueue
@onready var _press_cradle: StaticBody3D = %AutomaticPressCradle

var _archive: ArchiveLiftSystem
var _turtle_collecting_aircraft: bool
var _aircraft_unloaded: bool
var _routing_to_bench: bool


func _ready() -> void:
	_bench.workbench = get_tree().get_first_node_in_group(&"workbench") as StaticBody3D
	_review_queue.workbench = _bench.workbench
	_archive = get_tree().get_first_node_in_group(&"archive_lift") as ArchiveLiftSystem
	_economy.equipment_purchased.connect(_on_equipment_purchased)
	_economy.equipment_availability_changed.connect(_refresh_equipment)
	_refresh_equipment()


func _on_equipment_purchased(_id: StringName) -> void:
	_refresh_equipment()


func _refresh_equipment() -> void:
	var has_carrier: bool = _economy.is_equipment_active(&"turtle")
	_turtle.set_installed(has_carrier)
	_charge_dock.visible = has_carrier
	var has_vacuum: bool = _economy.is_equipment_active(&"vacuum")
	_vacuum_outlet.visible = has_vacuum
	var inline: bool = _uses_automatic_press()
	_bench.set_inline_layout(inline)
	_press_cradle.visible = inline
	_press_cradle.collision_layer = 1 if inline else 0
	if is_instance_valid(_archive):
		_archive.set_automatic_intake(_flipper.installed or _economy.is_equipment_active(&"chute"))
	if has_vacuum and not is_equal_approx(_arrival_timer.wait_time, powered_shipment_interval):
		_arrival_timer.wait_time = powered_shipment_interval
		if not _arrival_timer.is_stopped():
			_arrival_timer.start()


## Enables background operation once the feeder, diverter, press and arm are running.
func is_unattended() -> bool:
	return _vacuum.installed and _uses_automatic_press()


func _uses_automatic_press() -> bool:
	return _flipper.installed and _bench.has_automatic_processing()


func _on_dispatch_timeout() -> void:
	if _line.waiting_at_exit:
		_route_exit()
	if _turtle.state == BaggageTurtle.State.UNLOAD:
		_on_turtle_unload()
	if _vacuum.installed:
		_feed_vacuum()
		if _aircraft_unloaded and aircraft != null:
			_vacuum.pull_from(aircraft, _economy.is_equipment_active(&"fast_motor"))
	if _economy.is_equipment_active(&"turtle") and _turtle.state == BaggageTurtle.State.IDLE:
		_dispatch_turtle()


func _on_belt_entry_available() -> void:
	if _turtle.state == BaggageTurtle.State.UNLOAD:
		_on_turtle_unload()
	_feed_vacuum()


func _feed_vacuum() -> void:
	if not _vacuum.installed:
		return
	var pending: BaggageBase = _vacuum.next_delivery()
	if pending != null and _line.place_item(pending, _vacuum_nozzle):
		_vacuum.finish_delivery()


func _dispatch_turtle() -> void:
	var source: BaggageBase = _nearest_bag(original_pile, _turtle.global_position)
	if source != null:
		_turtle_collecting_aircraft = false
		_turtle.dispatch(source.global_position)
	elif _aircraft_unloaded and not _vacuum.installed and aircraft != null and aircraft.nearest_cargo() != null:
		if service_door != null and not service_door.is_open:
			service_door.toggle_door()
			return
		_turtle_collecting_aircraft = true
		_turtle.dispatch(_turtle_pickup.global_position)


func _nearest_bag(source: Node3D, origin: Vector3, radius: float = INF) -> BaggageBase:
	if not is_instance_valid(source):
		return null
	var closest: float = radius * radius
	var candidate: BaggageBase
	for child: Node in source.get_children():
		var bag: BaggageBase = child as BaggageBase
		if bag == null or bag.is_queued_for_deletion() or bag.collision_layer == 0 or not bag.can_pick_up():
			continue
		if bag.has_meta(&"automation_handled") or bag.inspection_view != null:
			continue
		var distance: float = origin.distance_squared_to(bag.global_position)
		if distance < closest:
			closest = distance
			candidate = bag
	return candidate


func _on_turtle_load() -> void:
	for index: int in range(_turtle.capacity()):
		var bag: BaggageBase = aircraft.nearest_cargo() if _turtle_collecting_aircraft else _nearest_bag(original_pile, _turtle.global_position, 2.5)
		if bag == null:
			break
		source_bag_collected.emit(bag)
		if _turtle_collecting_aircraft:
			bag.begin_automatic_transfer(self)
		var live: Suitcase = _manifest(bag)
		if live != null:
			_turtle.load_bag(live)
	if _turtle.cargo.is_empty():
		_turtle.finish_unload()
	else:
		_turtle.deliver(_turtle_drop.global_position)


func _on_turtle_unload() -> void:
	var top: BaggageBase = _turtle.top_bag()
	if top == null:
		_turtle.finish_unload()
		return
	if top is Suitcase and not _scanner.installed and not _flipper.installed:
		if _bench.deliver(top as Suitcase, false):
			top.set_meta(&"automation_handled", true)
			_turtle.finish_unload()
			return
	if _line.place_item(top):
		_turtle.finish_unload()


func _on_aircraft_unloaded() -> void:
	if _aircraft_unloaded:
		return
	_aircraft_unloaded = true
	_economy.set_equipment_available(true)
	_on_shipment_timeout()
	_arrival_timer.start()


func _on_shipment_timeout() -> void:
	_economy.issue_arrival_directive()
	if aircraft != null:
		aircraft.replenish_hold()


func _on_bag_at_analyzer(luggage: Suitcase) -> void:
	if not _scanner.installed:
		return
	var inspected: bool = _has_security_hit(luggage) or luggage.requires_manual_review()
	_green.visible = not inspected
	_red.visible = inspected
	_scanner.run_cycle(&"Hold" if inspected else &"Pass")


func _on_bag_at_exit(_luggage: Suitcase) -> void:
	_route_exit()


func _route_exit() -> void:
	if _routing_to_bench:
		return
	var luggage: Suitcase = _line.bag
	if not is_instance_valid(luggage):
		_line.release()
		return
	var manual_review: bool = luggage.requires_manual_review()
	if _flipper.installed and not manual_review and not _has_security_hit(luggage):
		if _archive_cleared(luggage):
			_line.release()
		return
	if _uses_automatic_press():
		var problem: String = _bench.automatic_opening_problem(luggage)
		if not problem.is_empty():
			if _queue_for_review(luggage, problem):
				_line.release()
		elif _bench.can_accept_automatic():
			_push_to_bench(luggage, false, true)
		return
	if manual_review:
		_review(luggage, "Protected shipment on the sorting line")
	if _flipper.installed:
		if _bench.can_deliver(luggage):
			_push_to_bench(luggage, manual_review)
	elif _bench.deliver(luggage, manual_review):
		luggage.set_meta(&"automation_handled", true)
		_line.release()
	elif not manual_review and _line.unload_manually():
		luggage.set_meta(&"automation_handled", true)


func _push_to_bench(luggage: Suitcase, manual_review: bool, automatic: bool = false) -> void:
	_routing_to_bench = true
	var belt_pose: Transform3D = luggage.global_transform
	_flipper.run_cycle()
	var push: Tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	push.tween_property(luggage, "global_position", _bench_transfer.global_position, 0.30).set_delay(0.05).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await push.finished
	var accepted: bool = _bench.accept_automatic(luggage) if automatic else _bench.deliver(luggage, manual_review, true)
	if accepted:
		luggage.set_meta(&"automation_handled", true)
		_line.release()
	else:
		luggage.global_transform = belt_pose
	_routing_to_bench = false


func _has_security_hit(luggage: Suitcase) -> bool:
	for record: BaggageSlotRecord in luggage.get_manifest().get_active_records():
		if _economy.is_item_prohibited(record.item_id):
			return true
	return false


func _manifest(candidate: BaggageBase) -> Suitcase:
	if candidate is PileBag:
		var luggage: Suitcase = (candidate as PileBag).prepare_live() as Suitcase
		if luggage != null:
			candidate.queue_free()
		return luggage
	return candidate as Suitcase


func _review(luggage: Suitcase, reason: String) -> void:
	if luggage.has_meta(&"manual_review"):
		return
	luggage.set_meta(&"manual_review", true)
	_alarm.pitch_scale = randf_range(0.9, 1.1)
	_alarm.play()
	_economy.notification_posted.emit("SIR, YOU NEED TO SEE THIS!", reason + " · Inspect at the workbench.", false)


func _queue_for_review(luggage: Suitcase, reason: String) -> bool:
	if not _review_queue.enqueue(luggage):
		return false
	_flipper.run_cycle()
	_alarm.pitch_scale = randf_range(0.9, 1.1)
	_alarm.play()
	_economy.notification_posted.emit("MANUAL REVIEW", reason + " · Case held at the review desk.", false)
	return true


func _archive_cleared(luggage: Suitcase) -> bool:
	return is_instance_valid(_archive) and _archive.receive_automation_delivery(luggage, _line.bag == luggage)


## Hands off bags from the press or bench chute once their route is available.
func receive_workshop_delivery(luggage: Suitcase) -> void:
	if not _archive_cleared(luggage):
		luggage.remove_meta(&"archive_in_transit")
		if luggage.opening != null:
			luggage.opening.close_for_archive()
		luggage.place(luggage.global_transform)
