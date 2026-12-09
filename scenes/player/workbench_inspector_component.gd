class_name WorkbenchInspectorComponent
extends Node

## Handles workbench inspection mode: ray aiming through mouse pointer,
## dragging mechanism zippers, lifting lids, and moving/rotating items inside compartments.

## The lid shut sharply. The seam transform describes the open sides of the case.
signal lid_slammed(seam: Transform3D, along_zipper: bool)

const FindItem = preload("res://scenes/items/find_item.gd")
const BaggageCompartment = preload("res://scripts/baggage/baggage_compartment.gd")

## Minimum lid edge speed near contact, in metres per second.
const LID_SLAM_SPEED: float = 1.25
## Keep a fast approach briefly when the final mouse sample travels only a tiny distance.
const LID_SLAM_WINDOW_USEC: int = 85_000
## Only closing motion near the seam can arm the wave.
const LID_SLAM_APPROACH: float = 0.20

var _inspection_item: RigidBody3D
var _grabbed_lock: BaggageLock
var _grabbed_lid: BaggageOpening
var _held_lid_edge: Area3D
var _last_lid_sample_usec: int
var _fast_close_usec: int = -1
var _grabbed_find_item: FindItem
var _find_drag_origin: Transform3D
var _drag_view: Camera3D
var _pressed_lock_cursor: StringName = &""


func is_inspecting() -> bool:
	return is_instance_valid(_inspection_item)


func get_inspection_item() -> RigidBody3D:
	return _inspection_item


func set_inspection_item(item: RigidBody3D) -> void:
	release_baggage()
	_inspection_item = item


func is_dragging() -> bool:
	return is_instance_valid(_grabbed_lock) or is_instance_valid(_grabbed_lid) or is_instance_valid(_grabbed_find_item)


func is_dragging_find_item() -> bool:
	return is_instance_valid(_grabbed_find_item)


func is_dragging_zipper() -> bool:
	return is_instance_valid(_grabbed_lock)


func get_grabbed_lock() -> BaggageLock:
	return _grabbed_lock


func get_drag_view() -> Camera3D:
	return _drag_view


func get_grabbed_lid() -> BaggageOpening:
	return _grabbed_lid


func get_grabbed_find_item() -> FindItem:
	return _grabbed_find_item


func get_pressed_lock_cursor() -> StringName:
	return _pressed_lock_cursor


func aim_pointer(pointer: Vector2, camera: Camera3D, body_ray: RayCast3D, lock_ray: RayCast3D, body_len: float, lock_len: float) -> void:
	var direction: Vector3 = camera.project_ray_normal(pointer)
	body_ray.target_position = body_ray.to_local(body_ray.global_position + direction * body_len)
	lock_ray.target_position = lock_ray.to_local(lock_ray.global_position + direction * lock_len)
	body_ray.force_raycast_update()
	lock_ray.force_raycast_update()
	if is_instance_valid(_grabbed_find_item):
		_drag_held_find_item(pointer, camera)


func operate(area: Area3D, lock_col_pt: Vector3, find_item: FindItem) -> void:
	if area != null:
		var lock: BaggageLock = _resolve_lock(area)
		var opening: BaggageOpening = _resolve_opening(area)
		if lock != null:
			if lock.begin_drag(area):
				_grabbed_lock = lock
			else:
				lock.operate(area)
				if is_instance_valid(_inspection_item):
					_pressed_lock_cursor = &"latch_held" if lock.dials.is_empty() else &"dial_held"
		elif opening != null and opening.begin_lid_drag(area, lock_col_pt):
			_grabbed_lid = opening
			_held_lid_edge = area
			_last_lid_sample_usec = Time.get_ticks_usec()
			_fast_close_usec = -1
		return

	if find_item != null and not find_item.is_in_group("intake_bin"):
		_grabbed_find_item = find_item
		_find_drag_origin = find_item.global_transform
		find_item.play_pickup()


func _resolve_lock(area: Area3D) -> BaggageLock:
	if area.owner is BaggageLock:
		return area.owner as BaggageLock
	var node: Node = area.get_parent()
	while node != null and not node.is_in_group("luggage"):
		if node is BaggageLock:
			return node as BaggageLock
		node = node.get_parent()
	return null


func _resolve_opening(area: Area3D) -> BaggageOpening:
	if area.owner is BaggageOpening:
		return area.owner as BaggageOpening
	var node: Node = area.get_parent()
	while node != null and not node.is_in_group("luggage"):
		if node is BaggageOpening:
			return node as BaggageOpening
		node = node.get_parent()
	return null


func drag_baggage(motion: Vector2, camera: Camera3D) -> void:
	if not is_dragging_zipper():
		return
	_drag_view = camera
	_grabbed_lock.drag(motion, camera)


## Samples the manually held edge before and after the pointer moves it.
func update_lid_grip(lock_ray: RayCast3D) -> void:
	if not is_instance_valid(_grabbed_lid):
		return
	var previous_progress: float = _grabbed_lid.get_lid_progress()
	var previous_edge: Vector3 = _held_lid_edge.global_position
	_grabbed_lid.aim_held_lid(lock_ray.global_position, lock_ray.to_global(lock_ray.target_position))
	var current_progress: float = _grabbed_lid.get_lid_progress()
	var now: int = Time.get_ticks_usec()
	# Pointer events arrive only during motion. Bound the sample interval across a pause or a burst of events.
	var elapsed: float = clampf((now - _last_lid_sample_usec) / 1_000_000.0, 1.0 / 120.0, 0.05)
	_last_lid_sample_usec = now
	if current_progress > previous_progress or current_progress > LID_SLAM_APPROACH:
		_fast_close_usec = -1
	elif current_progress < previous_progress:
		var speed: float = previous_edge.distance_to(_held_lid_edge.global_position) / elapsed
		if speed >= LID_SLAM_SPEED:
			_fast_close_usec = now
	_emit_slam_on_contact(previous_progress, now)


## Consumes the fast approach once the held edge has actually reached the seam.
func _emit_slam_on_contact(previous_progress: float, now: int) -> void:
	if previous_progress <= 0.0 or _grabbed_lid.get_lid_progress() > 0.0:
		return
	var fresh_impact: bool = _fast_close_usec >= 0 and now - _fast_close_usec <= LID_SLAM_WINDOW_USEC
	_fast_close_usec = -1
	if fresh_impact and _grabbed_lid.lid_air_seam != null:
		lid_slammed.emit(_grabbed_lid.lid_air_seam.global_transform, _grabbed_lid.lid_air_along_zipper)


func rotate_find_item(angle_rad: float, fallback_item: FindItem) -> bool:
	var target_item: FindItem = _grabbed_find_item
	if not is_instance_valid(target_item):
		target_item = fallback_item
	if not is_instance_valid(target_item) or target_item.is_in_group("intake_bin"):
		return false
	target_item.rotate_on_surface(angle_rad)
	if target_item.get_parent() is BaggageCompartment:
		var comp: BaggageCompartment = target_item.get_parent() as BaggageCompartment
		comp.update_item_pose(target_item)
	return true


func release_baggage() -> void:
	if not is_dragging() and _pressed_lock_cursor == &"":
		return
	if is_instance_valid(_grabbed_lock):
		_grabbed_lock.end_drag()
	if is_instance_valid(_grabbed_lid):
		var previous_progress: float = _grabbed_lid.get_lid_progress()
		_grabbed_lid.end_lid_drag()
		_emit_slam_on_contact(previous_progress, Time.get_ticks_usec())
	if is_instance_valid(_grabbed_find_item):
		_release_grabbed_find_item()
	_grabbed_lock = null
	_grabbed_lid = null
	_held_lid_edge = null
	_grabbed_find_item = null
	_drag_view = null
	_pressed_lock_cursor = &""


func _release_grabbed_find_item() -> void:
	var item: FindItem = _grabbed_find_item
	if not is_instance_valid(item):
		return
	if is_instance_valid(_inspection_item):
		var comp: BaggageCompartment = _inspection_item.call("get_compartment") as BaggageCompartment
		if comp != null and _inspection_item.call("is_point_inside_compartment", item.global_position):
			if not comp.live_items.has(item.item_id) or comp.live_items[item.item_id] == item:
				comp.put_item_inside(item)
				return
		for bench: Node in get_tree().get_nodes_in_group("workbench"):
			if bench.get("item") != _inspection_item:
				continue
			if bench.has_method("get_sorting_tube_at"):
				var tube: SortingTube = bench.call("get_sorting_tube_at", item.global_position) as SortingTube
				if tube != null:
					var source: BaggageCompartment = item.get_parent() as BaggageCompartment
					if source != null:
						source.put_item_outside(item, tube, item.global_transform)
					tube.suck_item(item)
					return
			var landing: Dictionary = bench.call("get_find_drop", item, item.global_position)
			if not landing.is_empty():
				var destination: Node3D = landing["parent"]
				var pose: Transform3D = landing["pose"]
				var source: BaggageCompartment = item.get_parent() as BaggageCompartment
				if source != null:
					source.put_item_outside(item, destination, pose)
				else:
					if item.get_parent() != destination:
						item.reparent(destination)
					item.global_transform = pose
					item.play_drop()
				return
			var bin: Node = bench.get("intake_bin")
			if bin != null and bin.has_method("is_over_bin") and bin.call("is_over_bin", item.global_position):
				var source: BaggageCompartment = item.get_parent() as BaggageCompartment
				var bin_contents: Node = bin.get("contents")
				var dest_node: Node = bin_contents if bin_contents != null else bench
				if source != null:
					source.put_item_outside(item, dest_node, item.global_transform)
				elif item.get_parent() != dest_node:
					item.reparent(dest_node)
				item.global_position += Vector3.UP * 0.08
				item.throw(Vector3.DOWN * 0.4, Vector3.ZERO)
				return
			break
	item.global_transform = _find_drag_origin
	item.play_drop()


func _drag_held_find_item(pointer: Vector2, camera: Camera3D) -> void:
	var ray_origin: Vector3 = camera.project_ray_origin(pointer)
	var ray_dir: Vector3 = camera.project_ray_normal(pointer)
	var plane_y: float = _inspection_item.global_position.y + 0.04 if is_instance_valid(_inspection_item) else 0.0
	var table_plane: Plane = Plane(Vector3.UP, plane_y)
	var intersection: Variant = table_plane.intersects_ray(ray_origin, ray_dir)
	if intersection != null:
		_grabbed_find_item.global_position = (intersection as Vector3) + Vector3.UP * 0.02
