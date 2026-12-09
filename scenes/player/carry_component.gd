class_name CarryComponent
extends Node

## Handles holding, throwing, position clearance, camera sway, bobbing and inspection rotation
## for luggage and found items carried in first-person view.

const FindItem = preload("res://scenes/items/find_item.gd")
const FLOOR_PUFF: PackedScene = preload("res://scenes/effects/throw_floor_puff.tscn")

const CARRY_INSPECT_TARGET: Vector3 = Vector3(0.0, -0.18, -0.50)
const CARRY_REST_TARGET: Vector3 = Vector3(0.0, -0.22, -0.85)
const CARRY_FAR_TARGET: Vector3 = Vector3(0.0, -0.24, -1.25)

const FIND_REST_TARGET: Vector3 = Vector3(0.12, -0.16, -0.48)
const FIND_INSPECT_TARGET: Vector3 = Vector3(0.0, -0.12, -0.32)
const FIND_FAR_TARGET: Vector3 = Vector3(0.16, -0.20, -0.65)

@export_group("Carry Parameters")
@export_range(0.3, 1.5, 0.05, "suffix:m") var carry_min_reach: float = 0.44
@export_range(0.0, 0.3, 0.01, "suffix:m") var carry_face_margin: float = 0.08
@export_range(0.001, 0.02, 0.0005) var carry_rotation_sensitivity: float = 0.0055
@export_range(2.0, 20.0, 0.5) var carry_rotation_damping: float = 9.0
@export_range(0.0, 2.0, 0.05) var carry_sway_amount: float = 0.65
@export_range(0.0, 2.0, 0.05) var carry_bob_amount: float = 0.55

@export_group("Throw Parameters")
@export_range(1.0, 15.0, 0.1, "suffix:m/s") var throw_speed: float = 5.5
@export_range(0.0, 3.0, 0.1, "suffix:m/s") var throw_lift: float = 1.0
@export_range(0.0, 12.0, 0.5, "suffix:rad/s") var throw_spin: float = 3.0

var held_item: RigidBody3D
var carry_anchor: Marker3D
var carry_clearance: ShapeCast3D

var carry_zoom_target: float = 0.0
var _carry_zoom_current: float = 0.0
var _carry_rot_velocity: Vector2 = Vector2.ZERO
var _is_dragging_held_item: bool = false
var _reset_tween: Tween
var _sway_offset: Vector2 = Vector2.ZERO
var _bob_offset: Vector3 = Vector3.ZERO
var _bob_phase: float = 0.0
var _carry_origin: Vector3
var _default_clearance_shape: Shape3D
var _find_clearance_shape: SphereShape3D
var _last_handling_sound_time: int = 0


func setup(anchor: Marker3D, clearance: ShapeCast3D) -> void:
	carry_anchor = anchor
	carry_clearance = clearance
	if carry_clearance != null:
		_carry_origin = carry_clearance.position
		_default_clearance_shape = carry_clearance.shape


func physics_update(delta: float, carrier: CharacterBody3D) -> void:
	if held_item == null:
		_carry_zoom_current = 0.0
		carry_zoom_target = 0.0
		_carry_rot_velocity = Vector2.ZERO
		_sway_offset = Vector2.ZERO
		_bob_offset = Vector3.ZERO
		if carry_anchor != null:
			carry_anchor.rotation = Vector3.ZERO
		return

	_carry_zoom_current = lerpf(_carry_zoom_current, carry_zoom_target, 1.0 - exp(-18.0 * delta))
	if absf(_carry_zoom_current - carry_zoom_target) < 0.003:
		_carry_zoom_current = carry_zoom_target

	# Spin inertia / damping
	if _is_dragging_held_item:
		_carry_rot_velocity = _carry_rot_velocity.move_toward(Vector2.ZERO, delta * 400.0)
	elif _carry_rot_velocity.length_squared() > 1.0 and (_reset_tween == null or not _reset_tween.is_running()):
		apply_carry_rotation(_carry_rot_velocity * delta)
		_carry_rot_velocity = _carry_rot_velocity.lerp(Vector2.ZERO, 1.0 - exp(-carry_rotation_damping * delta))
		if _carry_rot_velocity.length_squared() < 1.0:
			_carry_rot_velocity = Vector2.ZERO

	# Camera sway decay
	_sway_offset = _sway_offset.lerp(Vector2.ZERO, 1.0 - exp(-15.0 * delta))
	if _sway_offset.length_squared() < 0.000005:
		_sway_offset = Vector2.ZERO

	# Walking bobbing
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


func _configure_clearance_for_held_item() -> bool:
	if held_item is FindItem:
		if _find_clearance_shape == null:
			_find_clearance_shape = SphereShape3D.new()
		var item: FindItem = held_item as FindItem
		var half_extents: Vector3 = item.get_half_extents_in_basis(item.transform.basis)
		_find_clearance_shape.radius = clampf(half_extents.length() + 0.02, 0.06, 0.16)
		carry_clearance.shape = _find_clearance_shape
		carry_clearance.position = Vector3.ZERO
		return true
	if _default_clearance_shape != null:
		carry_clearance.shape = _default_clearance_shape
	carry_clearance.position = _carry_origin
	return false


func update_carry_position() -> void:
	if held_item == null or carry_clearance == null or carry_anchor == null:
		return
	var is_find: bool = _configure_clearance_for_held_item()
	var rest_target: Vector3 = FIND_REST_TARGET if is_find else CARRY_REST_TARGET
	var inspect_target: Vector3 = FIND_INSPECT_TARGET if is_find else CARRY_INSPECT_TARGET
	var far_target: Vector3 = FIND_FAR_TARGET if is_find else CARRY_FAR_TARGET

	var desired_target: Vector3
	if _carry_zoom_current >= 0.0:
		desired_target = rest_target.lerp(inspect_target, _carry_zoom_current)
	else:
		desired_target = rest_target.lerp(far_target, -_carry_zoom_current)

	var anchor: Vector3
	var fraction: float = 1.0
	if is_find:
		carry_clearance.target_position = desired_target
		carry_clearance.force_shapecast_update()
		fraction = carry_clearance.get_closest_collision_safe_fraction()
		anchor = desired_target * fraction
		if fraction >= 0.999:
			anchor.z = minf(anchor.z, -min_carry_reach())
		else:
			anchor.z = minf(anchor.z, -0.08)
	else:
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
		fraction = carry_clearance.get_closest_collision_safe_fraction()
		anchor = carry_clearance.position - _carry_origin + carry_clearance.target_position * fraction
		anchor.z = minf(anchor.z, -min_carry_reach())

	var dynamic_offset: Vector3 = (Vector3(_sway_offset.x, _sway_offset.y, 0.0) + _bob_offset) * fraction
	carry_anchor.position = anchor + dynamic_offset

	var inspect_pitch: float = deg_to_rad(8.5) * clampf(_carry_zoom_current, 0.0, 1.0)
	var sway_pitch: float = -_sway_offset.y * 0.5
	var sway_roll: float = -_sway_offset.x * 0.7
	carry_anchor.rotation = Vector3(inspect_pitch + sway_pitch, 0.0, sway_roll)


func min_carry_reach() -> float:
	var half_depth: float = 0.0
	if held_item != null and held_item.has_method("get_carry_half_depth"):
		half_depth = held_item.get_carry_half_depth()
	var min_reach: float = 0.20 if (held_item is FindItem) else carry_min_reach
	return maxf(min_reach, half_depth + carry_face_margin)


func apply_carry_rotation(relative: Vector2) -> void:
	if held_item == null:
		return
	var rot_y: Basis = Basis(Vector3.UP, -relative.x * carry_rotation_sensitivity)
	var rot_x: Basis = Basis(Vector3.RIGHT, -relative.y * carry_rotation_sensitivity)
	var new_basis: Basis = (rot_y * rot_x * held_item.transform.basis).orthonormalized()
	var pivot_offset: Vector3 = held_item.get_carry_pivot_offset() if held_item.has_method("get_carry_pivot_offset") else Vector3.ZERO
	held_item.transform.basis = new_basis
	held_item.position = -(new_basis * pivot_offset)


func rotate_held_item(relative: Vector2) -> void:
	if held_item == null:
		return
	if _reset_tween != null and _reset_tween.is_running():
		_reset_tween.kill()
	if held_item.has_method("cancel_pickup_tween"):
		held_item.call("cancel_pickup_tween")
	_is_dragging_held_item = true
	apply_carry_rotation(relative)
	var target_vel: Vector2 = relative * 45.0
	_carry_rot_velocity = _carry_rot_velocity.lerp(target_vel, 0.45)
	var max_vel: float = 1200.0
	if _carry_rot_velocity.length() > max_vel:
		_carry_rot_velocity = _carry_rot_velocity.normalized() * max_vel


func end_drag_held_item() -> void:
	if _is_dragging_held_item and _carry_rot_velocity.length() > 300.0:
		play_handling_sound(-20.0)
	_is_dragging_held_item = false


func apply_camera_sway(relative: Vector2) -> void:
	if held_item == null:
		return
	var inspect_factor: float = clampf(1.0 - _carry_zoom_current * 0.7, 0.2, 1.0)
	var sway_target_x: float = clampf(-relative.x * 0.00035 * carry_sway_amount * inspect_factor, -0.035, 0.035)
	var sway_target_y: float = clampf(relative.y * 0.0003 * carry_sway_amount * inspect_factor, -0.025, 0.025)
	_sway_offset += Vector2(sway_target_x, sway_target_y)
	_sway_offset = _sway_offset.clamp(Vector2(-0.04, -0.03), Vector2(0.04, 0.03))


func zoom_carry(direction: float) -> void:
	carry_zoom_target = clampf(carry_zoom_target + direction * 0.20, -1.0, 1.0)
	play_handling_sound(-18.0)


func reset_carry_inspection() -> void:
	carry_zoom_target = 0.0
	_carry_rot_velocity = Vector2.ZERO
	_is_dragging_held_item = false
	if held_item != null:
		play_handling_sound(-14.0)
		var pivot_offset: Vector3 = held_item.get_carry_pivot_offset() if held_item.has_method("get_carry_pivot_offset") else Vector3.ZERO
		if _reset_tween != null and _reset_tween.is_running():
			_reset_tween.kill()
		_reset_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_reset_tween.tween_property(held_item, "rotation", Vector3.ZERO, 0.22)
		_reset_tween.tween_property(held_item, "position", -pivot_offset, 0.22)


func constrain_carry_velocity(vel: Vector3) -> Vector3:
	if held_item == null or carry_clearance == null or not carry_clearance.is_colliding():
		return vel
	var target_dist: float = maxf(0.01, absf(carry_clearance.target_position.z))
	var min_fraction: float = min_carry_reach() / target_dist
	if carry_clearance.get_closest_collision_safe_fraction() > min_fraction:
		return vel
	for index: int in range(carry_clearance.get_collision_count()):
		var normal: Vector3 = carry_clearance.get_collision_normal(index)
		if normal.dot(Vector3.UP) < 0.6 and vel.dot(normal) < 0.0:
			vel -= normal * vel.dot(normal)
	return vel


func pick_up(pickup_item: RigidBody3D, carrier: CharacterBody3D) -> void:
	if pickup_item == null:
		return
	held_item = pickup_item
	if carry_clearance != null:
		carry_clearance.add_exception(held_item)
	if carrier != null:
		held_item.add_collision_exception_with(carrier)
		carrier.add_collision_exception_with(held_item)
		if held_item.has_node("%Contents"):
			var contents_node: Node = held_item.get_node("%Contents")
			for child: Node in contents_node.get_children():
				if child is CollisionObject3D:
					child.add_collision_exception_with(carrier)
					carrier.add_collision_exception_with(child)
	held_item.pick_up(carry_anchor)
	carry_zoom_target = 0.0
	_carry_zoom_current = 0.0
	_carry_rot_velocity = Vector2.ZERO
	_is_dragging_held_item = false
	_sway_offset = Vector2.ZERO
	_bob_offset = Vector3.ZERO
	play_handling_sound(-14.0)


func release_held_item() -> RigidBody3D:
	var item: RigidBody3D = held_item
	if carry_clearance != null:
		if item != null:
			carry_clearance.remove_exception(item)
		if _default_clearance_shape != null:
			carry_clearance.shape = _default_clearance_shape
		carry_clearance.position = _carry_origin
	held_item = null
	carry_zoom_target = 0.0
	_carry_zoom_current = 0.0
	_carry_rot_velocity = Vector2.ZERO
	_is_dragging_held_item = false
	_sway_offset = Vector2.ZERO
	_bob_offset = Vector3.ZERO
	if carry_anchor != null:
		carry_anchor.rotation = Vector3.ZERO
	return item


func throw_item(carrier: CharacterBody3D, is_bin_targeted: bool, target_bin: Node, forward: Vector3, is_col: bool, col_pt: Vector3) -> void:
	if held_item == null:
		return
	var item: RigidBody3D = release_held_item()
	var carrier_vel: Vector3 = Vector3(carrier.velocity.x, 0.0, carrier.velocity.z) if carrier != null else Vector3.ZERO
	if carrier != null:
		item.add_collision_exception_with(carrier)
		carrier.add_collision_exception_with(item)
		if item.has_node("%Contents"):
			var contents_node: Node = item.get_node("%Contents")
			for child: Node in contents_node.get_children():
				if child is CollisionObject3D:
					child.add_collision_exception_with(carrier)
					carrier.add_collision_exception_with(child)
	var velocity: Vector3
	var spin: Vector3
	var free_throw: bool = true
	if item.is_in_group("intake_bin"):
		free_throw = false
		velocity = forward * 0.6 + Vector3.DOWN * 0.4 + carrier_vel
		spin = Vector3.ZERO
		item.global_position += forward * 0.15
	elif item is FindItem:
		var is_sprint: bool = Input.is_action_pressed("sprint")
		if is_sprint:
			velocity = forward * 3.5 + Vector3.UP * 0.8 + carrier_vel
			var spin_axis: Vector3 = Vector3.UP.cross(forward)
			spin = spin_axis.normalized() * throw_spin if spin_axis.length_squared() > 0.001 else Vector3.ZERO
		elif is_bin_targeted and is_col:
			free_throw = false
			var drop_pos: Vector3 = col_pt + Vector3.UP * 0.12
			if target_bin != null and target_bin.has_method("is_over_bin"):
				var local_drop: Vector3 = target_bin.to_local(col_pt)
				drop_pos = target_bin.to_global(Vector3(clampf(local_drop.x, -0.16, 0.16), 0.14, clampf(local_drop.z, -0.10, 0.10)))
			item.global_position = drop_pos
			velocity = Vector3.DOWN * 0.35
			spin = Vector3(randf_range(-0.3, 0.3), randf_range(-0.3, 0.3), randf_range(-0.3, 0.3))
		else:
			velocity = forward * 0.35 + Vector3.DOWN * 0.15 + carrier_vel
			spin = Vector3(randf_range(-0.4, 0.4), randf_range(-0.4, 0.4), randf_range(-0.4, 0.4))
	else:
		velocity = forward * throw_speed + Vector3.UP * throw_lift + carrier_vel
		var spin_axis: Vector3 = Vector3.UP.cross(forward)
		spin = spin_axis.normalized() * throw_spin if spin_axis.length_squared() > 0.001 else Vector3.ZERO
	item.throw(velocity, spin)
	if free_throw:
		var puff: ThrowLandingEffect = FLOOR_PUFF.instantiate() as ThrowLandingEffect
		add_child(puff)
		puff.watch(item)


func spawn_floor_puff_at(point: Vector3, normal: Vector3) -> void:
	var puff: ThrowLandingEffect = FLOOR_PUFF.instantiate() as ThrowLandingEffect
	add_child(puff)
	puff.play_at(point, normal)


func play_handling_sound(volume_db: float = -16.0) -> void:
	var now: int = Time.get_ticks_msec()
	if now - _last_handling_sound_time < 180:
		return
	_last_handling_sound_time = now
	if held_item != null and held_item.has_method("play_cloth"):
		held_item.call("play_cloth")
	var carrier: Node = get_tree().get_first_node_in_group("player")
	if carrier != null:
		var audio: AudioStreamPlayer = carrier.get_node_or_null("%InspectionAudio") as AudioStreamPlayer
		if audio != null:
			audio.volume_db = volume_db
			audio.play()
