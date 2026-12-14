class_name LuggageCart
extends CharacterBody3D

## Interactive flatbed luggage pushcart for hauling multiple bags between the aircraft and hangar.

signal cargo_changed(count: int, capacity: int)
signal push_state_changed(pushing: bool)

const DECK_TOP_Y: float = 0.23

@export var display_name: String = "Luggage Cart"

@export_group("Push")
## Horizontal distance kept between the player and the cart center while pushing.
@export_range(0.8, 1.8, 0.05, "suffix:m") var push_distance: float = 1.15
## Maximum horizontal distance before the cart automatically detaches if snagged.
@export_range(1.5, 3.5, 0.1, "suffix:m") var max_tether_distance: float = 2.4
## Responsiveness of the cart following the player's facing direction.
@export_range(4.0, 24.0, 0.5) var follow_sharpness: float = 14.0
## Maximum horizontal follow speed.
@export_range(2.0, 14.0, 0.5, "suffix:m/s") var max_follow_speed: float = 9.0

@export_group("Cargo")
## Deck and upper-tier cargo slot markers in load order.
@export var slots: Array[Marker3D] = []

@export_group("Audio")
@export var load_audio: AudioStreamPlayer3D
@export var latch_audio: AudioStreamPlayer3D

var _slot_bags: Array[BaggageBase] = []
var _pusher: CharacterBody3D


func _ready() -> void:
	if slots.is_empty():
		var slots_node: Node = get_node_or_null("%Slots")
		if slots_node != null:
			for child: Node in slots_node.get_children():
				if child is Marker3D:
					slots.append(child as Marker3D)
	_slot_bags.resize(slots.size())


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


func _update_pushed_motion(delta: float) -> void:
	var forward: Vector3 = -_pusher.global_basis.z
	forward.y = 0.0
	if forward.length_squared() < 0.0001:
		forward = -global_basis.z
	forward = forward.normalized()

	var target_yaw: float = atan2(-forward.x, -forward.z)
	rotation.y = lerp_angle(rotation.y, target_yaw, clampf(follow_sharpness * delta, 0.0, 1.0))

	var desired_xz: Vector3 = _pusher.global_position + forward * push_distance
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

	var dist_xz: float = Vector2(global_position.x - _pusher.global_position.x, global_position.z - _pusher.global_position.z).length()
	if dist_xz > max_tether_distance:
		stop_push()


## Returns whether the cart is currently being pushed by a player.
func is_pushed() -> bool:
	return is_instance_valid(_pusher)


## Begins pushing the cart with the given player.
func start_push(pusher: CharacterBody3D) -> bool:
	if pusher == null or is_pushed():
		return false
	_pusher = pusher
	_pusher.add_collision_exception_with(self)
	add_collision_exception_with(_pusher)
	if latch_audio != null:
		latch_audio.play()
	push_state_changed.emit(true)
	return true


## Releases the cart where it stands.
func stop_push() -> void:
	var was_pushed: bool = _pusher != null
	if is_instance_valid(_pusher):
		_pusher.remove_collision_exception_with(self)
		remove_collision_exception_with(_pusher)
	_pusher = null
	velocity.x = 0.0
	velocity.z = 0.0
	if was_pushed:
		if latch_audio != null:
			latch_audio.play()
		push_state_changed.emit(false)


## Returns the number of bags currently loaded on the cart.
func get_bag_count() -> int:
	var count: int = 0
	for i: int in range(_slot_bags.size()):
		if is_instance_valid(_slot_bags[i]) and _slot_bags[i].get_parent() == slots[i]:
			count += 1
		else:
			_slot_bags[i] = null
	return count


## Returns the total cargo slot capacity.
func get_capacity() -> int:
	return slots.size()


## Returns whether the cart has room for another bag.
func is_full() -> bool:
	return get_bag_count() >= slots.size()


## Returns whether the candidate item can be loaded onto this cart.
func can_accept_bag(candidate: RigidBody3D) -> bool:
	var bag: BaggageBase = candidate as BaggageBase
	return bag != null and bag.can_pick_up() and not is_full()


## Docks a bag onto the first available cart slot.
func load_bag(candidate: RigidBody3D) -> bool:
	if not can_accept_bag(candidate):
		return false
	var slot_idx: int = _first_free_slot()
	if slot_idx < 0:
		return false

	var bag: BaggageBase = candidate as BaggageBase
	var original_home: Node = bag.get("_home") as Node
	if original_home == null:
		original_home = get_tree().current_scene

	var slot: Marker3D = slots[slot_idx]
	_update_upper_slot_height(slot_idx)

	var slot_basis: Basis = slot.global_basis
	if _bag_needs_crosswise_rotation(bag):
		slot_basis = slot_basis.rotated(slot_basis.y, PI * 0.5)
	var pose := Transform3D(slot_basis, slot.global_position)

	bag.call("_set_down", pose, true)
	bag.collision_layer = 2
	bag.collision_mask = 0
	bag.reparent(slot, true)
	bag.set("_home", original_home)

	_slot_bags[slot_idx] = bag
	if not bag.picked_up.is_connected(_on_slot_bag_picked_up):
		bag.picked_up.connect(_on_slot_bag_picked_up.bind(slot_idx), CONNECT_ONE_SHOT)

	if load_audio != null:
		load_audio.play()
	cargo_changed.emit(get_bag_count(), get_capacity())
	return true


## Context prompt when empty-handed and aiming at the cart.
func get_cart_prompt() -> String:
	var count: int = get_bag_count()
	if count > 0:
		return "E  ·  Push Cart (%d/%d)" % [count, get_capacity()]
	return "E  ·  Push Cart"


## Context prompt when carrying a bag and aiming at the cart.
func get_load_prompt() -> String:
	var count: int = get_bag_count()
	var cap: int = get_capacity()
	if count >= cap:
		return "Cart Full (%d/%d)" % [count, cap]
	return "E  ·  Load onto Cart (%d/%d)" % [count, cap]


func _first_free_slot() -> int:
	for i: int in range(_slot_bags.size()):
		var bag: BaggageBase = _slot_bags[i]
		if not is_instance_valid(bag) or bag.get_parent() != slots[i]:
			_slot_bags[i] = null
			return i
	return -1


func _update_upper_slot_height(slot_idx: int) -> void:
	if slot_idx < 2 or slot_idx >= slots.size():
		return
	var base_idx: int = slot_idx - 2
	var base_bag: BaggageBase = _slot_bags[base_idx]
	var stack_y: float = DECK_TOP_Y + 0.28
	if is_instance_valid(base_bag):
		stack_y = DECK_TOP_Y + _get_bag_height(base_bag)
	slots[slot_idx].position.y = stack_y


func _get_bag_height(bag: BaggageBase) -> float:
	if bag.collision != null and bag.collision.shape is BoxShape3D:
		return (bag.collision.shape as BoxShape3D).size.y
	return 0.28


func _bag_needs_crosswise_rotation(bag: BaggageBase) -> bool:
	if bag.collision != null and bag.collision.shape is BoxShape3D:
		return (bag.collision.shape as BoxShape3D).size.z > 0.55
	return false


func _on_slot_bag_picked_up(slot_idx: int) -> void:
	if slot_idx >= 0 and slot_idx < _slot_bags.size():
		_slot_bags[slot_idx] = null
	cargo_changed.emit(get_bag_count(), get_capacity())
