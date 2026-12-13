extends Node3D

## Coordinates bag handoffs between the installed machinery in the hangar.
signal source_bag_collected(bag: RigidBody3D)
## Reports a successful player request for a conveyor or review case.
signal workbench_bag_summoned(bag: RigidBody3D)
## Reports delivery of a flagged case where the player can inspect it.
signal manual_review_requested

@export var original_pile: Node3D
@export var aircraft: An225Mriya
@export var service_door: HangarDoor
## Minimum interval between new cargo consignments with the powered feeder installed.
@export_range(1.0, 23.0, 0.1, "suffix:s") var powered_shipment_interval: float = 9.6
## Maximum number of bags the turtle will stage in the hangar drop piles.
@export_range(4, 24, 1) var max_drop_pile_bags: int = 12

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
@onready var _turtle_conveyor_drop: Marker3D = %TurtleConveyorDrop
@onready var _bench_transfer: Marker3D = %BenchTransfer
@onready var _review_queue: ManualReviewQueue = %ManualReviewQueue
@onready var _chute: AutomationStation = %Chute

var _archive: ArchiveLiftSystem
var _intake_tray: IntakeTray
var _turtle_collecting_aircraft: bool
var _aircraft_unloaded: bool
var _routing_to_bench: bool
var _dispatched_source: BaggageBase
var _unreachable_until: Dictionary = {}
var _turtle_drop_index: int = 0
var _fast_motor_active: bool = false


func _ready() -> void:
	_bench.workbench = get_tree().get_first_node_in_group(&"workbench") as StaticBody3D
	_review_queue.workbench = _bench.workbench
	_archive = get_tree().get_first_node_in_group(&"archive_lift") as ArchiveLiftSystem
	_intake_tray = get_tree().get_first_node_in_group(&"intake_tray") as IntakeTray
	if is_instance_valid(_intake_tray):
		if not _intake_tray.batch_archive_requested.is_connected(_on_tray_batch_archive_requested):
			_intake_tray.batch_archive_requested.connect(_on_tray_batch_archive_requested)
		if not _intake_tray.workbench_send_requested.is_connected(_on_tray_workbench_send_requested):
			_intake_tray.workbench_send_requested.connect(_on_tray_workbench_send_requested)
	_economy.equipment_purchased.connect(_on_equipment_purchased)
	_economy.equipment_availability_changed.connect(_refresh_equipment)
	_refresh_equipment()


func _on_equipment_purchased(_id: StringName) -> void:
	_refresh_equipment()


func _refresh_equipment() -> void:
	var has_conveyor: bool = _economy.is_equipment_active(&"conveyor")
	_line.set_installed(has_conveyor)
	var has_scanner: bool = has_conveyor and _economy.is_equipment_active(&"scanner")
	var has_flipper: bool = has_scanner and _economy.is_equipment_active(&"flipper")
	_fast_motor_active = has_conveyor and _economy.is_equipment_active(&"fast_motor")
	var show_intake_tray: bool = has_conveyor and not has_flipper
	if not is_instance_valid(_intake_tray):
		_intake_tray = get_tree().get_first_node_in_group(&"intake_tray") as IntakeTray
	if is_instance_valid(_intake_tray):
		var was_visible: bool = _intake_tray.visible
		_intake_tray.visible = show_intake_tray
		_intake_tray.collision_layer = 1 if show_intake_tray else 0
		if was_visible and not show_intake_tray and has_flipper:
			_drain_intake_tray_on_flipper_install.call_deferred()
	var has_carrier: bool = _economy.is_equipment_active(&"turtle")
	_turtle.set_installed(has_carrier)
	_charge_dock.visible = has_carrier
	var has_vacuum: bool = has_conveyor and _economy.is_equipment_active(&"vacuum")
	_vacuum_outlet.visible = has_vacuum
	if not has_scanner:
		_green.visible = false
		_red.visible = false
	var inline: bool = has_flipper and _economy.is_equipment_active(&"opener") and _economy.is_equipment_active(&"confiscator")
	_bench.set_inline_layout(inline)
	_bench.set_overdrive(_fast_motor_active)
	_review_queue.visible = has_scanner or has_flipper or _review_queue.pending_count() > 0
	_review_queue.collision_layer = 1 if _review_queue.visible else 0
	var has_chute: bool = _economy.is_equipment_active(&"chute")
	var press_bridge: Node3D = _chute.get_node_or_null("%PressBridge") as Node3D
	if press_bridge != null:
		press_bridge.visible = false
	if is_instance_valid(_archive):
		_archive.set_automatic_intake(has_flipper or has_chute, has_flipper, inline, has_chute)
		_archive.set_overdrive(_fast_motor_active)
	if has_vacuum and not is_equal_approx(_arrival_timer.wait_time, powered_shipment_interval):
		_arrival_timer.wait_time = powered_shipment_interval
		if not _arrival_timer.is_stopped():
			_arrival_timer.start()


func _drain_intake_tray_on_flipper_install() -> void:
	if not is_instance_valid(_intake_tray):
		return
	for bag: Suitcase in _intake_tray.drain_all():
		if not is_instance_valid(bag) or bag.is_queued_for_deletion():
			continue
		if bag.is_archivable_for_credit() and _archive_cleared(bag, ArchiveReceiver.IntakeBranch.MAIN):
			continue
		_review_queue.enqueue(bag)


## Enables background operation once the feeder, diverter, press and arm are running.
func is_unattended() -> bool:
	return _vacuum.installed and _uses_automatic_press()


func _uses_automatic_press() -> bool:
	return _flipper.installed and _scanner.installed and _bench.has_automatic_processing()


func _on_dispatch_timeout() -> void:
	if _line.waiting_at_exit:
		_route_exit()
	if _turtle.state == BaggageTurtle.State.UNLOAD:
		_on_turtle_unload()
	_keep_door_open_for_turtle()
	if _vacuum.installed:
		_feed_vacuum()
		if _aircraft_unloaded and aircraft != null and _has_downstream_buffer_space():
			_vacuum.pull_from(aircraft, _fast_motor_active)
	if _economy.is_equipment_active(&"turtle") and _turtle.can_accept_dispatch():
		_dispatch_turtle()


func _has_downstream_buffer_space() -> bool:
	if _flipper.installed:
		return true
	if _line.has_capacity_for_feed():
		return true
	return is_instance_valid(_intake_tray) and _intake_tray.visible and _intake_tray.can_accept_stack()


func _keep_door_open_for_turtle() -> void:
	if not _economy.is_equipment_active(&"turtle") or service_door == null or service_door.is_locked or service_door.is_open:
		return
	var active_leg: bool = _turtle.state in [BaggageTurtle.State.GO_TO_PILE, BaggageTurtle.State.GO_TO_DROP, BaggageTurtle.State.GO_TO_DOCK]
	if active_leg and (_turtle_collecting_aircraft or _turtle.global_position.x > 3.1):
		service_door.toggle_door()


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
	if _line.installed:
		if not _has_downstream_buffer_space():
			_return_turtle_to_dock()
			return
	elif _count_drop_pile_bags() >= max_drop_pile_bags:
		_return_turtle_to_dock()
		return
	var source: BaggageBase = _nearest_bag(original_pile, _turtle.global_position, INF, true)
	if source != null:
		_dispatched_source = source
		_turtle_collecting_aircraft = false
		_turtle.dispatch(source.global_position)
		return
	if _aircraft_unloaded and aircraft != null and aircraft.nearest_cargo() != null:
		if service_door != null:
			if service_door.is_locked:
				return
			if not service_door.is_open:
				service_door.toggle_door()
				return
			if not service_door.is_fully_open():
				return
		_dispatched_source = null
		_turtle_collecting_aircraft = true
		_turtle.dispatch(_turtle_pickup.global_position)
		return
	_return_turtle_to_dock()


func _return_turtle_to_dock() -> void:
	if _turtle.state == BaggageTurtle.State.IDLE and _turtle.cargo.is_empty():
		var dock_pos: Vector3 = _charge_dock.global_position + Vector3(0, 0.01, -0.42)
		if Vector2(_turtle.global_position.x - dock_pos.x, _turtle.global_position.z - dock_pos.z).length() > 0.35:
			_turtle.return_to_dock(dock_pos, 0.0)


func _count_drop_pile_bags() -> int:
	if not is_instance_valid(_turtle_drop):
		return 0
	var count: int = _turtle.cargo.size()
	var drop_origin: Vector3 = _turtle_drop.global_position
	for node: Node in get_tree().get_nodes_in_group(&"luggage"):
		var bag: BaggageBase = node as BaggageBase
		if bag == null or bag.is_queued_for_deletion() or bag.collision_layer == 0:
			continue
		if bag.has_meta(&"automation_handled") or bag.has_meta(&"archive_in_transit") or bag.inspection_view != null:
			continue
		if bag.global_position.distance_squared_to(drop_origin) <= 4.0:
			count += 1
	return count


func _nearest_bag(source: Node3D, origin: Vector3, radius: float = INF, check_reachable: bool = false) -> BaggageBase:
	if not is_instance_valid(source):
		return null
	var now_s: float = Time.get_ticks_msec() * 0.001
	var closest: float = radius * radius
	var candidate: BaggageBase
	for child: Node in source.get_children():
		var bag: BaggageBase = child as BaggageBase
		if not _is_bag_collectible(bag, now_s, check_reachable):
			continue
		var distance: float = origin.distance_squared_to(bag.global_position)
		if distance < closest:
			closest = distance
			candidate = bag
	return candidate


func _is_bag_collectible(bag: BaggageBase, now_s: float, check_reachable: bool) -> bool:
	if bag == null or bag.is_queued_for_deletion() or bag.collision_layer == 0 or not bag.can_pick_up():
		return false
	if bag.has_meta(&"automation_handled") or bag.has_meta(&"archive_in_transit") or bag.inspection_view != null:
		return false
	if bag.global_position.y > 1.25:
		return false
	if bag is Suitcase:
		var suitcase: Suitcase = bag as Suitcase
		if suitcase.is_archivable_for_credit():
			return false
		if suitcase.contents_data != null and suitcase.contents_data.is_generated and not suitcase.contents_data.awaiting_first_open:
			return false
	if is_instance_valid(_archive) and _archive.luggage_detector != null and _archive.luggage_detector.overlaps_body(bag):
		return false
	if not _line.installed and is_instance_valid(_turtle_drop) and bag.global_position.distance_squared_to(_turtle_drop.global_position) < 4.0:
		return false
	if float(_unreachable_until.get(bag.get_instance_id(), 0.0)) > now_s:
		return false
	if check_reachable and not _is_bag_nav_reachable(bag):
		return false
	return true


func _is_bag_nav_reachable(bag: BaggageBase) -> bool:
	var nav_map: RID = _turtle.get_world_3d().navigation_map
	if not nav_map.is_valid() or NavigationServer3D.map_get_iteration_id(nav_map) == 0:
		return true
	var closest: Vector3 = NavigationServer3D.map_get_closest_point(nav_map, bag.global_position)
	return Vector2(closest.x - bag.global_position.x, closest.z - bag.global_position.z).length() <= 2.1


func _mark_bag_unreachable(bag: BaggageBase) -> void:
	if is_instance_valid(bag):
		_unreachable_until[bag.get_instance_id()] = Time.get_ticks_msec() * 0.001 + 4.0


func _on_turtle_route_failed() -> void:
	_mark_bag_unreachable(_dispatched_source)
	_dispatched_source = null


func _on_turtle_load() -> void:
	var remaining_slots: int = _turtle.capacity() if _line.installed else maxi(0, max_drop_pile_bags - _count_drop_pile_bags())
	for index: int in range(mini(_turtle.capacity(), remaining_slots)):
		var bag: BaggageBase = aircraft.nearest_cargo() if _turtle_collecting_aircraft else _nearest_bag(original_pile, _turtle.global_position, 2.5)
		if bag == null:
			break
		source_bag_collected.emit(bag)
		if _turtle_collecting_aircraft:
			bag.begin_automatic_transfer(self)
		var live: Suitcase = _manifest(bag)
		if live != null:
			_turtle.load_bag(live, float(index) * 0.11)
	if _turtle.cargo.is_empty():
		if not _turtle_collecting_aircraft:
			_mark_bag_unreachable(_dispatched_source)
		_dispatched_source = null
		_turtle.finish_unload()
	else:
		_dispatched_source = null
		var drop_target: Vector3 = _turtle_conveyor_drop.global_position if (_line.installed and is_instance_valid(_turtle_conveyor_drop)) else _turtle_drop.global_position
		_turtle.deliver(drop_target)


func _on_turtle_unload() -> void:
	var top: BaggageBase = _turtle.top_bag()
	if top == null:
		_turtle.finish_unload()
		return
	if _line.installed:
		if _line.place_item(top):
			_turtle.finish_unload()
		return
	var pile_slot: int = _turtle_drop_index % 4
	var col: int = pile_slot % 2
	var row: int = pile_slot / 2
	var tier: int = (_turtle_drop_index / 4) % 3
	_turtle_drop_index = (_turtle_drop_index + 1) % max_drop_pile_bags
	var drop_pose: Transform3D = _turtle_drop.global_transform
	drop_pose.origin += Vector3((float(col) - 0.5) * 0.72, 0.04 + float(tier) * 0.36, (float(row) - 0.5) * 0.72)
	top.place(drop_pose)
	if is_instance_valid(original_pile) and top.get_parent() != original_pile:
		top.reparent(original_pile, true)
	top.remove_meta(&"automation_handled")
	_turtle.finish_unload()


func _on_aircraft_unloaded() -> void:
	if _aircraft_unloaded:
		return
	_aircraft_unloaded = true
	_on_shipment_timeout()
	_arrival_timer.start()


func _on_shipment_timeout() -> void:
	_economy.issue_arrival_directive()
	if aircraft != null:
		aircraft.replenish_hold()


func _on_bag_at_analyzer(luggage: Suitcase) -> void:
	if not _scanner.installed or not is_instance_valid(luggage):
		return
	var inspected: bool = _has_security_hit(luggage) or luggage.requires_manual_review()
	luggage.mark_scanner_result(inspected)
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
	var security_hit: bool = _has_security_hit(luggage)
	# Express auto-archive for already emptied or arm-cleared cases on ANY conveyor tier.
	if luggage.is_empty_for_archive() or luggage.is_cleared_by_arm():
		if is_instance_valid(_archive) and _archive.is_automatic_intake_ready():
			if _archive_cleared(luggage, ArchiveReceiver.IntakeBranch.MAIN):
				_line.release()
			return
		if is_instance_valid(_archive) and _archive.can_accept_manual_cage_delivery():
			if _archive.receive_manual_cage_delivery(luggage):
				_line.release()
			return
		return
	if _flipper.installed and not manual_review and not security_hit:
		if _archive_cleared(luggage, ArchiveReceiver.IntakeBranch.MAIN):
			_line.release()
		return
	if _uses_automatic_press():
		var problem: String = _bench.automatic_opening_problem(luggage)
		if not problem.is_empty():
			_slide_to_review(luggage, problem)
		elif _bench.can_accept_automatic():
			_push_to_bench(luggage, false, true)
		return
	if manual_review and (_scanner.installed or _flipper.installed):
		_review(luggage, "Protected shipment on the sorting line")
	if _flipper.installed:
		_slide_to_review(luggage, "Protected shipment" if manual_review else "Flagged for workbench inspection")
	elif _scanner.installed:
		if not manual_review and not security_hit:
			if _line.unload_manually():
				luggage.set_meta(&"automation_handled", true)
		else:
			_slide_to_review(luggage, "Protected shipment" if manual_review else "Flagged by Analyzer for workbench inspection")
	elif _line.unload_manually():
		luggage.set_meta(&"automation_handled", true)


func _slide_to_review(luggage: Suitcase, reason: String) -> void:
	_routing_to_bench = true
	if _flipper.installed:
		_flipper.run_cycle()
	await _arc_bag_to_review_pallet(luggage)
	if is_instance_valid(luggage) and not luggage.is_queued_for_deletion():
		if _queue_for_review(luggage, reason, false):
			_line.release()
	_routing_to_bench = false


func _on_automation_rejected(luggage: Suitcase, reason: String) -> void:
	if not is_instance_valid(luggage) or luggage.is_queued_for_deletion():
		return
	await _arc_bag_to_review_pallet(luggage)
	if is_instance_valid(luggage) and not luggage.is_queued_for_deletion():
		_queue_for_review(luggage, reason, false)


func _arc_bag_to_review_pallet(luggage: Suitcase) -> void:
	if not is_instance_valid(luggage) or luggage.is_queued_for_deletion():
		return
	luggage.begin_automatic_transfer(self)
	var start_pos: Vector3 = luggage.global_position
	var start_rot: Quaternion = luggage.global_transform.basis.get_rotation_quaternion()
	var target_xf: Transform3D = _review_queue.get_slot_transform(luggage)
	var target_pos: Vector3 = target_xf.origin
	var target_rot: Quaternion = target_xf.basis.get_rotation_quaternion()
	var arc_height: float = clampf(start_pos.distance_to(target_pos) * 0.16, 0.25, 0.72)
	var duration: float = 0.42 if _fast_motor_active else 0.56
	var arc: Tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	arc.tween_method(
		func(t: float) -> void:
			if not is_instance_valid(luggage) or luggage.is_queued_for_deletion():
				return
			var eased: float = ease(t, -1.6)
			var pos: Vector3 = start_pos.lerp(target_pos, eased)
			pos.y += sin(t * PI) * arc_height
			var rot: Quaternion = start_rot.slerp(target_rot, eased)
			luggage.global_transform = Transform3D(Basis(rot), pos),
		0.0,
		1.0,
		duration
	).set_delay(0.04)
	await arc.finished


func _push_to_bench(luggage: Suitcase, manual_review: bool, automatic: bool = false) -> void:
	_routing_to_bench = true
	var belt_pose: Transform3D = luggage.global_transform
	_flipper.run_cycle()
	var push: Tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	var target_pos: Vector3 = _bench.get_transfer_target(automatic) if _bench.has_method(&"get_transfer_target") else _bench_transfer.global_position
	var duration: float = 0.20 if _fast_motor_active else 0.30
	push.tween_property(luggage, "global_position", target_pos, duration).set_delay(0.04).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	await push.finished
	if not is_instance_valid(luggage) or luggage.is_queued_for_deletion():
		_routing_to_bench = false
		return
	var accepted: bool = _bench.accept_automatic(luggage) if automatic else _bench.deliver(luggage, manual_review, true)
	if accepted:
		luggage.set_meta(&"automation_handled", true)
		_line.release()
	else:
		luggage.global_transform = belt_pose
	_routing_to_bench = false


## Returns whether the empty workbench can summon a staged or flagged case from the sorting line.
func has_workbench_summon_bag() -> bool:
	if _review_queue.pending_count() > 0:
		return true
	return is_instance_valid(_intake_tray) and _intake_tray.visible and _intake_tray.count_unscanned() > 0


## Describes the remote summon action shown on an empty workbench.
func get_workbench_summon_prompt() -> String:
	var flagged: int = _review_queue.pending_count()
	if flagged > 0:
		return "E  ·  Summon flagged case (%d waiting)" % flagged
	var staged: int = _intake_tray.count_unscanned() if is_instance_valid(_intake_tray) else 0
	return "E  ·  Summon next bag from Conveyor (%d staged)" % staged


## Summons the highest-priority staged case (flagged review first, then unscanned tray) to the workbench.
func summon_next_bag_to_workbench() -> bool:
	if not is_instance_valid(_bench.workbench) or is_instance_valid(_bench.workbench.get("item")):
		return false
	if _review_queue.pending_count() > 0:
		_review_queue.toggle_door()
		var summoned: RigidBody3D = _bench.workbench.get("item") as RigidBody3D
		if is_instance_valid(summoned):
			workbench_bag_summoned.emit(summoned)
			return true
		return false
	if is_instance_valid(_intake_tray) and _intake_tray.visible:
		var next_bag: Suitcase = _intake_tray.pop_next_unscanned()
		if next_bag != null:
			if _bench.workbench.call("place_item", next_bag):
				workbench_bag_summoned.emit(next_bag)
				return true
			_intake_tray.return_bag(next_bag)
	return false


func _on_tray_batch_archive_requested() -> void:
	if not is_instance_valid(_intake_tray) or not is_instance_valid(_archive):
		return
	var cleared_bags: Array[Suitcase] = _intake_tray.pop_all_archivable()
	if cleared_bags.is_empty():
		return
	var sent: int = 0
	var returned: int = 0
	for bag: Suitcase in cleared_bags:
		var delivered: bool = false
		if _archive.is_automatic_intake_ready():
			delivered = _archive_cleared(bag, ArchiveReceiver.IntakeBranch.MAIN)
		elif _archive.can_accept_manual_cage_delivery():
			delivered = _archive.receive_manual_cage_delivery(bag)
		if delivered:
			sent += 1
		else:
			_intake_tray.return_bag(bag)
			returned += 1
	if sent > 0:
		_economy.notification_posted.emit("BATCH ARCHIVE", "Sent %d cleared case(s) to the Archive Lift." % sent, true)
	elif returned > 0:
		_economy.notification_posted.emit("ARCHIVE LIFT BUSY", "Wait for the lift cage to return before batch-archiving.", false)


func _on_tray_workbench_send_requested() -> void:
	if not is_instance_valid(_intake_tray) or not is_instance_valid(_bench.workbench):
		return
	if is_instance_valid(_bench.workbench.get("item")):
		_economy.notification_posted.emit("WORKBENCH OCCUPIED", "Clear the workbench first or pick up a bag directly.", false)
		return
	var next_bag: Suitcase = _intake_tray.pop_next_unscanned()
	if next_bag != null and not _bench.workbench.call("place_item", next_bag):
		_intake_tray.return_bag(next_bag)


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
	manual_review_requested.emit()


func _queue_for_review(luggage: Suitcase, reason: String, trigger_flipper: bool = true) -> bool:
	if not _review_queue.enqueue(luggage):
		return false
	if trigger_flipper and _flipper.installed:
		_flipper.run_cycle()
	_alarm.pitch_scale = randf_range(0.9, 1.1)
	_alarm.play()
	_economy.notification_posted.emit("MANUAL REVIEW", reason + " · Case held at the review desk.", false)
	manual_review_requested.emit()
	return true


func _archive_cleared(luggage: Suitcase, branch: int = ArchiveReceiver.IntakeBranch.CHUTE) -> bool:
	return is_instance_valid(_archive) and _archive.receive_automation_delivery(luggage, branch)


## Hands off bags from the left-side automated processing station into the AutoBranch return.
func receive_auto_delivery(luggage: Suitcase) -> void:
	var branch: int = ArchiveReceiver.IntakeBranch.AUTO if _uses_automatic_press() else ArchiveReceiver.IntakeBranch.CHUTE
	if not _archive_cleared(luggage, branch):
		luggage.remove_meta(&"archive_in_transit")
		if luggage.opening != null:
			luggage.opening.close_for_archive()
		luggage.place(luggage.global_transform)


## Hands off bags from the player's right-side bench chute once their route is available.
func receive_workshop_delivery(luggage: Suitcase) -> void:
	if not _archive_cleared(luggage, ArchiveReceiver.IntakeBranch.CHUTE):
		luggage.remove_meta(&"archive_in_transit")
		if luggage.opening != null:
			luggage.opening.close_for_archive()
		luggage.place(luggage.global_transform)
