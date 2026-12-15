class_name InteractionQueries
extends RefCounted

## Pure raycast and scene-tree lookup helpers used by player interaction.

const FindItem = preload("res://scenes/items/find_item.gd")
const BaggageCompartment = preload("res://scripts/baggage/baggage_compartment.gd")


static func find_ancestor(start: Node, predicate: Callable, stop_at_luggage: bool = false) -> Node:
	var node: Node = start
	while node != null:
		if stop_at_luggage and node.is_in_group("luggage"):
			break
		if predicate.call(node):
			return node
		node = node.get_parent()
	return null


static func aimed_door(collider: Object) -> Node3D:
	var node: Node = collider as Node
	if node == null or not node.is_in_group("door_leaf"):
		return null
	var door: Node3D = find_ancestor(node, func(n: Node) -> bool: return n.is_in_group("door") and n.has_method("toggle_door")) as Node3D
	if door != null and door.has_method("is_door_available") and not door.call("is_door_available"):
		return null
	return door


static func aimed_shelf(collider: Object) -> Node:
	return find_ancestor(collider as Node, func(n: Node) -> bool: return n.is_in_group("display_shelf") or n.has_method("can_accept_item"))


static func docked_ancestor(area: Area3D) -> RigidBody3D:
	return find_ancestor(area, func(n: Node) -> bool: return n.is_in_group("luggage") and is_instance_valid(n.get("inspection_view"))) as RigidBody3D


static func aimed_find_item(body_ray: RayCast3D, lock_ray: RayCast3D) -> FindItem:
	var is_find := func(n: Node) -> bool: return n is FindItem
	if lock_ray != null:
		var found: FindItem = find_ancestor(lock_ray.get_collider() as Area3D, is_find) as FindItem
		if found != null:
			return found
	return find_ancestor(body_ray.get_collider() as Node, is_find) as FindItem


static func find_compartment_at(tree: SceneTree, target: RigidBody3D, point: Vector3) -> BaggageCompartment:
	if target != null and target.has_method("is_point_inside_compartment"):
		if target.call("is_point_inside_compartment", point):
			return target.call("get_compartment") as BaggageCompartment
	for node: Node in tree.get_nodes_in_group("luggage"):
		if node.has_method("is_point_inside_compartment"):
			if node.call("is_point_inside_compartment", point):
				return node.call("get_compartment") as BaggageCompartment
	return null


static func resolve_lock(area: Area3D) -> BaggageLock:
	if area == null:
		return null
	if area.owner is BaggageLock:
		return area.owner as BaggageLock
	return find_ancestor(area.get_parent(), func(n: Node) -> bool: return n is BaggageLock, true) as BaggageLock


static func resolve_opening(area: Area3D) -> BaggageOpening:
	if area == null:
		return null
	if area.owner is BaggageOpening:
		return area.owner as BaggageOpening
	return find_ancestor(area.get_parent(), func(n: Node) -> bool: return n is BaggageOpening, true) as BaggageOpening


static func aimed_baggage_area(body_ray: RayCast3D, lock_ray: RayCast3D, target: RigidBody3D, inspecting_item: RigidBody3D) -> Area3D:
	if lock_ray == null:
		return null
	var area: Area3D = lock_ray.get_collider() as Area3D
	if area == null:
		return null
	if is_instance_valid(inspecting_item) and not inspecting_item.is_ancestor_of(area):
		return null
	var lock: BaggageLock = resolve_lock(area)
	var opening: BaggageOpening = resolve_opening(area)
	if not ((lock != null and lock.can_operate(area)) or (opening != null and opening.can_grab_lid(area))):
		return null
	if body_ray.is_colliding() and (target == null or not target.is_ancestor_of(area)):
		var occluder: Object = body_ray.get_collider()
		var is_bench_opener: bool = occluder is AutomationStation and (occluder as AutomationStation).product_id == &"opener"
		if not is_bench_opener:
			var ray_origin: Vector3 = body_ray.global_position
			if ray_origin.distance_squared_to(body_ray.get_collision_point()) < ray_origin.distance_squared_to(lock_ray.get_collision_point()):
				return null
	return area


static func is_frozen_luggage(body: Object) -> bool:
	var rigid: RigidBody3D = body as RigidBody3D
	if rigid == null or not rigid.freeze or rigid.is_in_group("intake_bin"):
		return false
	return not is_instance_valid(rigid.get("inspection_view"))


static func is_aiming_at_impact_floor(body_ray: RayCast3D) -> bool:
	if not body_ray.is_colliding():
		return false
	var collider: CollisionObject3D = body_ray.get_collider() as CollisionObject3D
	if collider == null:
		return false
	var owner_id: int = collider.shape_find_owner(body_ray.get_collider_shape())
	var surface: Node = collider.shape_owner_get_owner(owner_id) as Node
	return surface != null and surface.is_in_group(&"throw_impact_floor")


static func format_find_title(find_item: FindItem) -> String:
	return find_item.get_header_badge() + "\n" + find_item.display_name


static func format_find_action(find_item: FindItem, prompt: String) -> String:
	var desc: String = find_item.get_description()
	return (desc + "\n\n" if not desc.is_empty() else "") + prompt
