extends Node3D

## Coordinates bag handoffs between the installed machinery in the hangar.
signal source_bag_collected(bag: RigidBody3D)

@export var original_pile: Node3D
@export var aircraft: An225Mriya
@export var service_door: HangarDoor
@export var arrival_scenes: Array[PackedScene]
@export_range(1, 12, 1) var apron_capacity: int = 5
## Interval between apron consignments with the powered feeder installed.
@export_range(1.0, 23.0, 0.1, "suffix:s") var powered_shipment_interval: float = 2.4

@onready var _economy: DirectiveEconomy = get_node("/root/Directives") as DirectiveEconomy
@onready var _line: SortingConveyor = %Conveyor
@onready var _turtle: BaggageTurtle = %BaggageTurtle
@onready var _charge_dock: Node3D = %ChargingStation
@onready var _vacuum_outlet: Node3D = %VacuumOutlet
@onready var _vacuum: AutomationStation = %Vacuum
@onready var _scanner: AutomationStation = %Analyzer
@onready var _flipper: AutomationStation = %Flipper
@onready var _bench: BenchAutomation = %BenchAutomation
@onready var _green: OmniLight3D = %PassLamp
@onready var _red: OmniLight3D = %HoldLamp
@onready var _alarm: AudioStreamPlayer3D = %QualityAlarm
@onready var _arrivals: Node3D = %ApronArrivals
@onready var _arrival_timer: Timer = %ShipmentTimer
@onready var _turtle_drop: Marker3D = %TurtleDrop
@onready var _archive_entry: Marker3D = %ArchiveDelivery
@onready var _bench_transfer: Marker3D = %BenchTransfer
@onready var _review_queue: ManualReviewQueue = %ManualReviewQueue
@onready var _press_cradle: StaticBody3D = %AutomaticPressCradle

var _archive: ArchiveLiftSystem
var _incoming: Suitcase
var _collection_pile: Node3D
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
	if _vacuum.installed and _line.bag == null and _incoming == null:
		_collect_vacuum(_next_apron_bag())
	if not _economy.is_equipment_active(&"turtle"):
		return
	if _turtle.state == BaggageTurtle.State.IDLE:
		_collection_pile = original_pile
		var source: BaggageBase = _nearest_bag(_collection_pile, _turtle.global_position) if _collection_pile != null else null
		if source == null and _aircraft_unloaded and not _vacuum.installed:
			_collection_pile = _arrivals
			source = _nearest_bag(_arrivals, _turtle.global_position)
			if source != null and service_door != null and not service_door.is_open:
				service_door.toggle_door()
				return
		if source != null:
			_turtle.dispatch(source.global_position)


func _nearest_bag(source: Node3D, origin: Vector3, radius: float = INF) -> BaggageBase:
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


func _next_apron_bag() -> BaggageBase:
	if not _aircraft_unloaded:
		return null
	var apron: BaggageBase = _nearest_bag(_arrivals, _vacuum.global_position)
	if apron != null:
		return apron
	if aircraft != null and aircraft.cargo_hold != null:
		return _nearest_bag(aircraft.cargo_hold, _vacuum.global_position)
	return null


func _on_turtle_load() -> void:
	if is_instance_valid(_collection_pile):
		for index: int in range(_turtle.capacity()):
			var bag: BaggageBase = _nearest_bag(_collection_pile, _turtle.global_position, 2.5)
			if bag == null:
				break
			source_bag_collected.emit(bag)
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
	if arrival_scenes.is_empty() or _arrivals.get_child_count() >= apron_capacity:
		return
	var source: PackedScene = arrival_scenes.pick_random()
	var bag: BaggageBase = source.instantiate() as BaggageBase
	bag.shipment_seed = -1
	var lane: float = float(_arrivals.get_child_count() % 3 - 1) * 0.72
	bag.position = Vector3(lane, 0.43, randf_range(-0.7, 0.7))
	_arrivals.add_child(bag)
	bag.freeze = false


func _on_vacuum_intake(body: Node3D) -> void:
	if body is BaggageBase:
		_collect_vacuum.call_deferred(body)


func _collect_vacuum(candidate: BaggageBase) -> void:
	if not _vacuum.installed or _incoming != null or not is_instance_valid(candidate) or candidate.is_queued_for_deletion():
		return
	if candidate.collision_layer == 0 or candidate.has_meta(&"automation_handled") or not candidate.can_pick_up():
		return
	if not _line.reserve_entry():
		return
	var luggage: Suitcase = _manifest(candidate)
	if luggage == null:
		_line.cancel_entry_reservation()
		return
	_incoming = luggage
	var intake: Vector3 = _vacuum.global_position + Vector3.UP * 0.52
	luggage.begin_automatic_transfer(_vacuum)
	_vacuum.run_cycle()
	var transport: Tween = create_tween()
	transport.tween_property(luggage, "global_position", intake, 0.48).set_ease(Tween.EASE_IN)
	transport.tween_property(luggage, "scale", Vector3.ONE * 0.20, 0.17)
	await transport.finished
	luggage.scale = Vector3.ONE
	_line.cancel_entry_reservation()
	if not _line.place_item(luggage):
		luggage.place(Transform3D(Basis.IDENTITY, intake + Vector3.RIGHT))
	_incoming = null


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
		_archive_cleared(luggage)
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
	push.tween_property(luggage, "global_position", _bench_transfer.global_position, 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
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


func _archive_cleared(luggage: Suitcase) -> void:
	luggage.set_meta(&"archive_in_transit", true)
	luggage.begin_automatic_transfer(_archive_entry)
	var transfer: Tween = create_tween()
	transfer.tween_property(luggage, "global_position", _archive_entry.global_position, 0.54)
	await transfer.finished
	receive_chute_delivery(luggage)


## Shares the archive intake with the equipment and roller chute.
func receive_chute_delivery(luggage: Suitcase) -> void:
	if not is_instance_valid(_archive):
		luggage.queue_free()
		return
	_archive.receive_automation_delivery(luggage)
