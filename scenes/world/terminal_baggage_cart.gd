class_name TerminalBaggageCart
extends CharacterBody3D

## Modular Terminal 04 flatbed baggage pushcart with slotless physical cargo stabilization.

signal push_state_changed(pushing: bool)
signal bay_count_changed(bays: int)

const BAY_LENGTH: float = 0.648
const WHEEL_RADIUS: float = 0.064
const PILE_DECOR_LAYER: int = 6

@export var display_name: String = "Terminal Cart"

@export_group("Push")
## Horizontal distance kept between the player and the rear push grip.
@export_range(0.35, 1.0, 0.02, "suffix:m") var handle_clearance: float = 0.56
## Local +Z position of the push grip in the base 1-bay configuration.
@export_range(0.5, 1.2, 0.01, "suffix:m") var rear_handle_base_z: float = 0.758
## Extra tether margin beyond the nominal push distance before auto-detaching.
@export_range(0.8, 3.0, 0.1, "suffix:m") var tether_margin: float = 1.6
## Yaw follow responsiveness when unloaded.
@export_range(4.0, 20.0, 0.5) var follow_sharpness: float = 9.5
## Yaw follow responsiveness under heavy load.
@export_range(2.0, 14.0, 0.5) var loaded_follow_sharpness: float = 5.5
## Maximum horizontal follow speed.
@export_range(2.0, 14.0, 0.5, "suffix:m/s") var max_follow_speed: float = 8.0
## Base player speed multiplier while pushing an empty cart.
@export_range(0.5, 1.0, 0.02) var base_speed_scale: float = 1.0
## Speed multiplier reduction per stabilized cargo item.
@export_range(0.0, 0.1, 0.005) var speed_penalty_per_item: float = 0.0
## Minimum player speed multiplier under heavy cargo load.
@export_range(0.4, 1.0, 0.02) var min_speed_scale: float = 1.0

@export_group("Modular Geometry")
@export_range(1, 3, 1) var default_bay_count: int = 1
## Local Y height ceiling inside the bed below which cargo stabilizes while pushing.
@export_range(0.4, 1.4, 0.02, "suffix:m") var containment_top_y: float = 0.78

@onready var _model: Node3D = %Model
@onready var _cargo_anchor: Node3D = %CargoAnchor
@onready var _cargo_zone: Area3D = %CargoZone
@onready var _cargo_zone_shape: CollisionShape3D = %CargoZoneShape
@onready var _deck_col: CollisionShape3D = %DeckCollision
@onready var _wheel_col: CollisionShape3D = %WheelCollision
@onready var _wheel_front_col: CollisionShape3D = %WheelFrontCollision
@onready var _wheel_rear_col: CollisionShape3D = %WheelRearCollision
@onready var _rail_left_col: CollisionShape3D = %SideRailLeft
@onready var _rail_right_col: CollisionShape3D = %SideRailRight
@onready var _headboard_rear_col: CollisionShape3D = %HeadboardRearCollision
@onready var _headboard_front_col: CollisionShape3D = %HeadboardFrontCollision
@onready var _handle_col: CollisionShape3D = %HandleCollision
@onready var _latch_audio: AudioStreamPlayer3D = %LatchAudio
@onready var _economy: DirectiveEconomy = get_node_or_null("/root/Directives") as DirectiveEconomy

var _rear_sec: Node3D
var _front_sec: Node3D
var _mid_bays: Array[Node3D] = []
var _wheels: Array[Node3D] = []

var _base_deck_z: float = 1.32
var _base_wheel_z: float = 1.15
var _base_rail_z: float = 1.24
var _base_zone_z: float = 1.18
var _base_rear_hb_z: float = 0.625
var _base_front_hb_z: float = -0.625
var _base_front_wheel_z: float = -0.515
var _base_rear_wheel_z: float = 0.515
var _base_handle_z: float = 0.71

var _bay_count: int = 1
var _current_rear_handle_z: float = 0.758
var _pusher: CharacterBody3D
var _pinned_cargo: Array[Dictionary] = []


func _ready() -> void:
	_cache_base_dimensions()
	_resolve_model_parts()
	set_bay_count(_resolve_owned_bay_count())
	if _economy != null and not _economy.equipment_purchased.is_connected(_on_equipment_purchased):
		_economy.equipment_purchased.connect(_on_equipment_purchased)


func _exit_tree() -> void:
	stop_push()


func _cache_base_dimensions() -> void:
	if _deck_col.shape is BoxShape3D:
		_base_deck_z = (_deck_col.shape as BoxShape3D).size.z
	if _wheel_col.shape is BoxShape3D:
		_base_wheel_z = (_wheel_col.shape as BoxShape3D).size.z
	if _rail_left_col.shape is BoxShape3D:
		_base_rail_z = (_rail_left_col.shape as BoxShape3D).size.z
	if _cargo_zone_shape.shape is BoxShape3D:
		_base_zone_z = (_cargo_zone_shape.shape as BoxShape3D).size.z
	_base_rear_hb_z = _headboard_rear_col.position.z
	_base_front_hb_z = _headboard_front_col.position.z
	_base_front_wheel_z = _wheel_front_col.position.z
	_base_rear_wheel_z = _wheel_rear_col.position.z
	_base_handle_z = _handle_col.position.z
	_current_rear_handle_z = rear_handle_base_z


func _resolve_model_parts() -> void:
	var root_part: Node3D = _model.get_node_or_null("TerminalBaggageCart") as Node3D
	if root_part == null:
		root_part = _model
	_rear_sec = root_part.get_node_or_null("RearSection") as Node3D
	_front_sec = root_part.get_node_or_null("FrontSection") as Node3D
	var mid_template: Node3D = root_part.get_node_or_null("MidBay") as Node3D
	if mid_template != null:
		_mid_bays.append(mid_template)
	_wheels.clear()
	for section: Node3D in [_rear_sec, _front_sec]:
		if section == null:
			continue
		for wheel_name: StringName in [&"WheelRL", &"WheelRR", &"WheelFL", &"WheelFR"]:
			var wheel: Node3D = section.get_node_or_null(NodePath(wheel_name)) as Node3D
			if wheel != null:
				_wheels.append(wheel)


func _resolve_owned_bay_count() -> int:
	if _economy == null:
		return clampi(default_bay_count, 1, 3)
	if _economy.is_equipment_active(&"cart_bay_3"):
		return 3
	if _economy.is_equipment_active(&"cart_bay_2"):
		return 2
	return clampi(default_bay_count, 1, 3)


func _on_equipment_purchased(id: StringName) -> void:
	if id == &"cart_bay_2" or id == &"cart_bay_3":
		set_bay_count(_resolve_owned_bay_count())


## Returns the active number of modular center bays (1 to 3).
func get_bay_count() -> int:
	return _bay_count


## Updates the physical length of the cart by inserting modular center bays.
func set_bay_count(count: int) -> void:
	var target: int = clampi(count, 1, 3)
	if is_pushed():
		stop_push()
	_bay_count = target

	if not _mid_bays.is_empty():
		var template: Node3D = _mid_bays[0]
		var parent_node: Node = template.get_parent()
		while _mid_bays.size() < target and parent_node != null:
			var clone: Node3D = template.duplicate() as Node3D
			clone.name = "MidBay_%d" % _mid_bays.size()
			parent_node.add_child(clone)
			_mid_bays.append(clone)

	var half_extra: float = float(target - 1) * BAY_LENGTH * 0.5
	var extra: float = float(target - 1) * BAY_LENGTH

	if _rear_sec != null:
		_rear_sec.position.z = half_extra
	if _front_sec != null:
		_front_sec.position.z = -half_extra
	for i: int in range(_mid_bays.size()):
		var bay: Node3D = _mid_bays[i]
		bay.visible = i < target
		if i < target:
			bay.position.z = half_extra - float(i) * BAY_LENGTH

	_resize_box_z(_deck_col, _base_deck_z + extra)
	_resize_box_z(_wheel_col, _base_wheel_z + extra)
	_resize_box_z(_rail_left_col, _base_rail_z + extra)
	_resize_box_z(_rail_right_col, _base_rail_z + extra)
	_resize_box_z(_cargo_zone_shape, _base_zone_z + extra)

	_headboard_rear_col.position.z = _base_rear_hb_z + half_extra
	_headboard_front_col.position.z = _base_front_hb_z - half_extra
	_wheel_front_col.position.z = _base_front_wheel_z - half_extra
	_wheel_rear_col.position.z = _base_rear_wheel_z + half_extra
	_handle_col.position.z = _base_handle_z + half_extra
	_current_rear_handle_z = rear_handle_base_z + half_extra
	bay_count_changed.emit(_bay_count)


func _resize_box_z(col: CollisionShape3D, new_z: float) -> void:
	if col != null and col.shape is BoxShape3D:
		(col.shape as BoxShape3D).size.z = new_z


func _physics_process(delta: float) -> void:
	if is_instance_valid(_pusher):
		_update_pushed_motion(delta)
	else:
		if _pusher != null:
			stop_push()
		if not is_on_floor():
			velocity += get_gravity() * delta
		else:
			velocity.y = 0.0
		velocity.x = move_toward(velocity.x, 0.0, 20.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, 20.0 * delta)
		if not is_on_floor() or absf(velocity.x) > 0.001 or absf(velocity.z) > 0.001:
			move_and_slide()
			_spin_wheels(delta)


func _update_pushed_motion(delta: float) -> void:
	var forward: Vector3 = -_pusher.global_basis.z
	forward.y = 0.0
	if forward.length_squared() < 0.0001:
		forward = -global_basis.z
	forward = forward.normalized()

	var load_ratio: float = clampf(float(_pinned_cargo.size()) / 8.0, 0.0, 1.0)
	var sharpness: float = lerpf(follow_sharpness, loaded_follow_sharpness, load_ratio)
	var target_yaw: float = atan2(-forward.x, -forward.z)
	rotation.y = lerp_angle(rotation.y, target_yaw, clampf(sharpness * delta, 0.0, 1.0))

	var push_dist: float = _current_rear_handle_z + handle_clearance
	var desired_xz: Vector3 = _pusher.global_position + forward * push_dist
	var offset_xz: Vector3 = Vector3(desired_xz.x - global_position.x, 0.0, desired_xz.z - global_position.z)
	var step_vel: Vector3 = offset_xz / maxf(delta, 0.001)
	if step_vel.length() > max_follow_speed:
		step_vel = step_vel.normalized() * max_follow_speed

	velocity.x = step_vel.x
	velocity.z = step_vel.z
	if not is_on_floor():
		velocity += get_gravity() * delta
	else:
		velocity.y = 0.0
	move_and_slide()
	_spin_wheels(delta)

	var dist_xz: float = Vector2(global_position.x - _pusher.global_position.x, global_position.z - _pusher.global_position.z).length()
	if dist_xz > push_dist + tether_margin:
		stop_push()


func _spin_wheels(delta: float) -> void:
	var forward_speed: float = get_real_velocity().dot(-global_basis.z)
	if absf(forward_speed) < 0.02:
		return
	var angle_step: float = -(forward_speed * delta) / WHEEL_RADIUS
	for wheel: Node3D in _wheels:
		if is_instance_valid(wheel):
			wheel.rotate_x(angle_step)


## Returns whether the cart is currently being pushed by the player.
func is_pushed() -> bool:
	return is_instance_valid(_pusher)


## Returns the player movement speed multiplier while pushing this cart.
func get_push_speed_scale() -> float:
	var scale_val: float = base_speed_scale - float(_pinned_cargo.size()) * speed_penalty_per_item
	return maxf(min_speed_scale, scale_val)


## Returns the number of cargo items currently stabilized inside the bed.
func get_pinned_count() -> int:
	return _pinned_cargo.size()


## Reports whether a luggage body is currently pinned to or resting on/above this cart's bed.
func is_bag_on_cart(bag: RigidBody3D) -> bool:
	if not is_instance_valid(bag):
		return false
	if is_ancestor_of(bag):
		return true
	if _cargo_zone != null and _cargo_zone.overlaps_body(bag):
		return true
	var local_pos: Vector3 = to_local(bag.global_position)
	var half_z: float = (_base_deck_z + float(_bay_count - 1) * BAY_LENGTH) * 0.5 + 0.25
	return absf(local_pos.x) <= 0.65 and absf(local_pos.z) <= half_z and local_pos.y >= -0.05 and local_pos.y <= containment_top_y + 0.9


## Begins pushing the cart with the given player and stabilizes cargo inside the bed.
func start_push(pusher: CharacterBody3D) -> bool:
	if pusher == null or is_pushed():
		return false
	_pusher = pusher
	_pusher.add_collision_exception_with(self)
	add_collision_exception_with(_pusher)
	_capture_cargo_for_push()
	if _latch_audio != null:
		_latch_audio.play()
	push_state_changed.emit(true)
	return true


## Releases the cart and restores normal physics on stabilized cargo.
func stop_push() -> void:
	var was_pushed: bool = _pusher != null
	if is_instance_valid(_pusher):
		_pusher.remove_collision_exception_with(self)
		remove_collision_exception_with(_pusher)
	_pusher = null
	velocity.x = 0.0
	velocity.z = 0.0
	_release_pinned_cargo()
	if was_pushed:
		if _latch_audio != null:
			_latch_audio.play()
		push_state_changed.emit(false)


## Context prompt when empty-handed and aiming at the cart.
func get_cart_prompt() -> String:
	return "E  ·  Push"


func _capture_cargo_for_push() -> void:
	_release_pinned_cargo()
	if _cargo_zone == null or _cargo_anchor == null:
		return
	for body: Node3D in _cargo_zone.get_overlapping_bodies():
		var rb: RigidBody3D = body as RigidBody3D
		if rb == null or rb == self or rb.is_queued_for_deletion():
			continue
		if not (rb is BaggageBase or rb.is_in_group(&"find_item")):
			continue
		if rb.get_collision_layer_value(PILE_DECOR_LAYER):
			continue
		if rb.has_method(&"can_pick_up") and not bool(rb.call(&"can_pick_up")):
			continue
		var local_pos: Vector3 = to_local(rb.global_position)
		if local_pos.y > containment_top_y:
			continue
		_pinned_cargo.append({
			"body": rb,
			"parent": rb.get_parent(),
			"frozen": rb.freeze,
			"freeze_mode": rb.freeze_mode,
		})
		rb.linear_velocity = Vector3.ZERO
		rb.angular_velocity = Vector3.ZERO
		rb.freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
		rb.freeze = true
		rb.reparent(_cargo_anchor, true)


func _release_pinned_cargo() -> void:
	var fallback_parent: Node = get_tree().current_scene if is_inside_tree() else get_parent()
	for entry: Dictionary in _pinned_cargo:
		var rb: RigidBody3D = entry.get("body") as RigidBody3D
		if not is_instance_valid(rb) or rb.is_queued_for_deletion():
			continue
		var orig_parent: Node = entry.get("parent") as Node
		var target_parent: Node = orig_parent if (is_instance_valid(orig_parent) and orig_parent.is_inside_tree()) else fallback_parent
		if target_parent != null and rb.get_parent() != target_parent:
			rb.reparent(target_parent, true)
		rb.freeze_mode = entry.get("freeze_mode", RigidBody3D.FREEZE_MODE_STATIC)
		rb.freeze = bool(entry.get("frozen", false))
		rb.sleeping = false
	_pinned_cargo.clear()
