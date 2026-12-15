class_name TurtleDispatcher
extends RefCounted

## Handles BaggageTurtle dispatch, source-pile scanning, nav reachability, loading, and unloading.

var _turtle_collecting_aircraft: bool = false
var _dispatched_source: BaggageBase
var _unreachable_until: Dictionary = {}
var _drop_index: int = 0


func keep_door_open(economy: DirectiveEconomy, turtle: BaggageTurtle, service_door: HangarDoor) -> void:
	if not economy.is_equipment_active(&"turtle") or service_door == null or service_door.is_locked or service_door.is_open:
		return
	if turtle.state in [BaggageTurtle.State.GO_TO_PILE, BaggageTurtle.State.GO_TO_DROP, BaggageTurtle.State.GO_TO_DOCK] and (_turtle_collecting_aircraft or turtle.global_position.x > 3.1):
		service_door.toggle_door()


func dispatch(ctx: Dictionary) -> void:
	var line: SortingConveyor = ctx["line"] as SortingConveyor
	var turtle: BaggageTurtle = ctx["turtle"] as BaggageTurtle
	var charge_dock: Node3D = ctx["charge_dock"] as Node3D
	var turtle_drop: Marker3D = ctx["turtle_drop"] as Marker3D
	var max_drop: int = int(ctx["max_drop_pile_bags"])
	if (line.installed and not bool(ctx["has_buffer_space"])) or (not line.installed and count_drop_pile_bags(turtle, turtle_drop) >= max_drop):
		return_to_dock(turtle, charge_dock)
		return

	var source: BaggageBase = nearest_bag(ctx["original_pile"], turtle.global_position, INF, true, turtle, line, ctx["archive"], turtle_drop)
	if source != null:
		_dispatched_source = source
		_turtle_collecting_aircraft = false
		turtle.dispatch(source.global_position)
		return

	var aircraft: An225Mriya = ctx["aircraft"] as An225Mriya
	var service_door: HangarDoor = ctx["service_door"] as HangarDoor
	if bool(ctx["aircraft_unloaded"]) and aircraft != null and aircraft.nearest_cargo() != null:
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
		turtle.dispatch((ctx["turtle_pickup"] as Marker3D).global_position)
		return
	return_to_dock(turtle, charge_dock)


func return_to_dock(turtle: BaggageTurtle, charge_dock: Node3D) -> void:
	if turtle.state == BaggageTurtle.State.IDLE and turtle.cargo.is_empty():
		var dock_pos: Vector3 = charge_dock.global_position + Vector3(0, 0.01, -0.42)
		if Vector2(turtle.global_position.x - dock_pos.x, turtle.global_position.z - dock_pos.z).length() > 0.35:
			turtle.return_to_dock(dock_pos, 0.0)


func on_route_failed() -> void:
	_mark_unreachable(_dispatched_source)
	_dispatched_source = null


func on_load(ctx: Dictionary, on_collected: Callable, manifest_fn: Callable) -> void:
	var line: SortingConveyor = ctx["line"] as SortingConveyor
	var turtle: BaggageTurtle = ctx["turtle"] as BaggageTurtle
	var turtle_drop: Marker3D = ctx["turtle_drop"] as Marker3D
	var max_drop: int = int(ctx["max_drop_pile_bags"])
	var remaining: int = turtle.capacity() if line.installed else maxi(0, max_drop - count_drop_pile_bags(turtle, turtle_drop))
	var aircraft: An225Mriya = ctx["aircraft"] as An225Mriya
	for index: int in range(mini(turtle.capacity(), remaining)):
		var bag: BaggageBase = aircraft.nearest_cargo() if _turtle_collecting_aircraft else nearest_bag(ctx["original_pile"], turtle.global_position, 2.5, false, turtle, line, ctx["archive"], turtle_drop)
		if bag == null:
			break
		on_collected.call(bag)
		if _turtle_collecting_aircraft:
			bag.begin_automatic_transfer(ctx["owner"] as Node)
		var live: Suitcase = manifest_fn.call(bag) as Suitcase
		if live != null:
			turtle.load_bag(live, float(index) * 0.11)
	if turtle.cargo.is_empty():
		if not _turtle_collecting_aircraft:
			_mark_unreachable(_dispatched_source)
		_dispatched_source = null
		turtle.finish_unload()
	else:
		_dispatched_source = null
		var conveyor_drop: Marker3D = ctx["turtle_conveyor_drop"] as Marker3D
		turtle.deliver(conveyor_drop.global_position if (line.installed and is_instance_valid(conveyor_drop)) else turtle_drop.global_position)


func on_unload(turtle: BaggageTurtle, line: SortingConveyor, turtle_drop: Marker3D, original_pile: Node3D, max_drop: int) -> void:
	var top: BaggageBase = turtle.top_bag()
	if top == null:
		turtle.finish_unload()
		return
	if line.installed:
		if line.place_item(top):
			turtle.finish_unload()
		return
	var slot: int = _drop_index % 4
	var tier: int = (_drop_index / 4) % 3
	_drop_index = (_drop_index + 1) % max_drop
	var drop_pose: Transform3D = turtle_drop.global_transform
	drop_pose.origin += Vector3((float(slot % 2) - 0.5) * 0.72, 0.04 + float(tier) * 0.36, (float(slot / 2) - 0.5) * 0.72)
	top.place(drop_pose)
	if is_instance_valid(original_pile) and top.get_parent() != original_pile:
		top.reparent(original_pile, true)
	top.remove_meta(&"automation_handled")
	turtle.finish_unload()


func count_drop_pile_bags(turtle: BaggageTurtle, turtle_drop: Marker3D) -> int:
	if not is_instance_valid(turtle_drop):
		return 0
	var count: int = turtle.cargo.size()
	var drop_origin: Vector3 = turtle_drop.global_position
	for node: Node in turtle.get_tree().get_nodes_in_group(&"luggage"):
		var bag: BaggageBase = node as BaggageBase
		if _is_live(bag) and bag.collision_layer != 0 and not bag.has_meta(&"automation_handled") and not bag.has_meta(&"archive_in_transit") and bag.inspection_view == null and bag.global_position.distance_squared_to(drop_origin) <= 4.0:
			count += 1
	return count


func nearest_bag(source: Node3D, origin: Vector3, radius: float, check_reachable: bool, turtle: BaggageTurtle, line: SortingConveyor, archive: ArchiveLiftSystem, turtle_drop: Marker3D) -> BaggageBase:
	if not is_instance_valid(source):
		return null
	var now_s: float = Time.get_ticks_msec() * 0.001
	var closest: float = radius * radius
	var candidate: BaggageBase
	for child: Node in source.get_children():
		var bag: BaggageBase = child as BaggageBase
		if not _is_collectible(bag, now_s, check_reachable, turtle, line, archive, turtle_drop):
			continue
		var dist: float = origin.distance_squared_to(bag.global_position)
		if dist < closest:
			closest = dist
			candidate = bag
	return candidate


func _is_collectible(bag: BaggageBase, now_s: float, check_reachable: bool, turtle: BaggageTurtle, line: SortingConveyor, archive: ArchiveLiftSystem, turtle_drop: Marker3D) -> bool:
	if not _is_live(bag) or bag.collision_layer == 0 or not bag.can_pick_up() or bag.global_position.y > 1.25:
		return false
	if bag.has_meta(&"automation_handled") or bag.has_meta(&"archive_in_transit") or bag.inspection_view != null:
		return false
	if bag is Suitcase:
		var s: Suitcase = bag as Suitcase
		if s.is_archivable_for_credit() or (s.contents_data != null and s.contents_data.is_generated and not s.contents_data.awaiting_first_open):
			return false
	if is_instance_valid(archive) and archive.luggage_detector != null and archive.luggage_detector.overlaps_body(bag):
		return false
	if not line.installed and is_instance_valid(turtle_drop) and bag.global_position.distance_squared_to(turtle_drop.global_position) < 4.0:
		return false
	if float(_unreachable_until.get(bag.get_instance_id(), 0.0)) > now_s:
		return false
	return not check_reachable or _is_nav_reachable(turtle, bag)


func _is_nav_reachable(turtle: BaggageTurtle, bag: BaggageBase) -> bool:
	var nav_map: RID = turtle.get_world_3d().navigation_map
	if not nav_map.is_valid() or NavigationServer3D.map_get_iteration_id(nav_map) == 0:
		return true
	var closest: Vector3 = NavigationServer3D.map_get_closest_point(nav_map, bag.global_position)
	return Vector2(closest.x - bag.global_position.x, closest.z - bag.global_position.z).length() <= 2.1


func _mark_unreachable(bag: BaggageBase) -> void:
	if is_instance_valid(bag):
		_unreachable_until[bag.get_instance_id()] = Time.get_ticks_msec() * 0.001 + 4.0


func _is_live(node: Node) -> bool:
	return is_instance_valid(node) and not node.is_queued_for_deletion()
