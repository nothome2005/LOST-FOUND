class_name InteractionPlacement
extends Node

## Evaluates and executes placement of held luggage, finds, and intake bins onto world surfaces.

const FindItem = preload("res://scenes/items/find_item.gd")
const BaggageCompartment = preload("res://scripts/baggage/baggage_compartment.gd")
const CarryComponent = preload("res://scenes/player/carry_component.gd")

var workbench: StaticBody3D
var bin_workbench: StaticBody3D
var find_drop_parent: Node3D
var shelf: Node
var sorting_tube: Node
var cart: Node
var placement: Transform3D
var can_place: bool = false
var drop_gravity: bool = false


func reset() -> void:
	workbench = null
	bin_workbench = null
	find_drop_parent = null
	shelf = null
	sorting_tube = null
	cart = null
	can_place = false


func evaluate_held(ray: RayCast3D, carry_anchor: Marker3D, held_item: RigidBody3D, target: RigidBody3D, collider: Object) -> Dictionary:
	var item_name: String = held_item.display_name
	var action: String = ""
	can_place = false
	if ray.is_colliding() and not (held_item is FindItem):
		var found_cart: Node = InteractionQueries.find_ancestor(collider as Node, func(n: Node) -> bool: return n.is_in_group(&"luggage_cart"))
		if found_cart != null:
			cart = found_cart
			can_place = bool(found_cart.call(&"can_accept_bag", held_item))
	if cart == null and ray.is_colliding() and not InteractionQueries.is_frozen_luggage(collider):
		if held_item is FindItem:
			action = _evaluate_find_placement(ray, carry_anchor, held_item, target, collider)
		else:
			_evaluate_luggage_placement(ray, carry_anchor, held_item, collider)

	if held_item is FindItem:
		var find_held: FindItem = held_item as FindItem
		item_name = InteractionQueries.format_find_title(find_held)
		var bin_targeted: bool = not held_item.is_in_group("intake_bin") and (
			(find_drop_parent != null and find_drop_parent.is_in_group("intake_bin_contents"))
			or (collider != null and collider != held_item and collider.is_in_group("intake_bin"))
		)
		var drop_label: String = "RMB  ·  Drop into Container" if bin_targeted else ("RMB  ·  Drop Container" if held_item.is_in_group("intake_bin") else "RMB  ·  Drop")
		var prompt: String = (action + "   " + drop_label + "   LMB  ·  Inspect") if can_place \
			else ((action + "   " + drop_label) if shelf != null else (drop_label + "   LMB  ·  Inspect"))
		action = InteractionQueries.format_find_action(find_held, prompt)
	elif cart != null:
		action = str(cart.call(&"get_load_prompt")) + "   RMB  ·  Drop"
	elif workbench != null:
		if workbench.has_method("get_placement_prompt"):
			action = workbench.call("get_placement_prompt", held_item) + "   RMB  ·  Drop"
		else:
			action = ("E  ·  To Workbench" if can_place else "Workbench occupied") + "   RMB  ·  Drop"
	else:
		action = "E  ·  Place Down" if can_place else "RMB  ·  Drop   LMB  ·  Inspect"
	return {"item_name": item_name, "action": action, "cursor": &"pointer"}


func place_held(ray: RayCast3D, carry_component: CarryComponent, held_item: RigidBody3D, target: RigidBody3D) -> Dictionary:
	var result: Dictionary = {"placed": false, "docked_workbench": null, "exhibited_find": null}
	if not can_place or carry_component == null or held_item == null:
		return result
	var placed_in_bag: bool = false
	if held_item is FindItem and not held_item.is_in_group("intake_bin"):
		var comp: BaggageCompartment = InteractionQueries.find_compartment_at(get_tree(), target, ray.get_collision_point())
		if comp != null:
			comp.put_item_inside(held_item as FindItem)
			placed_in_bag = true
	if not placed_in_bag:
		if bin_workbench != null:
			if not bin_workbench.call("dock_bin", held_item):
				return result
		elif sorting_tube != null and held_item is FindItem:
			if not sorting_tube.call("suck_item", held_item):
				return result
		elif workbench != null and not (held_item is FindItem):
			if not workbench.place_item(held_item):
				return result
			var docked: RigidBody3D = workbench.get("item") as RigidBody3D
			if is_instance_valid(docked) and is_instance_valid(docked.get("inspection_view")):
				result["docked_workbench"] = docked
		elif cart != null and not (held_item is FindItem):
			if not cart.call(&"load_bag", held_item):
				return result
		elif shelf != null and held_item is FindItem:
			if not shelf.call("place_item", held_item, placement):
				return result
			result["exhibited_find"] = held_item as FindItem
		else:
			if drop_gravity:
				held_item.global_transform = placement
				if is_instance_valid(find_drop_parent) and held_item.get_parent() != find_drop_parent:
					held_item.reparent(find_drop_parent)
				held_item.throw(Vector3.DOWN * 0.4, Vector3.ZERO)
			else:
				held_item.place(placement)
				if is_instance_valid(find_drop_parent) and held_item.get_parent() != find_drop_parent:
					held_item.reparent(find_drop_parent)
				if not (held_item is FindItem) and InteractionQueries.is_aiming_at_impact_floor(ray):
					carry_component.spawn_floor_puff_at(ray.get_collision_point(), ray.get_collision_normal())
			drop_gravity = false
	carry_component.release_held_item()
	result["placed"] = true
	return result


func is_bin_targeted(held_item: RigidBody3D, last_focus: RigidBody3D) -> bool:
	return not held_item.is_in_group("intake_bin") and (
		(find_drop_parent != null and find_drop_parent.is_in_group("intake_bin_contents"))
		or (last_focus != null and last_focus != held_item and last_focus.is_in_group("intake_bin"))
	)


func get_target_bin(held_item: RigidBody3D, last_focus: RigidBody3D) -> Node:
	if last_focus != null and last_focus != held_item and last_focus.is_in_group("intake_bin"):
		return last_focus
	if find_drop_parent != null and not held_item.is_in_group("intake_bin"):
		return find_drop_parent.get_parent()
	return null


func get_focus_bin(ray: RayCast3D, held_item: RigidBody3D, collider: Object) -> RigidBody3D:
	if not (held_item is FindItem) or held_item.is_in_group("intake_bin"):
		return null
	if collider != null and collider.is_in_group("intake_bin"):
		return collider as RigidBody3D
	if workbench != null and is_instance_valid(workbench.get("intake_bin")):
		var wb_bin: RigidBody3D = workbench.get("intake_bin") as RigidBody3D
		if wb_bin != null and wb_bin.has_method("is_over_bin") and wb_bin.call("is_over_bin", ray.get_collision_point()):
			return wb_bin
	return null


func _evaluate_luggage_placement(ray: RayCast3D, carry_anchor: Marker3D, held_item: RigidBody3D, collider: Object) -> void:
	var is_luggage_surface: bool = collider is BaggageBase
	var normal: Vector3 = ray.get_collision_normal().normalized()
	var min_up_dot: float = 0.55 if is_luggage_surface else 0.7
	if not ((collider is StaticBody3D and collider.has_method("get_placement_prompt")) or normal.dot(Vector3.UP) > min_up_dot):
		return
	if collider is StaticBody3D and collider.has_method("can_accept"):
		workbench = collider as StaticBody3D
		can_place = workbench.can_accept(held_item)
	elif normal.dot(Vector3.UP) > min_up_dot:
		var yaw: float = carry_anchor.global_rotation.y if carry_anchor != null else 0.0
		var place_basis: Basis = Basis(Vector3.UP, yaw)
		if is_luggage_surface and normal.dot(Vector3.UP) < 0.999:
			place_basis = (Basis(Quaternion(Vector3.UP, normal)) * place_basis).orthonormalized()
		var offset: Vector3 = normal * 0.035 if is_luggage_surface else Vector3.UP * 0.035
		placement = Transform3D(place_basis, ray.get_collision_point() + offset)
		can_place = held_item.can_place(placement)
	drop_gravity = false


func _evaluate_find_placement(ray: RayCast3D, carry_anchor: Marker3D, held_item: RigidBody3D, target: RigidBody3D, collider: Object) -> String:
	var is_bin: bool = held_item.is_in_group("intake_bin")
	var col_point: Vector3 = ray.get_collision_point()
	var comp: BaggageCompartment = null if is_bin else InteractionQueries.find_compartment_at(get_tree(), target, col_point)
	var aimed_shelf: Node = null if is_bin else InteractionQueries.aimed_shelf(collider)
	var surface: Node = collider as Node
	if is_bin and surface != null and surface.has_method("can_dock_bin") and surface.call("can_dock_bin", held_item, col_point):
		bin_workbench = surface as StaticBody3D
		can_place = true
		return "E  ·  Return Container"
	if comp != null:
		can_place = true
		return "E  ·  Place in Baggage"
	if aimed_shelf != null and aimed_shelf.has_method("can_accept_item") and aimed_shelf.call("can_accept_item", held_item):
		shelf = aimed_shelf
		placement = aimed_shelf.call("get_placement_for", held_item, col_point)
		can_place = true
		return "E  ·  Place on Shelf"
	if aimed_shelf != null and aimed_shelf.has_method("has_free_slot") and not aimed_shelf.call("has_free_slot"):
		shelf = aimed_shelf
		can_place = false
		return "Shelf is full"
	if not is_bin and surface != null and surface.is_in_group("sorting_tube"):
		sorting_tube = surface
		can_place = true
		return surface.call("get_deposit_prompt")
	if not is_bin and surface != null and surface.has_method("get_sorting_tube_at") and surface.call("get_sorting_tube_at", col_point) != null:
		sorting_tube = surface.call("get_sorting_tube_at", col_point)
		can_place = true
		return sorting_tube.call("get_deposit_prompt")
	if not is_bin and surface != null and surface.has_method("get_find_drop"):
		var drop_prompt: String = _evaluate_find_drop_surface(ray, carry_anchor, held_item, surface, col_point)
		if not drop_prompt.is_empty():
			return drop_prompt
	if ray.get_collision_normal().dot(Vector3.UP) > 0.7:
		var find_item: FindItem = held_item as FindItem
		var bottom_y: float = (find_item.item_data.collision_size.y * 0.5 - find_item.item_data.collision_center.y) if find_item.item_data != null else 0.02
		var yaw: float = carry_anchor.global_rotation.y if carry_anchor != null else 0.0
		placement = Transform3D(Basis(Vector3.UP, yaw), col_point + Vector3.UP * maxf(0.005, bottom_y))
		can_place = true
		drop_gravity = false
		return "E  ·  Place Down"
	return ""


func _evaluate_find_drop_surface(ray: RayCast3D, carry_anchor: Marker3D, held_item: RigidBody3D, surface: Node, col_point: Vector3) -> String:
	var drop_point: Vector3 = col_point
	var points_down: bool = ray.get_collision_normal().dot(Vector3.UP) > 0.7
	var is_over_bin_opening: bool = false
	if surface.is_in_group("intake_bin"):
		var height: float = (surface as Node3D).global_position.y + float(surface.get("floor_height"))
		var direction: Vector3 = ray.to_global(ray.target_position) - ray.global_position
		var projected_point: Variant = Plane(Vector3.UP, height).intersects_ray(ray.global_position, direction) if direction.y < 0.0 else null
		if projected_point != null:
			drop_point = projected_point
			points_down = true
		is_over_bin_opening = true
	elif surface.has_method("can_dock_bin"):
		var dock_bin: Node = surface.get("intake_bin")
		if dock_bin != null and dock_bin.has_method("is_over_bin") and dock_bin.call("is_over_bin", drop_point):
			is_over_bin_opening = true
	if not points_down:
		return ""
	var basis: Basis = Basis(Vector3.UP, carry_anchor.global_rotation.y) if carry_anchor != null else Basis.IDENTITY
	var landing: Dictionary = surface.call("get_find_drop", held_item, drop_point, basis)
	if not landing.is_empty():
		find_drop_parent = landing["parent"]
		placement = landing["pose"]
		can_place = true
		drop_gravity = false
		return "E  ·  Place in Container" if find_drop_parent.is_in_group("intake_bin_contents") else "E  ·  Place Down"
	if is_over_bin_opening:
		var target_bin: Node = surface if surface.is_in_group("intake_bin") else surface.get("intake_bin")
		find_drop_parent = target_bin.get("contents") if target_bin != null and target_bin.get("contents") != null else target_bin
		var yaw: float = carry_anchor.global_rotation.y if carry_anchor != null else 0.0
		placement = Transform3D(Basis(Vector3.UP, yaw), drop_point + Vector3.UP * 0.10)
		can_place = true
		drop_gravity = true
		return "E  ·  Drop into Container"
	return ""
