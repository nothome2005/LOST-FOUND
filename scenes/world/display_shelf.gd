class_name DisplayShelf
extends StaticBody3D

## Interactive display cabinet for exhibiting items retrieved from lost luggage.

signal item_placed(item: RigidBody3D, slot: Marker3D)
signal item_removed(item: RigidBody3D, slot: Marker3D)

@export_group("Slots")
## Container holding Marker3D exhibit slot nodes.
@export var slots_container: Node3D
## Container where placed items are parented.
@export var placed_items_container: Node3D

@export_group("Exhibition")
## Target scale multiplier for items exhibited on the shelf.
@export_range(1.0, 3.0, 0.05) var exhibit_scale: float = 1.85
## Maximum exhibit footprint (width, height, depth) per shelf slot in meters.
@export var max_slot_fit: Vector3 = Vector3(0.36, 0.42, 0.34)

@onready var _slots_root: Node3D = %Slots if has_node("%Slots") else slots_container
@onready var _items_root: Node3D = %PlacedItems if has_node("%PlacedItems") else placed_items_container

## Map from slot Marker3D to occupant RigidBody3D (or null if free)
var _occupants: Dictionary = {}
var _slots: Array[Marker3D] = []


func _ready() -> void:
	add_to_group("display_shelf")
	_init_slots()


func _init_slots() -> void:
	_slots.clear()
	_occupants.clear()
	var container: Node = _slots_root if is_instance_valid(_slots_root) else self
	for child in container.get_children():
		if child is Marker3D:
			_slots.append(child)
			_occupants[child] = null


func _clean_occupants() -> void:
	for slot: Marker3D in _slots:
		if _occupants.has(slot) and not is_instance_valid(_occupants[slot]):
			_occupants[slot] = null


## Returns whether this shelf can accept the candidate item.
func can_accept_item(candidate: RigidBody3D) -> bool:
	return is_instance_valid(candidate) and candidate.is_in_group("find_item") and has_free_slot()


## Returns true if at least one exhibit slot is empty.
func has_free_slot() -> bool:
	_clean_occupants()
	for slot: Marker3D in _slots:
		if not is_instance_valid(_occupants.get(slot)):
			return true
	return false


## Returns count of unoccupied exhibit slots.
func get_free_slots_count() -> int:
	_clean_occupants()
	var count: int = 0
	for slot: Marker3D in _slots:
		if not is_instance_valid(_occupants.get(slot)):
			count += 1
	return count


## Finds the best placement transform for an item given the world hit point.
func get_placement_for(candidate: RigidBody3D, hit_point: Vector3) -> Transform3D:
	var slot: Marker3D = get_closest_free_slot(hit_point)
	if slot != null:
		return _compute_slot_pose(candidate, slot)
	return Transform3D(global_transform.basis, hit_point)


func _get_exhibit_scale(candidate: RigidBody3D, local_basis: Basis) -> float:
	if not (candidate is FindItem):
		return 1.0
	var item: FindItem = candidate as FindItem
	var full_size: Vector3 = item.get_half_extents_in_basis(local_basis) * 2.0
	var scale_factor: float = exhibit_scale
	if full_size.x > 0.001:
		scale_factor = minf(scale_factor, max_slot_fit.x / full_size.x)
	if full_size.y > 0.001:
		scale_factor = minf(scale_factor, max_slot_fit.y / full_size.y)
	if full_size.z > 0.001:
		scale_factor = minf(scale_factor, max_slot_fit.z / full_size.z)
	return maxf(1.0, scale_factor)


func _compute_slot_pose(candidate: RigidBody3D, slot: Marker3D) -> Transform3D:
	var target_basis: Basis = slot.global_transform.basis
	if candidate is FindItem:
		var item: FindItem = candidate as FindItem
		if item.item_data != null and item.item_data.shelf_rotation_deg != Vector3.ZERO:
			var r: Vector3 = item.item_data.shelf_rotation_deg
			target_basis = target_basis * Basis.from_euler(Vector3(deg_to_rad(r.x), deg_to_rad(r.y), deg_to_rad(r.z)))
		var local_basis: Basis = slot.global_transform.basis.inverse() * target_basis
		var item_scale: float = _get_exhibit_scale(candidate, local_basis)
		var bottom_extents: float = item.get_bottom_offset_in_basis(local_basis)
		var local_pivot: Vector3 = local_basis * item.get_carry_pivot_offset()
		var y_offset: float = (bottom_extents - local_pivot.y) * item_scale
		return Transform3D(target_basis, slot.global_position + slot.global_transform.basis.y * y_offset)
	return slot.global_transform


## Finds the unoccupied slot closest in world space to target_pos.
func get_closest_free_slot(target_pos: Vector3) -> Marker3D:
	_clean_occupants()
	var best_slot: Marker3D = null
	var best_dist_sq: float = INF
	for slot: Marker3D in _slots:
		if is_instance_valid(_occupants.get(slot)):
			continue
		var dist_sq: float = target_pos.distance_squared_to(slot.global_position)
		if dist_sq < best_dist_sq:
			best_dist_sq = dist_sq
			best_slot = slot
	return best_slot


## Places the candidate item onto the shelf at the given transform (or best slot).
func place_item(candidate: RigidBody3D, at: Transform3D = Transform3D.IDENTITY) -> bool:
	if not (is_instance_valid(candidate) and candidate.is_in_group("find_item")):
		return false
	
	_clean_occupants()
	var slot: Marker3D = null
	if at != Transform3D.IDENTITY:
		slot = _find_slot_by_transform(at)
	if slot == null:
		slot = get_closest_free_slot(at.origin if at != Transform3D.IDENTITY else global_position)
	if slot == null:
		return false
	
	_occupants[slot] = candidate
	
	# Release slot when picked up
	if candidate.has_signal("picked_up"):
		candidate.picked_up.connect(_on_occupant_picked_up.bind(slot, candidate), CONNECT_ONE_SHOT)
	
	# Place the item using its native placement method
	var slot_pose: Transform3D = _compute_slot_pose(candidate, slot)
	var local_basis: Basis = slot.global_transform.basis.inverse() * slot_pose.basis
	var item_scale: float = _get_exhibit_scale(candidate, local_basis)
	candidate.place(slot_pose)
	
	# Reparent to PlacedItems container to keep hierarchy clean
	var target_parent: Node = _items_root if is_instance_valid(_items_root) else self
	if candidate.get_parent() != target_parent:
		candidate.reparent(target_parent)
	candidate.scale = Vector3.ONE * item_scale
	var economy: DirectiveEconomy = get_node_or_null("/root/Directives") as DirectiveEconomy
	if economy != null:
		economy.unregister_extracted_find(candidate)
	
	item_placed.emit(candidate, slot)
	return true


func _on_occupant_picked_up(slot: Marker3D, candidate: RigidBody3D) -> void:
	if is_instance_valid(candidate):
		candidate.scale = Vector3.ONE
	if _occupants.get(slot) == candidate:
		_occupants[slot] = null
		item_removed.emit(candidate, slot)


func _find_slot_by_transform(trans: Transform3D) -> Marker3D:
	for slot: Marker3D in _slots:
		if slot.global_position.distance_squared_to(trans.origin) < 0.0004:
			if not is_instance_valid(_occupants.get(slot)):
				return slot
	return null


## Returns all currently placed items on the shelf.
func get_placed_items() -> Array[RigidBody3D]:
	_clean_occupants()
	var items: Array[RigidBody3D] = []
	for slot: Marker3D in _slots:
		var occ: RigidBody3D = _occupants.get(slot)
		if is_instance_valid(occ) and not items.has(occ):
			items.append(occ)
	return items


## Returns the item in a specific slot, or null if vacant.
func get_item_in_slot(slot: Marker3D) -> RigidBody3D:
	return _occupants.get(slot)
