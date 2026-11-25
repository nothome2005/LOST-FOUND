class_name CargoVolume
extends Node3D

## Volumetric dynamic cargo stack implementing the 3-Tier Dynamic Cargo Shell.
## Coordinates CargoGrid (voxels/BFS), CargoMultiMeshRenderer (GPU virtual core),
## and CargoNodePool (physics body pool & dynamic quota).

const CargoGrid = preload("res://scripts/baggage/cargo_grid.gd")
const CargoNodePool = preload("res://scripts/baggage/cargo_node_pool.gd")
const CargoMultiMeshRenderer = preload("res://scripts/baggage/cargo_multimesh.gd")

const SlotState = CargoGrid.SlotState
const SlotData = CargoGrid.SlotData

signal slot_excavated(coord: Vector3i, bag: RigidBody3D)
signal slot_promoted(coord: Vector3i, new_state: CargoGrid.SlotState)
signal volume_rebuilt(active_count: int, frozen_count: int, virtual_count: int)

@export_group("Scenes & Meshes")
## The lightweight pile bag scenes used to populate active/frozen slots.
@export var pile_scenes: Array[PackedScene] = [
	preload("res://scenes/items/spinner_suitcase_pile.tscn"),
	preload("res://scenes/items/duck_bag_pile.tscn"),
	preload("res://scenes/items/travel_duffel_pile.tscn"),
	preload("res://scenes/items/leather_trunk_pile.tscn"),
	preload("res://scenes/items/metal_case_pile.tscn"),
]
## The pile meshes corresponding to pile_scenes, used for GPU instanced rendering of virtual slots.
@export var pile_meshes: Array[Mesh] = [
	preload("res://resources/meshes/pile/spinner_suitcase_pile.res"),
	preload("res://resources/meshes/pile/duck_bag_pile.res"),
	preload("res://resources/meshes/pile/travel_duffel_pile.res"),
	preload("res://resources/meshes/pile/leather_trunk_pile.res"),
	preload("res://resources/meshes/pile/metal_case_pile.res"),
]

@export_group("Grid Dimensions")
## Number of slots in width (X), height (Y), and depth (Z).
@export var dimensions: Vector3i = Vector3i(4, 3, 5)
## Center-to-center spacing between slots in local space (X, Y, Z).
@export var slot_spacing: Vector3 = Vector3(0.58, 0.35, 0.68)
## Overall center offset of the grid relative to this node.
@export var origin_offset: Vector3 = Vector3.ZERO

@export_group("Jitter & Appearance")
## Translation jitter applied to each slot to break mechanical grid alignment.
@export var position_jitter: Vector3 = Vector3(0.025, 0.012, 0.025)
## Maximum random yaw rotation in degrees.
@export_range(0.0, 30.0, 0.5, "suffix:deg") var yaw_jitter_deg: float = 5.0
## Maximum random pitch/roll tilt in degrees.
@export_range(0.0, 10.0, 0.5, "suffix:deg") var tilt_jitter_deg: float = 2.0
## Pseudo-random seed used for deterministic volume layout. 0 = random seed.
@export var generation_seed: int = 1337

@export_group("Layer Depths")
## Number of depth layers from the excavated air that are simulated as active RigidBody3D.
@export_range(1, 3, 1) var active_front_depth: int = 1
## Number of depth layers behind active front that act as frozen support (holding the wall).
@export_range(1, 3, 1) var frozen_support_depth: int = 1

@export_group("Physics Budget & Dynamic Collapsing")
## Whether excavation causes neighbor bags (especially above) to wake up and tumble under gravity.
@export var enable_dynamic_collapse: bool = true
## Maximum number of luggage bodies in the volume that can be physically dynamic (freeze = false) at once.
@export_range(1, 32, 1) var max_dynamic_bodies: int = 8
## Maximum time (in seconds) an awakened body can stay dynamic before being forced to re-freeze.
@export_range(0.2, 5.0, 0.1, "suffix:s") var auto_freeze_timeout: float = 1.2
## Linear/angular velocity squared threshold below which a body is considered settled.
@export var settle_velocity_threshold_sq: float = 0.04

@export_group("Excavation & Dislodgement")
## Distance a bag can move from its slot origin before it is considered excavated/dislodged.
@export_range(0.2, 2.0, 0.05, "suffix:m") var dislodge_distance: float = 0.85
## Interval between checks for physically displaced bags.
@export_range(0.1, 2.0, 0.1, "suffix:s") var displacement_check_interval: float = 0.35

var grid: CargoGrid
var node_pool: CargoNodePool
var renderer: CargoMultiMeshRenderer

var _active_slots: Array[CargoGrid.SlotData] = []
var _check_timer: float = 0.0
var _is_initialized: bool = false
var _is_cleaning_up: bool = false


func _ready() -> void:
	_setup_components()
	if not _is_initialized:
		generate_volume()


func _physics_process(delta: float) -> void:
	if not _is_initialized:
		return

	if node_pool != null and node_pool.has_dynamic_entries():
		node_pool.update_dynamic_bodies(delta)

	_check_timer += delta
	if _check_timer >= displacement_check_interval:
		_check_timer = 0.0
		_check_displaced_active_bags()


func _setup_components() -> void:
	if grid == null:
		grid = CargoGrid.new()

	if node_pool == null:
		node_pool = CargoNodePool.new()
		node_pool.name = "CargoNodePool"
		add_child(node_pool)

	node_pool.max_dynamic_bodies = max_dynamic_bodies
	node_pool.auto_freeze_timeout = auto_freeze_timeout
	node_pool.settle_velocity_threshold_sq = settle_velocity_threshold_sq
	node_pool.setup(pile_scenes)

	if renderer == null:
		renderer = CargoMultiMeshRenderer.new()
		renderer.name = "CargoMultiMeshRenderer"
		add_child(renderer)

	renderer.setup(pile_meshes)


## Generates the virtual grid data and initial surface shell.
func generate_volume() -> void:
	_cleanup_existing()
	_setup_components()

	grid.generate(
		dimensions, slot_spacing, origin_offset,
		position_jitter, yaw_jitter_deg, tilt_jitter_deg,
		generation_seed, pile_scenes.size()
	)

	_is_initialized = true
	rebuild_shell()


## Computes depth from air for each slot and synchronizes physical nodes.
func rebuild_shell() -> void:
	if not _is_initialized:
		return

	grid.compute_bfs_distances()

	var active_count: int = 0
	var frozen_count: int = 0
	var virtual_count: int = 0

	for x: int in range(dimensions.x):
		for y: int in range(dimensions.y):
			for z: int in range(dimensions.z):
				var slot: CargoGrid.SlotData = grid.slots[x][y][z]
				if slot.state == CargoGrid.SlotState.EXCAVATED:
					continue

				var target_state: CargoGrid.SlotState
				if slot.dist_from_air <= active_front_depth:
					target_state = CargoGrid.SlotState.ACTIVE_FRONT
				elif slot.dist_from_air <= active_front_depth + frozen_support_depth:
					target_state = CargoGrid.SlotState.FROZEN_SUPPORT
				else:
					target_state = CargoGrid.SlotState.VIRTUAL

				_apply_slot_state(slot, target_state)

				match target_state:
					CargoGrid.SlotState.ACTIVE_FRONT:
						active_count += 1
					CargoGrid.SlotState.FROZEN_SUPPORT:
						frozen_count += 1
					CargoGrid.SlotState.VIRTUAL:
						virtual_count += 1

	renderer.update_virtual_multimeshes(grid, dimensions, slot_spacing, origin_offset)
	volume_rebuilt.emit(active_count, frozen_count, virtual_count)


## Finds an accessible bag without instantiating items from the virtual layers.
func nearest_exposed_bag(origin: Vector3) -> BaggageBase:
	var nearest: BaggageBase
	var closest: float = INF
	for slot: CargoGrid.SlotData in _active_slots:
		var bag: BaggageBase = slot.active_node as BaggageBase
		if not is_instance_valid(bag) or bag.is_queued_for_deletion() or bag.collision_layer == 0 or not bag.can_pick_up():
			continue
		if bag.inspection_view != null or bag.has_meta(&"automation_handled"):
			continue
		var distance: float = origin.distance_squared_to(bag.global_position)
		if distance < closest:
			closest = distance
			nearest = bag
	return nearest


## Evacuates a slot from the shell into a free player-held or falling object.
func excavate_slot(coord: Vector3i) -> void:
	if not is_valid_coord(coord):
		return
	var slot: CargoGrid.SlotData = grid.get_slot(coord)
	if slot.state == CargoGrid.SlotState.EXCAVATED:
		return

	var bag: RigidBody3D = slot.active_node
	# Manual pickup replaces the proxy before its deferred excavation runs.
	if not is_instance_valid(bag) or bag.is_queued_for_deletion():
		bag = null
	slot.state = CargoGrid.SlotState.EXCAVATED
	slot.active_node = null
	_active_slots.erase(slot)

	if node_pool != null:
		node_pool.remove_dynamic_entry_for(slot, bag)

	if bag != null:
		_disconnect_bag(bag)
		var active_container: Node3D = node_pool.get_active_container()
		if bag.get_parent() == active_container:
			var has_transform: bool = bag.is_inside_tree()
			var global_tr: Transform3D = bag.global_transform if has_transform else Transform3D.IDENTITY
			active_container.remove_child(bag)
			if get_parent() != null and is_inside_tree():
				get_parent().add_child(bag)
				if has_transform and bag.is_inside_tree():
					bag.global_transform = global_tr
			else:
				bag.queue_free()
				bag = null

	slot_excavated.emit(coord, bag)
	_local_promote_behind(coord)
	_trigger_proximity_collapse(coord)


func _local_promote_behind(coord: Vector3i) -> void:
	var lateral_neighbors: Array[Vector3i] = [
		Vector3i(coord.x + 1, coord.y, coord.z),
		Vector3i(coord.x - 1, coord.y, coord.z),
		Vector3i(coord.x, coord.y + 1, coord.z),
		Vector3i(coord.x, coord.y - 1, coord.z),
	]
	for ncoord: Vector3i in lateral_neighbors:
		if not is_valid_coord(ncoord):
			continue
		var nslot: CargoGrid.SlotData = grid.get_slot(ncoord)
		if nslot.state == CargoGrid.SlotState.VIRTUAL:
			renderer.remove_slot_from_multimesh(nslot)
			_apply_slot_state(nslot, CargoGrid.SlotState.ACTIVE_FRONT)
		elif nslot.state == CargoGrid.SlotState.FROZEN_SUPPORT:
			_apply_slot_state(nslot, CargoGrid.SlotState.ACTIVE_FRONT)

	var total_manifest_depth: int = active_front_depth + frozen_support_depth
	var active_assigned: int = 0
	for dz: int in range(1, total_manifest_depth + 1):
		var z_coord: Vector3i = Vector3i(coord.x, coord.y, coord.z + dz)
		if not is_valid_coord(z_coord):
			break
		var zslot: CargoGrid.SlotData = grid.get_slot(z_coord)
		if zslot.state == CargoGrid.SlotState.EXCAVATED:
			continue
		if active_assigned < active_front_depth:
			if zslot.state == CargoGrid.SlotState.VIRTUAL:
				renderer.remove_slot_from_multimesh(zslot)
			_apply_slot_state(zslot, CargoGrid.SlotState.ACTIVE_FRONT)
			active_assigned += 1
		else:
			if zslot.state == CargoGrid.SlotState.VIRTUAL:
				renderer.remove_slot_from_multimesh(zslot)
				_apply_slot_state(zslot, CargoGrid.SlotState.FROZEN_SUPPORT)
			break


func _trigger_proximity_collapse(coord: Vector3i) -> void:
	if not enable_dynamic_collapse or node_pool == null:
		return

	var candidates: Array[Vector3i] = [
		Vector3i(coord.x, coord.y + 1, coord.z),
		Vector3i(coord.x, coord.y + 2, coord.z),
		Vector3i(coord.x - 1, coord.y + 1, coord.z),
		Vector3i(coord.x + 1, coord.y + 1, coord.z),
	]

	for c: Vector3i in candidates:
		if not is_valid_coord(c):
			continue
		var s: CargoGrid.SlotData = grid.get_slot(c)
		if s.state == CargoGrid.SlotState.ACTIVE_FRONT and s.active_node != null:
			node_pool.wake_slot_body(s)


func _apply_slot_state(slot: CargoGrid.SlotData, target_state: CargoGrid.SlotState) -> void:
	if slot.state == target_state and slot.active_node != null:
		return

	var previous_state: CargoGrid.SlotState = slot.state
	slot.state = target_state

	match target_state:
		CargoGrid.SlotState.ACTIVE_FRONT:
			_ensure_slot_node(slot)
			if slot.active_node != null:
				slot.active_node.freeze = true
				slot.active_node.collision_layer = 2
				slot.active_node.collision_mask = 7
				slot.active_node.sleeping = true
			if not _active_slots.has(slot):
				_active_slots.append(slot)

		CargoGrid.SlotState.FROZEN_SUPPORT:
			if previous_state == CargoGrid.SlotState.ACTIVE_FRONT:
				_active_slots.erase(slot)
			_ensure_slot_node(slot)
			if slot.active_node != null:
				slot.active_node.freeze = true
				slot.active_node.collision_layer = 2
				slot.active_node.collision_mask = 7
				slot.active_node.linear_velocity = Vector3.ZERO
				slot.active_node.angular_velocity = Vector3.ZERO

		CargoGrid.SlotState.VIRTUAL:
			if previous_state == CargoGrid.SlotState.ACTIVE_FRONT:
				_active_slots.erase(slot)
			if slot.active_node != null and node_pool != null:
				node_pool.recycle_node(slot.scene_index, slot.active_node)
				slot.active_node = null

	if previous_state != target_state:
		slot_promoted.emit(slot.coord, target_state)


func _ensure_slot_node(slot: CargoGrid.SlotData) -> void:
	if slot.active_node != null or node_pool == null:
		return

	var node: RigidBody3D = node_pool.borrow_node(slot.scene_index)
	slot.active_node = node
	node_pool.get_active_container().add_child(node)
	node.transform = slot.local_transform
	node.visible = true

	if node.has_method("set_bag_color"):
		node.call("set_bag_color", slot.color)
	if node.has_method("set_sticker"):
		node.call("set_sticker", slot.sticker_index)
	if node.has_method("set_tag"):
		node.call("set_tag", slot.tag_index, slot.tag_mount)
	if slot.shipment_seed != 0 and "shipment_seed" in node:
		node.set("shipment_seed", slot.shipment_seed)

	_connect_bag(node, slot.coord)


func _connect_bag(bag: RigidBody3D, coord: Vector3i) -> void:
	if not bag.has_meta(&"cargo_coord"):
		bag.set_meta(&"cargo_coord", coord)
	if bag.has_signal(&"picked_up") and not bag.is_connected(&"picked_up", _on_bag_picked_up):
		bag.connect(&"picked_up", _on_bag_picked_up.bind(bag))
	if not bag.tree_exiting.is_connected(_on_bag_tree_exiting):
		bag.tree_exiting.connect(_on_bag_tree_exiting.bind(bag))


func _disconnect_bag(bag: RigidBody3D) -> void:
	if not is_instance_valid(bag):
		return
	if bag.has_meta(&"cargo_coord"):
		bag.remove_meta(&"cargo_coord")
	if bag.has_signal(&"picked_up") and bag.is_connected(&"picked_up", _on_bag_picked_up):
		bag.disconnect(&"picked_up", _on_bag_picked_up)
	if bag.tree_exiting.is_connected(_on_bag_tree_exiting):
		bag.tree_exiting.disconnect(_on_bag_tree_exiting)


func _on_bag_picked_up(bag: RigidBody3D) -> void:
	if bag.has_meta(&"cargo_coord"):
		var coord: Vector3i = bag.get_meta(&"cargo_coord")
		excavate_slot(coord)


func _on_bag_tree_exiting(bag: RigidBody3D) -> void:
	if _is_cleaning_up:
		return
	if bag.has_meta(&"cargo_coord"):
		var coord: Vector3i = bag.get_meta(&"cargo_coord")
		if is_valid_coord(coord):
			var slot: CargoGrid.SlotData = grid.get_slot(coord)
			if slot != null and slot.active_node == bag:
				excavate_slot.call_deferred(coord)


func _check_displaced_active_bags() -> void:
	var threshold_sq: float = dislodge_distance * dislodge_distance
	for i: int in range(_active_slots.size() - 1, -1, -1):
		if i >= _active_slots.size():
			continue
		var slot: CargoGrid.SlotData = _active_slots[i]
		if slot.state != CargoGrid.SlotState.ACTIVE_FRONT or slot.active_node == null:
			continue
		var origin: Vector3 = slot.local_transform.origin
		var current_pos: Vector3 = slot.active_node.transform.origin
		if origin.distance_squared_to(current_pos) > threshold_sq:
			excavate_slot(slot.coord)


func is_valid_coord(coord: Vector3i) -> bool:
	return grid != null and grid.is_valid_coord(coord)


func get_slot(coord: Vector3i) -> CargoGrid.SlotData:
	return grid.get_slot(coord) if grid != null else null


func get_manifested_node_count() -> int:
	return node_pool.get_manifested_node_count() if node_pool != null else 0


func get_dynamic_body_count() -> int:
	return node_pool.get_dynamic_body_count() if node_pool != null else 0


func get_total_slot_count() -> int:
	return dimensions.x * dimensions.y * dimensions.z


func get_virtual_slot_count() -> int:
	return renderer.get_virtual_slot_count() if renderer != null else 0


func get_multimesh_instances() -> Array[MultiMeshInstance3D]:
	return renderer.get_multimesh_instances() if renderer != null else []


func _cleanup_existing() -> void:
	_is_cleaning_up = true
	if node_pool != null:
		node_pool.cleanup()
	if renderer != null:
		renderer.cleanup()
	if grid != null:
		grid.clear()
	_active_slots.clear()
	_is_initialized = false
	_is_cleaning_up = false
