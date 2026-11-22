extends RayCast3D

const FindItem = preload("res://scenes/items/find_item.gd")
const BaggageCompartment = preload("res://scripts/baggage/baggage_compartment.gd")

signal context_changed(item_name: String, action: String, carrying: bool)
## A pile bag left its parent slot; emitted before the carry reparent.
signal item_picked_up(item: RigidBody3D)
## The luggage highlighted by the reticle, or null when nothing is aimed at.
signal focus_changed(target: RigidBody3D)
## Selects the workbench cursor. An empty name restores the system cursor.
signal inspection_cursor_changed(cursor: StringName)

@export var carry_anchor: Marker3D
@export var carry_clearance: ShapeCast3D
## Separate aim ray for baggage mechanisms so placement still uses the body ray.
@export var lock_ray: RayCast3D

@export_group("Carry")
## Closest the held bag may come to the camera when a wall pushes it back.
@export_range(0.3, 1.5, 0.05, "suffix:m") var carry_min_reach: float = 0.44
## Gap kept between the bag's front face and the camera near plane.
@export_range(0.0, 0.3, 0.01, "suffix:m") var carry_face_margin: float = 0.08
## Rotation sensitivity when dragging the carried bag with LMB held.
@export_range(0.001, 0.02, 0.0005) var carry_rotation_sensitivity: float = 0.0055
## Angular damping applied to spin inertia when releasing LMB drag.
@export_range(2.0, 20.0, 0.5) var carry_rotation_damping: float = 9.0
## Sway intensity responsive to camera turning while carrying luggage.
@export_range(0.0, 2.0, 0.05) var carry_sway_amount: float = 0.65
## Walking bob intensity while carrying luggage.
@export_range(0.0, 2.0, 0.05) var carry_bob_amount: float = 0.55

const CARRY_INSPECT_TARGET: Vector3 = Vector3(0.0, -0.18, -0.50)
const CARRY_REST_TARGET: Vector3 = Vector3(0.0, -0.22, -0.85)
const CARRY_FAR_TARGET: Vector3 = Vector3(0.0, -0.24, -1.25)

const FIND_REST_TARGET: Vector3 = Vector3(0.12, -0.16, -0.48)
const FIND_INSPECT_TARGET: Vector3 = Vector3(0.0, -0.12, -0.32)
const FIND_FAR_TARGET: Vector3 = Vector3(0.16, -0.20, -0.65)

var carry_zoom_target: float = 0.0
var _carry_zoom_current: float = 0.0
var _carry_rot_velocity: Vector2 = Vector2.ZERO
var _is_dragging_held_item: bool = false
var _reset_tween: Tween
var _sway_offset: Vector2 = Vector2.ZERO
var _bob_offset: Vector3 = Vector3.ZERO
var _bob_phase: float = 0.0
var _last_handling_sound_time: int = 0
var _carrier: CharacterBody3D

@export_group("Throw")
## Forward speed of a thrown bag.
@export_range(1.0, 15.0, 0.1, "suffix:m/s") var throw_speed: float = 5.5
## Upward speed added to a throw so the bag arcs instead of skidding.
@export_range(0.0, 3.0, 0.1, "suffix:m/s") var throw_lift: float = 1.0
## Tumble speed applied to a thrown bag.
@export_range(0.0, 12.0, 0.5, "suffix:rad/s") var throw_spin: float = 3.0

@onready var _carry_origin: Vector3 = carry_clearance.position
@onready var _carry_target: Vector3 = carry_clearance.target_position
@onready var _extended_anchor: Vector3 = _carry_origin + _carry_target
@onready var _body_ray_target: Vector3 = target_position
@onready var _lock_ray_target: Vector3 = lock_ray.target_position
@onready var _aim_assist: AimAssist = %AimAssist

var held_item: RigidBody3D
var _target: RigidBody3D
var _workbench: StaticBody3D
## Recess currently under the reticle while the intake bin is held.
var _bin_workbench: StaticBody3D
## Parent for a find placed in a workbench tray or a carried intake bin.
var _find_drop_parent: Node3D
var _shelf: Node
var _door: Node3D
var _placement: Transform3D
var _can_place: bool = false
var _drop_gravity: bool = false
var _last_context: String = ""
## Last luggage announced through focus_changed.
var _last_focus: RigidBody3D
## Last cursor sent to the HUD.
var _last_inspection_cursor: StringName
## Gesture shown while the mouse button is down on a click-operated lock.
var _pressed_lock_cursor: StringName
## The mechanism held until the player releases the mouse button.
var _grabbed_lock: BaggageLock
## The lid held until the player releases the mouse button.
var _grabbed_lid: BaggageOpening
## The findable item being dragged across the workbench in inspection mode.
var _grabbed_find_item: FindItem
## Resting pose before the drag, restored when a find does not fit the destination.
var _find_drag_origin: Transform3D
## Camera used to display the current pull direction.
var _drag_view: Camera3D
## The docked case that can be manipulated with the free cursor.
var _inspection_item: RigidBody3D

func _physics_process(delta: float) -> void:
	if held_item != null:
		_carry_zoom_current = lerpf(_carry_zoom_current, carry_zoom_target, 1.0 - exp(-18.0 * delta))
		if absf(_carry_zoom_current - carry_zoom_target) < 0.003:
			_carry_zoom_current = carry_zoom_target
		
		# Decelerate or apply spin inertia
		if _is_dragging_held_item:
			_carry_rot_velocity = _carry_rot_velocity.move_toward(Vector2.ZERO, delta * 400.0)
		elif _carry_rot_velocity.length_squared() > 1.0 and (_reset_tween == null or not _reset_tween.is_running()):
			_apply_carry_rotation(_carry_rot_velocity * delta)
			_carry_rot_velocity = _carry_rot_velocity.lerp(Vector2.ZERO, 1.0 - exp(-carry_rotation_damping * delta))
			if _carry_rot_velocity.length_squared() < 1.0:
				_carry_rot_velocity = Vector2.ZERO
		
		# Camera sway decay
		_sway_offset = _sway_offset.lerp(Vector2.ZERO, 1.0 - exp(-15.0 * delta))
		if _sway_offset.length_squared() < 0.000005:
			_sway_offset = Vector2.ZERO
		
		# Walking bobbing
		var carrier: CharacterBody3D = _get_carrier()
		if carrier != null and carrier.is_on_floor():
			var horiz_vel: Vector2 = Vector2(carrier.velocity.x, carrier.velocity.z)
			var speed: float = horiz_vel.length()
			if speed > 0.15:
				var walk_rate: float = 7.0 if speed < 4.0 else 9.5
				_bob_phase += delta * walk_rate
				var inspect_factor: float = clampf(1.0 - _carry_zoom_current * 0.75, 0.15, 1.0)
				var bob_intensity: float = (speed / 3.4) * carry_bob_amount * inspect_factor * 0.012
				var target_bob: Vector3 = Vector3(
					sin(_bob_phase * 0.5) * bob_intensity * 0.8,
					(cos(_bob_phase) - 1.0) * bob_intensity,
					0.0
				)
				_bob_offset = _bob_offset.lerp(target_bob, 1.0 - exp(-16.0 * delta))
			else:
				_bob_offset = _bob_offset.lerp(Vector3.ZERO, 1.0 - exp(-12.0 * delta))
				if _bob_offset.length_squared() < 0.000005:
					_bob_offset = Vector3.ZERO
		else:
			_bob_offset = _bob_offset.lerp(Vector3.ZERO, 1.0 - exp(-12.0 * delta))
			if _bob_offset.length_squared() < 0.000005:
				_bob_offset = Vector3.ZERO
	else:
		_carry_zoom_current = 0.0
		carry_zoom_target = 0.0
		_carry_rot_velocity = Vector2.ZERO
		_sway_offset = Vector2.ZERO
		_bob_offset = Vector3.ZERO
		if carry_anchor != null:
			carry_anchor.rotation = Vector3.ZERO
	_update_context()

func _get_carrier() -> CharacterBody3D:
	if _carrier == null or not is_instance_valid(_carrier):
		_carrier = get_tree().get_first_node_in_group("player") as CharacterBody3D
	return _carrier

func _play_handling_sound(volume_db: float = -16.0) -> void:
	var now: int = Time.get_ticks_msec()
	if now - _last_handling_sound_time < 180:
		return
	_last_handling_sound_time = now
	if held_item != null and held_item.has_method("play_cloth"):
		held_item.call("play_cloth")
	var carrier: CharacterBody3D = _get_carrier()
	if carrier != null:
		var audio: AudioStreamPlayer = carrier.get_node_or_null("%InspectionAudio") as AudioStreamPlayer
		if audio != null:
			audio.volume_db = volume_db
			audio.play()

## Finds the docked case the player is looking at, even when part of its lid protrudes.
func get_inspection_item() -> RigidBody3D:
	if held_item != null:
		return null
	force_raycast_update()
	lock_ray.force_raycast_update()
	_update_context()
	if _target != null and is_instance_valid(_target.get("inspection_view")):
		return _target
	var area: Area3D = _aimed_baggage_area()
	return _docked_ancestor(area)


## Restricts the pointer to the selected case and restores the first-person rays on exit.
func set_inspection_item(item: RigidBody3D) -> void:
	release_baggage()
	_inspection_item = item
	target_position = _body_ray_target
	lock_ray.target_position = _lock_ray_target
	force_raycast_update()
	lock_ray.force_raycast_update()
	_update_context()


## Directs the interaction rays through the cursor in the fixed camera view.
func aim_inspection_pointer(pointer: Vector2, camera: Camera3D) -> void:
	var direction: Vector3 = camera.project_ray_normal(pointer)
	target_position = to_local(global_position + direction * _body_ray_target.length())
	lock_ray.target_position = lock_ray.to_local(lock_ray.global_position + direction * _lock_ray_target.length())
	force_raycast_update()
	lock_ray.force_raycast_update()
	if is_instance_valid(_grabbed_find_item):
		_drag_held_find_item(pointer, camera)
	_update_context()


## Walks up from a mechanism to the docked item that owns it.
func _docked_ancestor(area: Area3D) -> RigidBody3D:
	var node: Node = area
	while node != null:
		if node.is_in_group("luggage") and is_instance_valid(node.get("inspection_view")):
			return node as RigidBody3D
		node = node.get_parent()
	return null


func interact() -> void:
	if is_dragging():
		return
	force_raycast_update()
	_update_context()
	if held_item != null:
		if _can_place:
			var item: RigidBody3D = held_item
			var placed_in_bag: bool = false
			if item is FindItem and not item.is_in_group("intake_bin"):
				var comp: BaggageCompartment = _find_compartment_at(get_collision_point())
				if comp != null:
					comp.put_item_inside(item as FindItem)
					placed_in_bag = true
			if not placed_in_bag:
				if _bin_workbench != null:
					if not _bin_workbench.call("dock_bin", item):
						return
				elif _workbench != null and not (item is FindItem):
					if not _workbench.place_item(item):
						return
				elif _shelf != null and (item is FindItem):
					if not _shelf.call("place_item", item, _placement):
						return
				else:
					if _drop_gravity:
						item.global_transform = _placement
						if is_instance_valid(_find_drop_parent) and item.get_parent() != _find_drop_parent:
							item.reparent(_find_drop_parent)
						item.throw(Vector3.DOWN * 0.4, Vector3.ZERO)
					else:
						item.place(_placement)
						if is_instance_valid(_find_drop_parent) and item.get_parent() != _find_drop_parent:
							item.reparent(_find_drop_parent)
					_drop_gravity = false
			held_item = null
			carry_clearance.remove_exception(item)
			carry_zoom_target = 0.0
			_carry_zoom_current = 0.0
			_carry_rot_velocity = Vector2.ZERO
			_is_dragging_held_item = false
			_sway_offset = Vector2.ZERO
			_bob_offset = Vector3.ZERO
			if carry_anchor != null:
				carry_anchor.rotation = Vector3.ZERO
	elif _target != null and _target.can_pick_up():
		var pickup_item: RigidBody3D = _target
		if pickup_item.has_method("prepare_live"):
			var live: RigidBody3D = pickup_item.call("prepare_live") as RigidBody3D
			if live != null:
				if _last_focus == pickup_item:
					_last_focus = null
					focus_changed.emit(null)
				pickup_item.queue_free()
				pickup_item = live
				_target = live
		pick_up_direct(pickup_item)
	elif _aimed_find_item() != null and _aimed_find_item().can_pick_up():
		pick_up_direct(_aimed_find_item())
	elif _door != null:
		_door.call("toggle_door")
	_update_context()


## Directly picks up an item into the player's carry anchor.
func pick_up_direct(pickup_item: RigidBody3D) -> void:
	if pickup_item == null or not pickup_item.can_pick_up():
		return
	held_item = pickup_item
	carry_clearance.add_exception(held_item)
	var carrier: CharacterBody3D = get_tree().get_first_node_in_group("player") as CharacterBody3D
	if carrier != null:
		held_item.add_collision_exception_with(carrier)
	item_picked_up.emit(held_item)
	held_item.pick_up(carry_anchor)
	carry_zoom_target = 0.0
	_carry_zoom_current = 0.0
	_carry_rot_velocity = Vector2.ZERO
	_is_dragging_held_item = false
	_sway_offset = Vector2.ZERO
	_bob_offset = Vector3.ZERO
	_play_handling_sound(-14.0)
	_update_context()


## Throws the held bag along the view direction and hands it back to physics.
func throw_item() -> void:
	if held_item == null or is_dragging():
		return
	var item: RigidBody3D = held_item
	held_item = null
	carry_clearance.remove_exception(item)
	carry_zoom_target = 0.0
	_carry_zoom_current = 0.0
	_carry_rot_velocity = Vector2.ZERO
	_is_dragging_held_item = false
	_sway_offset = Vector2.ZERO
	_bob_offset = Vector3.ZERO
	if carry_anchor != null:
		carry_anchor.rotation = Vector3.ZERO
	var forward: Vector3 = -global_transform.basis.z
	var carrier: CharacterBody3D = get_tree().get_first_node_in_group("player") as CharacterBody3D
	var carrier_vel: Vector3 = Vector3(carrier.velocity.x, 0.0, carrier.velocity.z) if carrier != null else Vector3.ZERO
	if carrier != null:
		item.add_collision_exception_with(carrier)
	var velocity: Vector3
	var spin: Vector3
	if item is FindItem and not item.is_in_group("intake_bin"):
		var is_sprint: bool = Input.is_action_pressed("sprint")
		var is_bin_targeted: bool = (_find_drop_parent != null and _find_drop_parent.is_in_group("intake_bin_contents")) \
			or (_last_focus != null and _last_focus.is_in_group("intake_bin"))
		if is_sprint:
			velocity = forward * 3.5 + Vector3.UP * 0.8 + carrier_vel
			var spin_axis: Vector3 = Vector3.UP.cross(forward)
			spin = spin_axis.normalized() * throw_spin if spin_axis.length_squared() > 0.001 else Vector3.ZERO
		elif is_bin_targeted and is_colliding():
			var target_bin: Node = _last_focus if (_last_focus != null and _last_focus.is_in_group("intake_bin")) \
				else (_find_drop_parent.get_parent() if _find_drop_parent != null else null)
			var drop_pos: Vector3 = get_collision_point() + Vector3.UP * 0.12
			if target_bin != null and target_bin.has_method("is_over_bin"):
				var local_drop: Vector3 = target_bin.to_local(get_collision_point())
				drop_pos = target_bin.to_global(Vector3(clampf(local_drop.x, -0.16, 0.16), 0.14, clampf(local_drop.z, -0.10, 0.10)))
			item.global_position = drop_pos
			velocity = Vector3.DOWN * 0.35
			spin = Vector3(randf_range(-0.3, 0.3), randf_range(-0.3, 0.3), randf_range(-0.3, 0.3))
		else:
			# Gentle release / drop right in front of the player under gravity
			velocity = forward * 0.35 + Vector3.DOWN * 0.15 + carrier_vel
			spin = Vector3(randf_range(-0.4, 0.4), randf_range(-0.4, 0.4), randf_range(-0.4, 0.4))
	else:
		velocity = forward * throw_speed + Vector3.UP * throw_lift + carrier_vel
		var spin_axis: Vector3 = Vector3.UP.cross(forward)
		spin = spin_axis.normalized() * throw_spin if spin_axis.length_squared() > 0.001 else Vector3.ZERO
	item.throw(velocity, spin)
	_update_context()


## Walks up from the aimed door leaf to the door that owns it.
func _aimed_door(collider: Object) -> Node3D:
	var node: Node = collider as Node
	if node == null or not node.is_in_group("door_leaf"):
		return null
	while node != null:
		if node.is_in_group("door") and node.has_method("toggle_door"):
			return node as Node3D
		node = node.get_parent()
	return null

## Walks up from the collider to find a DisplayShelf if aimed at.
func _aimed_shelf(collider: Object) -> Node:
	var node: Node = collider as Node
	while node != null:
		if node.is_in_group("display_shelf") or node.has_method("can_accept_item"):
			return node
		node = node.get_parent()
	return null

## Grabs the aimed lid or operates a lock.
func operate_baggage() -> void:
	if held_item != null or is_dragging():
		return
	force_raycast_update()
	lock_ray.force_raycast_update()
	_update_context()
	var area: Area3D = _aimed_baggage_area()
	if area != null:
		var lock: BaggageLock = area.owner as BaggageLock
		var opening: BaggageOpening = area.owner as BaggageOpening
		if lock != null:
			if lock.begin_drag(area):
				_grabbed_lock = lock
			else:
				lock.operate(area)
				if is_instance_valid(_inspection_item):
					_pressed_lock_cursor = &"latch_held" if lock.dials.is_empty() else &"dial_held"
		elif opening != null and opening.begin_lid_drag(area, lock_ray.get_collision_point()):
			_grabbed_lid = opening
		_update_context()
		return
	
	var find_item: FindItem = _aimed_find_item()
	if find_item != null and not find_item.is_in_group("intake_bin"):
		_grabbed_find_item = find_item
		_find_drag_origin = find_item.global_transform
		find_item.play_pickup()
		_update_context()

## Keeps the player in reach while holding a mechanism or an item.
func is_dragging() -> bool:
	return is_instance_valid(_grabbed_lock) or is_instance_valid(_grabbed_lid) or is_instance_valid(_grabbed_find_item)

## Reports whether the player is currently dragging a find item in inspection mode.
func is_dragging_find_item() -> bool:
	return is_instance_valid(_grabbed_find_item)

## Rotates either the currently dragged find item or the aimed find item on the workbench.
func rotate_inspection_find_item(angle_rad: float) -> bool:
	var target_item: FindItem = _grabbed_find_item
	if not is_instance_valid(target_item):
		target_item = _aimed_find_item()
	if not is_instance_valid(target_item) or target_item.is_in_group("intake_bin"):
		return false
	target_item.rotate_on_surface(angle_rad)
	if target_item.get_parent() is BaggageCompartment:
		var comp: BaggageCompartment = target_item.get_parent() as BaggageCompartment
		comp.update_item_pose(target_item)
	_update_context()
	return true

## Holds the view steady while the player traces a zipper seam.
func is_dragging_zipper() -> bool:
	return is_instance_valid(_grabbed_lock)

## Routes mouse movement to the held zipper even after it moves away from the reticle.
func drag_baggage(motion: Vector2, camera: Camera3D) -> void:
	if not is_dragging_zipper():
		return
	_drag_view = camera
	_grabbed_lock.drag(motion, camera)
	_update_context()

## Moves the gripped point along the hinge after the player turns the camera.
func update_lid_grip() -> void:
	if is_instance_valid(_grabbed_lid):
		_grabbed_lid.aim_held_lid(lock_ray.global_position, lock_ray.to_global(lock_ray.target_position))

## Releases the grip on mouse-up or when the game pauses.
func release_baggage() -> void:
	if not is_dragging() and _pressed_lock_cursor == &"":
		return
	if is_instance_valid(_grabbed_lock):
		_grabbed_lock.end_drag()
	if is_instance_valid(_grabbed_lid):
		_grabbed_lid.end_lid_drag()
	if is_instance_valid(_grabbed_find_item):
		_release_grabbed_find_item()
	_grabbed_lock = null
	_grabbed_lid = null
	_grabbed_find_item = null
	_drag_view = null
	_pressed_lock_cursor = &""
	_update_context()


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
	var plane_y: float = _inspection_item.global_position.y + 0.04 if is_instance_valid(_inspection_item) else global_position.y
	var table_plane: Plane = Plane(Vector3.UP, plane_y)
	var intersection: Variant = table_plane.intersects_ray(ray_origin, ray_dir)
	if intersection != null:
		_grabbed_find_item.global_position = (intersection as Vector3) + Vector3.UP * 0.02


func _aimed_find_item() -> FindItem:
	var area: Area3D = lock_ray.get_collider() as Area3D
	if area != null:
		var node: Node = area
		while node != null:
			if node is FindItem:
				return node as FindItem
			node = node.get_parent()
	var body: Object = get_collider()
	if body != null:
		var node: Node = body as Node
		while node != null:
			if node is FindItem:
				return node as FindItem
			node = node.get_parent()
	return null

func get_aimed_find_item() -> FindItem:
	return _aimed_find_item()

func _find_compartment_at(point: Vector3) -> BaggageCompartment:
	if _target != null and _target.has_method("is_point_inside_compartment"):
		if _target.call("is_point_inside_compartment", point):
			return _target.call("get_compartment") as BaggageCompartment
	for node: Node in get_tree().get_nodes_in_group("luggage"):
		if node.has_method("is_point_inside_compartment"):
			if node.call("is_point_inside_compartment", point):
				return node.call("get_compartment") as BaggageCompartment
	return null

func _aimed_baggage_area() -> Area3D:
	var area: Area3D = lock_ray.get_collider() as Area3D
	if area == null:
		return null
	if is_instance_valid(_inspection_item) and not _inspection_item.is_ancestor_of(area):
		return null
	var lock: BaggageLock = area.owner as BaggageLock
	var opening: BaggageOpening = area.owner as BaggageOpening
	if not ((lock != null and lock.can_operate(area))
			or (opening != null and opening.can_grab_lid(area))):
		return null
	if is_colliding() and (_target == null or not _target.is_ancestor_of(area)):
		var ray_origin: Vector3 = global_position
		if ray_origin.distance_squared_to(get_collision_point()) < ray_origin.distance_squared_to(lock_ray.get_collision_point()):
			return null
	return area

## Frozen pile luggage is aim-only until taken, so it cannot support a placed bag.
func _is_frozen_luggage(body: Object) -> bool:
	var rigid: RigidBody3D = body as RigidBody3D
	if rigid == null or not rigid.freeze or rigid.is_in_group("intake_bin"):
		return false
	if is_instance_valid(rigid.get("inspection_view")):
		return false
	return true


func _update_context() -> void:
	var collider: Object = get_collider() if is_colliding() else null
	_target = collider as RigidBody3D if collider is Node and collider.is_in_group("luggage") else null
	var item_name: String = ""
	var action: String = ""
	var inspecting: bool = is_instance_valid(_inspection_item)
	var cursor: StringName = &"pointer"
	var aimed_find: FindItem = _aimed_find_item() if held_item == null else null
	_workbench = null
	_bin_workbench = null
	_find_drop_parent = null
	_shelf = null
	_door = null
	if held_item != null:
		_update_carry_position()
		item_name = held_item.display_name
		_can_place = false
		if is_colliding() and not _is_frozen_luggage(collider):
			if held_item is FindItem:
				var is_bin: bool = held_item.is_in_group("intake_bin")
				var comp: BaggageCompartment = null if is_bin else _find_compartment_at(get_collision_point())
				var shelf: Node = null if is_bin else _aimed_shelf(collider)
				var surface: Node = collider as Node
				if is_bin and surface != null and surface.has_method("can_dock_bin") \
						and surface.call("can_dock_bin", held_item, get_collision_point()):
					_bin_workbench = surface as StaticBody3D
					_can_place = true
					action = "E  ·  Вернуть контейнер"
				elif comp != null:
					_can_place = true
					action = "E  ·  Положить в багаж"
				elif shelf != null and shelf.has_method("can_accept_item") and shelf.call("can_accept_item", held_item):
					_shelf = shelf
					_placement = shelf.call("get_placement_for", held_item, get_collision_point())
					_can_place = true
					action = "E  ·  Поставить на полку"
				elif shelf != null and shelf.has_method("has_free_slot") and not shelf.call("has_free_slot"):
					_shelf = shelf
					_can_place = false
					action = "Все места на полке заняты"
				elif not is_bin and surface != null and surface.has_method("get_find_drop"):
					var drop_point: Vector3 = get_collision_point()
					var points_down: bool = get_collision_normal().dot(Vector3.UP) > 0.7
					var is_over_bin_opening: bool = false
					if surface.is_in_group("intake_bin"):
						# A grip may occlude the floor, so project through it into the opening.
						var height: float = (surface as Node3D).global_position.y + float(surface.get("floor_height"))
						var floor: Plane = Plane(Vector3.UP, height)
						var direction: Vector3 = to_global(target_position) - global_position
						var projected_point: Variant = floor.intersects_ray(global_position, direction) if direction.y < 0.0 else null
						if projected_point != null:
							drop_point = projected_point
							points_down = true
						is_over_bin_opening = true
					elif surface.has_method("can_dock_bin"):
						var dock_bin: Node = surface.get("intake_bin")
						if dock_bin != null and dock_bin.has_method("is_over_bin") and dock_bin.call("is_over_bin", drop_point):
							is_over_bin_opening = true
					if points_down:
						var basis: Basis = Basis(Vector3.UP, carry_anchor.global_rotation.y)
						var landing: Dictionary = surface.call("get_find_drop", held_item, drop_point, basis)
						if not landing.is_empty():
							_find_drop_parent = landing["parent"]
							_placement = landing["pose"]
							_can_place = true
							_drop_gravity = false
							action = "E  ·  Положить в контейнер" if _find_drop_parent.is_in_group("intake_bin_contents") else "E  ·  Выложить"
						elif is_over_bin_opening:
							var target_bin: Node = surface if surface.is_in_group("intake_bin") else surface.get("intake_bin")
							_find_drop_parent = target_bin.get("contents") if target_bin != null and target_bin.get("contents") != null else target_bin
							var yaw: float = carry_anchor.global_rotation.y
							_placement = Transform3D(Basis(Vector3.UP, yaw), drop_point + Vector3.UP * 0.10)
							_can_place = true
							_drop_gravity = true
							action = "E  ·  Сбросить в контейнер"
				elif get_collision_normal().dot(Vector3.UP) > 0.7:
					var find_item: FindItem = held_item as FindItem
					var bottom_y: float = 0.02
					if find_item.item_data != null:
						bottom_y = find_item.item_data.collision_size.y * 0.5 - find_item.item_data.collision_center.y
					var yaw: float = carry_anchor.global_rotation.y
					_placement = Transform3D(Basis(Vector3.UP, yaw), get_collision_point() + Vector3.UP * maxf(0.005, bottom_y))
					_can_place = true
					_drop_gravity = false
					action = "E  ·  Положить"
			elif get_collision_normal().dot(Vector3.UP) > 0.7:
				if collider is StaticBody3D and collider.has_method("can_accept"):
					_workbench = collider as StaticBody3D
					_can_place = _workbench.can_accept(held_item)
				else:
					var yaw: float = carry_anchor.global_rotation.y
					_placement = Transform3D(Basis(Vector3.UP, yaw), get_collision_point() + Vector3.UP * 0.035)
					_can_place = held_item.can_place(_placement)
				_drop_gravity = false
		if held_item is FindItem:
			var find_held: FindItem = held_item as FindItem
			item_name = find_held.get_header_badge() + "\n" + find_held.display_name
			var desc: String = find_held.get_description()
			var prompt: String = ""
			var is_bin_targeted: bool = (_find_drop_parent != null and _find_drop_parent.is_in_group("intake_bin_contents")) \
				or (collider != null and collider.is_in_group("intake_bin"))
			var drop_label: String = "ПКМ  ·  Отпустить в контейнер" if is_bin_targeted else "ПКМ  ·  Отпустить"
			if _can_place:
				prompt = action + "   " + drop_label + "   ЛКМ  ·  Осмотр"
			else:
				if _shelf != null:
					prompt = action + "   " + drop_label
				else:
					prompt = drop_label + "   ЛКМ  ·  Осмотр"
			action = (desc + "\n\n" if not desc.is_empty() else "") + prompt
		else:
			if _workbench != null:
				action = ("E  ·  На верстак" if _can_place else "Верстак занят") + "   ПКМ  ·  Бросить"
			else:
				action = ("E  ·  Поставить" if _can_place else "ПКМ  ·  Бросить   ЛКМ  ·  Осмотр")
	elif is_instance_valid(_grabbed_lock):
		item_name = _grabbed_lock.display_name
		action = _grabbed_lock.get_drag_prompt(_drag_view)
		cursor = &"zipper_held"
	elif is_instance_valid(_grabbed_lid):
		item_name = "Держите крышку"
		cursor = &"lid_held"
	elif is_instance_valid(_grabbed_find_item):
		item_name = _grabbed_find_item.get_header_badge() + "\n" + _grabbed_find_item.display_name
		var desc: String = _grabbed_find_item.get_description()
		var prompt: String = "ПКМ / Колёсико  ·  Повернуть   ЛКМ  ·  Положить"
		action = (desc + "\n\n" if not desc.is_empty() else "") + prompt
		cursor = &"lid_held"
	else:
		var area: Area3D = _aimed_baggage_area()
		var lock: BaggageLock = area.owner as BaggageLock if area != null else null
		var opening: BaggageOpening = area.owner as BaggageOpening if area != null else null
		if inspecting and lock != null:
			item_name = lock.display_name
			action = lock.get_prompt(area)
			if lock.drag_path != null:
				cursor = &"zipper"
			else:
				cursor = &"latch" if lock.dials.is_empty() else &"dial"
		elif inspecting and opening != null:
			item_name = "Крышка"
			action = opening.get_grip_prompt()
			cursor = &"lid"
		elif inspecting and aimed_find != null:
			item_name = aimed_find.get_header_badge() + "\n" + aimed_find.display_name
			var desc: String = aimed_find.get_description()
			var prompt: String = "E  ·  Достать" if aimed_find.is_in_group("intake_bin") else "ЛКМ  ·  Переместить   ПКМ  ·  Повернуть   E  ·  Взять"
			action = (desc + "\n\n" if not desc.is_empty() else "") + prompt
			cursor = &"lid"
		elif inspecting:
			item_name = _inspection_item.display_name
			action = _inspection_item.get_opening_prompt()
		else:
			if _target == null:
				_target = _aim_assist.probe(_body_ray_target.length())
			if _target != null and is_instance_valid(_target.get("inspection_view")):
				item_name = _target.display_name
				action = "F  ·  Осмотреть   E  ·  Взять" if _target.can_pick_up() else "F  ·  Осмотреть"
			elif _target != null:
				item_name = _target.display_name
				action = _target.get_opening_prompt()
			elif aimed_find != null:
				item_name = aimed_find.get_header_badge() + "\n" + aimed_find.display_name
				var desc: String = aimed_find.get_description()
				var prompt: String = "E  ·  Взять контейнер" if aimed_find.is_in_group("intake_bin") else "E  ·  Взять"
				action = (desc + "\n\n" if not desc.is_empty() else "") + prompt
			else:
				_door = _aimed_door(collider)
				if _door != null:
					item_name = _door.call("get_door_name")
					action = _door.call("get_door_prompt")
	if inspecting:
		action += "   Esc  ·  Выйти"
		if _pressed_lock_cursor != &"":
			cursor = _pressed_lock_cursor
	else:
		cursor = &""
	if cursor != _last_inspection_cursor:
		_last_inspection_cursor = cursor
		inspection_cursor_changed.emit(cursor)
	var context: String = item_name + action + str(held_item != null)
	if context != _last_context:
		_last_context = context
		context_changed.emit(item_name, action, held_item != null)
	var focus_target: RigidBody3D = null
	if not inspecting:
		if held_item == null:
			if _target != null:
				if not is_instance_valid(_target.get("inspection_view")):
					focus_target = _target
			elif aimed_find != null:
				focus_target = aimed_find
		elif held_item is FindItem and not held_item.is_in_group("intake_bin"):
			if collider != null and collider.is_in_group("intake_bin"):
				focus_target = collider as RigidBody3D
			elif _workbench != null and is_instance_valid(_workbench.get("intake_bin")):
				var wb_bin: RigidBody3D = _workbench.get("intake_bin") as RigidBody3D
				if wb_bin != null and wb_bin.has_method("is_over_bin") and wb_bin.call("is_over_bin", get_collision_point()):
					focus_target = wb_bin
	if not is_instance_valid(_last_focus):
		_last_focus = null
	if focus_target != _last_focus:
		_last_focus = focus_target
		focus_changed.emit(focus_target)

## Constrains player movement velocity into blocking obstacles while carrying luggage.
func constrain_carry_velocity(vel: Vector3) -> Vector3:
	if held_item == null or not carry_clearance.is_colliding():
		return vel
	var target_dist: float = maxf(0.01, absf(carry_clearance.target_position.z))
	var min_fraction: float = _min_carry_reach() / target_dist
	if carry_clearance.get_closest_collision_safe_fraction() > min_fraction:
		return vel
	for index: int in range(carry_clearance.get_collision_count()):
		var normal: Vector3 = carry_clearance.get_collision_normal(index)
		if normal.dot(Vector3.UP) < 0.6 and vel.dot(normal) < 0.0:
			vel -= normal * vel.dot(normal)
	return vel

func _update_carry_position() -> void:
	carry_clearance.position = _carry_origin
	var rest_target: Vector3 = FIND_REST_TARGET if (held_item is FindItem) else CARRY_REST_TARGET
	var inspect_target: Vector3 = FIND_INSPECT_TARGET if (held_item is FindItem) else CARRY_INSPECT_TARGET
	var far_target: Vector3 = FIND_FAR_TARGET if (held_item is FindItem) else CARRY_FAR_TARGET

	var desired_target: Vector3
	if _carry_zoom_current >= 0.0:
		desired_target = rest_target.lerp(inspect_target, _carry_zoom_current)
	else:
		desired_target = rest_target.lerp(far_target, -_carry_zoom_current)
	carry_clearance.target_position = Vector3.ZERO
	var sphere: SphereShape3D = carry_clearance.shape as SphereShape3D

	for attempt: int in range(3):
		carry_clearance.force_shapecast_update()
		if not carry_clearance.is_colliding():
			break
		for index: int in range(carry_clearance.get_collision_count()):
			var normal: Vector3 = carry_clearance.get_collision_normal(index)
			var point: Vector3 = carry_clearance.get_collision_point(index)
			var distance: float = (carry_clearance.global_position - point).dot(normal)
			carry_clearance.global_position += normal * maxf(0.0, sphere.radius + 0.03 - distance)

	carry_clearance.target_position = desired_target
	carry_clearance.force_shapecast_update()
	var fraction: float = carry_clearance.get_closest_collision_safe_fraction()
	var anchor: Vector3 = carry_clearance.position - _carry_origin + carry_clearance.target_position * fraction
	# Walls may push the bag back, but never closer than its own face allows.
	anchor.z = minf(anchor.z, -_min_carry_reach())
	
	var dynamic_offset: Vector3 = Vector3(_sway_offset.x, _sway_offset.y, 0.0) + _bob_offset
	carry_anchor.position = anchor + dynamic_offset

	# Presentation tilt when inspecting + subtle sway banking
	var inspect_pitch: float = deg_to_rad(8.5) * clampf(_carry_zoom_current, 0.0, 1.0)
	var sway_pitch: float = -_sway_offset.y * 0.5
	var sway_roll: float = -_sway_offset.x * 0.7
	carry_anchor.rotation = Vector3(inspect_pitch + sway_pitch, 0.0, sway_roll)


## Keeps the held bag's front face clear of the camera near plane.
func _min_carry_reach() -> float:
	var half_depth: float = 0.0
	if held_item != null and held_item.has_method("get_carry_half_depth"):
		half_depth = held_item.get_carry_half_depth()
	var min_reach: float = 0.20 if (held_item is FindItem) else carry_min_reach
	return maxf(min_reach, half_depth + carry_face_margin)


func _apply_carry_rotation(relative: Vector2) -> void:
	if held_item == null:
		return
	var rot_y: Basis = Basis(Vector3.UP, -relative.x * carry_rotation_sensitivity)
	var rot_x: Basis = Basis(Vector3.RIGHT, -relative.y * carry_rotation_sensitivity)
	var new_basis: Basis = (rot_y * rot_x * held_item.transform.basis).orthonormalized()
	var pivot_offset: Vector3 = held_item.get_carry_pivot_offset() if held_item.has_method("get_carry_pivot_offset") else Vector3.ZERO
	held_item.transform.basis = new_basis
	held_item.position = -(new_basis * pivot_offset)


## Rotates the held baggage in 3D around the camera view axes while holding LMB.
func rotate_held_item(relative: Vector2) -> void:
	if held_item == null:
		return
	if _reset_tween != null and _reset_tween.is_running():
		_reset_tween.kill()
	if held_item.has_method("cancel_pickup_tween"):
		held_item.call("cancel_pickup_tween")
	_is_dragging_held_item = true
	_apply_carry_rotation(relative)
	var target_vel: Vector2 = relative * 45.0
	_carry_rot_velocity = _carry_rot_velocity.lerp(target_vel, 0.45)
	var max_vel: float = 1200.0
	if _carry_rot_velocity.length() > max_vel:
		_carry_rot_velocity = _carry_rot_velocity.normalized() * max_vel


## Signals that the player released LMB while dragging the held item.
func end_drag_held_item() -> void:
	if _is_dragging_held_item and _carry_rot_velocity.length() > 300.0:
		_play_handling_sound(-20.0)
	_is_dragging_held_item = false


## Injects camera turn lag into the held item for weight and inertia.
func apply_camera_sway(relative: Vector2) -> void:
	if held_item == null:
		return
	var inspect_factor: float = clampf(1.0 - _carry_zoom_current * 0.7, 0.2, 1.0)
	var sway_target_x: float = clampf(-relative.x * 0.00035 * carry_sway_amount * inspect_factor, -0.035, 0.035)
	var sway_target_y: float = clampf(relative.y * 0.0003 * carry_sway_amount * inspect_factor, -0.025, 0.025)
	_sway_offset += Vector2(sway_target_x, sway_target_y)
	_sway_offset = _sway_offset.clamp(Vector2(-0.04, -0.03), Vector2(0.04, 0.03))


## Adjusts the carry distance: direction > 0 zooms in (closer), direction < 0 zooms out (further).
func zoom_carry(direction: float) -> void:
	carry_zoom_target = clampf(carry_zoom_target + direction * 0.20, -1.0, 1.0)
	_play_handling_sound(-18.0)


## Smoothly resets the held baggage orientation and zoom to the resting hip pose.
func reset_carry_inspection() -> void:
	carry_zoom_target = 0.0
	_carry_rot_velocity = Vector2.ZERO
	_is_dragging_held_item = false
	if held_item != null:
		_play_handling_sound(-14.0)
		var pivot_offset: Vector3 = held_item.get_carry_pivot_offset() if held_item.has_method("get_carry_pivot_offset") else Vector3.ZERO
		if _reset_tween != null and _reset_tween.is_running():
			_reset_tween.kill()
		_reset_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_reset_tween.tween_property(held_item, "rotation", Vector3.ZERO, 0.22)
		_reset_tween.tween_property(held_item, "position", -pivot_offset, 0.22)
