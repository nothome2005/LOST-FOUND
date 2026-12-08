extends StaticBody3D

## Resting pose used for docking and opening a case.
@export var slot: Marker3D
## Camera pose from which the player works on the docked case.
@export var inspection_view: Marker3D
## Resting pose for the removable intake bin.
@export var bin_dock: Marker3D
## The workbench's bin can be carried, set down elsewhere and returned here.
@export var intake_bin: FindItem
## Tops of the insulated work areas, including the individual organizer cells.
@export var staging_surfaces: Array[CollisionShape3D]
## Bottom of the recess, used as the placement target for a carried bin.
@export var bin_cradle: CollisionShape3D
## Pneumatic sorting tubes mounted on the right side of the workbench.
@export var sorting_tubes: Array[SortingTube]

## Current occupant. Its pickup signal frees the slot.
var item: RigidBody3D

func _ready() -> void:
	var valid_tubes: Array[SortingTube] = []
	for tube: SortingTube in sorting_tubes:
		if is_instance_valid(tube):
			valid_tubes.append(tube)
	if valid_tubes.is_empty():
		for child: Node in get_children():
			if child is SortingTube:
				valid_tubes.append(child as SortingTube)
	sorting_tubes = valid_tubes

## Returns whether the workbench can dock the candidate.
func can_accept(candidate: RigidBody3D) -> bool:
	return not is_instance_valid(item) and candidate.can_place(slot.global_transform)

## Occupies the slot until the case is picked up. A lightweight pile bag is
## replaced by the full interactive scene, which becomes the new occupant.
func place_item(candidate: RigidBody3D) -> bool:
	if not can_accept(candidate):
		return false
	var docked: RigidBody3D = candidate
	if candidate.has_method("prepare_live"):
		var live: RigidBody3D = candidate.call("prepare_live") as RigidBody3D
		if live == null:
			return false
		docked = live
	item = docked
	item.picked_up.connect(_on_item_picked_up, CONNECT_ONE_SHOT)
	item.dock(slot, inspection_view)
	if docked != candidate:
		candidate.queue_free()
	return true

## An empty recess only accepts its own bin.
func can_dock_bin(candidate: RigidBody3D, point: Vector3) -> bool:
	return is_instance_valid(intake_bin) and candidate == intake_bin and candidate.get_parent() != bin_dock \
		and _surface_contains(bin_cradle, point)

## Restores the bin's exact seated pose without replacing any finds.
func dock_bin(candidate: RigidBody3D) -> bool:
	if not can_dock_bin(candidate, bin_dock.global_position):
		return false
	intake_bin.place(bin_dock.global_transform)
	intake_bin.reparent(bin_dock)
	return true

## Returns the sorting tube whose mouth covers the given world point, if any.
func get_sorting_tube_at(point: Vector3) -> SortingTube:
	for tube: SortingTube in sorting_tubes:
		if is_instance_valid(tube) and tube.is_over_tube(point):
			return tube
	return null


## Returns the prohibited (red) sorting tube for automated confiscator arm delivery.
func get_red_sorting_tube() -> SortingTube:
	for tube: SortingTube in sorting_tubes:
		if is_instance_valid(tube) and tube.mode == SortingTube.TubeMode.PROHIBITED:
			return tube
	return null


## Resolves the surface beneath the aimed point and accounts for the find's footprint.
func get_find_drop(candidate: FindItem, point: Vector3, basis_override: Variant = null) -> Dictionary:
	if candidate.is_in_group("intake_bin"):
		return {}
	if get_sorting_tube_at(point) != null:
		return {}
	if _surface_contains(bin_cradle, point):
		if is_instance_valid(intake_bin) and intake_bin.get_parent() == bin_dock:
			return intake_bin.call("get_find_drop", candidate, point, basis_override)
		return {}
	var basis: Basis = candidate.global_basis if basis_override == null else basis_override
	for surface: CollisionShape3D in staging_surfaces:
		if not _surface_contains(surface, point):
			continue
		var box: BoxShape3D = surface.shape as BoxShape3D
		var local_point: Vector3 = surface.to_local(point)
		var extents: Vector3 = candidate.get_half_extents_in_basis(surface.global_basis.inverse() * basis)
		var limit: Vector3 = box.size * 0.5 - extents
		if limit.x < 0.0 or limit.z < 0.0:
			return {}
		var center: Vector3 = Vector3(
			clampf(local_point.x, -limit.x, limit.x),
			box.size.y * 0.5 + extents.y + 0.002,
			clampf(local_point.z, -limit.z, limit.z)
		)
		var pose: Transform3D = Transform3D(basis, surface.to_global(center) - basis * candidate.get_carry_pivot_offset())
		if candidate.is_surface_pose_clear(pose):
			return {"parent": self, "pose": pose}
		return {}
	return {}

func _surface_contains(surface: CollisionShape3D, point: Vector3) -> bool:
	var local_point: Vector3 = surface.to_local(point)
	var box: BoxShape3D = surface.shape as BoxShape3D
	return absf(local_point.x) <= box.size.x * 0.5 and absf(local_point.z) <= box.size.z * 0.5

func _on_item_picked_up() -> void:
	item = null


## Exposes remote summoning of staged conveyor/review cases when the workbench slot is free.
func is_door_available() -> bool:
	if is_instance_valid(item):
		return false
	var op: Node = get_tree().get_first_node_in_group(&"sorting_operation")
	return op != null and op.has_method("has_workbench_summon_bag") and bool(op.call("has_workbench_summon_bag"))


func get_door_name() -> String:
	return "Workbench  ·  Line Summon"


func get_door_prompt() -> String:
	var op: Node = get_tree().get_first_node_in_group(&"sorting_operation")
	if op != null and op.has_method("get_workbench_summon_prompt"):
		return String(op.call("get_workbench_summon_prompt"))
	return "E  ·  Summon next bag"


func toggle_door() -> void:
	if not is_door_available():
		return
	var op: Node = get_tree().get_first_node_in_group(&"sorting_operation")
	if op != null and op.has_method("summon_next_bag_to_workbench"):
		op.call("summon_next_bag_to_workbench")
