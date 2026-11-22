extends FindItem

## Inner dimensions of the floor, excluding the walls and rolled lip.
@export var floor_size: Vector2 = Vector2(0.432, 0.282)
## Height of the molded floor above the model origin.
@export var floor_height: float = 0.028
## Loose finds stay with the bin when it is lifted out of the socket.
@onready var contents: Node3D = %Contents
@onready var interior_zone: Area3D = get_node_or_null("%InteriorZone") as Area3D

func _ready() -> void:
	display_name = "Контейнер для сдачи"

## The bin has no catalogue price or rarity.
func get_header_badge() -> String:
	return "СОРТИРОВКА"

## The container rests level and is moved by its grips.
func get_carry_pivot_offset() -> Vector3:
	return Vector3(0, 0.10, 0)

## Clearance from the held pivot to the longer side of the bin.
func get_carry_half_depth() -> float:
	return 0.24

## Suppresses carried finds' hitboxes until the bin is resting again.
func pick_up(anchor: Node3D) -> void:
	capture_contained_items()
	super.pick_up(anchor)
	_set_contents_pickable(false)

## Rests level so the contents remain inside the container.
func place(at: Transform3D) -> void:
	super.place(at)
	_set_contents_pickable(true)

## Drops the bin upright with the same physical contents when released away from the bench.
func throw(velocity: Vector3, spin: Vector3) -> void:
	super.throw(Vector3(velocity.x, minf(0.0, velocity.y), velocity.z) * 0.35, Vector3(0, spin.y, 0))
	global_basis = Basis(Vector3.UP, global_rotation.y)
	_set_contents_pickable(true)

## A bin set down away from its socket belongs to the world until it is docked again.
func _get_world_parent() -> Node:
	return get_tree().current_scene

## Gathers any loose finds that settled into the bin via gravity and reparents them to contents.
func capture_contained_items() -> void:
	if interior_zone != null:
		for body: Node in interior_zone.get_overlapping_bodies():
			if body is FindItem and body != self and body.get_parent() != contents:
				var item: FindItem = body as FindItem
				item.freeze = true
				item.reparent(contents, true)
	for item_node: Node in get_tree().get_nodes_in_group("find_item"):
		if item_node is FindItem and item_node != self and item_node.get_parent() != contents:
			var candidate: FindItem = item_node as FindItem
			if is_over_bin(candidate.global_position):
				candidate.freeze = true
				candidate.reparent(contents, true)

func _set_contents_pickable(enabled: bool) -> void:
	for child: Node in contents.get_children():
		if child is FindItem:
			var item: FindItem = child as FindItem
			item.collision_layer = 2 if enabled else 0
			if item.grip_area != null:
				item.grip_area.collision_layer = 8 if enabled else 0

## Checks whether a world-space point is directly above or within the bin cavity opening.
func is_over_bin(point: Vector3) -> bool:
	var local: Vector3 = to_local(point)
	return absf(local.x) <= (floor_size.x * 0.5 + 0.035) \
		and absf(local.z) <= (floor_size.y * 0.5 + 0.035) \
		and local.y >= (floor_height - 0.02) and local.y <= 0.65

## Resolves a position on the actual bottom while keeping the find clear of the walls.
func get_find_drop(candidate: FindItem, point: Vector3, basis_override: Variant = null) -> Dictionary:
	if candidate == self or collision_layer == 0:
		return {}
	var basis: Basis = candidate.global_basis if basis_override == null else basis_override
	var local_point: Vector3 = to_local(point)
	var local_basis: Basis = global_basis.inverse() * basis
	var extents: Vector3 = candidate.get_half_extents_in_basis(local_basis)
	var limit: Vector2 = floor_size * 0.5 - Vector2(extents.x, extents.z) - Vector2(0.004, 0.004)
	if limit.x < 0.0 or limit.y < 0.0:
		return {}
	if absf(local_point.x) > floor_size.x * 0.5 or absf(local_point.z) > floor_size.y * 0.5:
		return {}
	var center: Vector3 = Vector3(
		clampf(local_point.x, -limit.x, limit.x),
		floor_height + extents.y + 0.002,
		clampf(local_point.z, -limit.y, limit.y)
	)
	var pose: Transform3D = Transform3D(basis, to_global(center) - basis * candidate.get_carry_pivot_offset())
	if not candidate.is_surface_pose_clear(pose):
		return {}
	return {"parent": contents, "pose": pose}
