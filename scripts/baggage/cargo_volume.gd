class_name CargoVolume
extends Node3D

## Volumetric dynamic cargo stack implementing the 3-Tier Dynamic Cargo Shell.
## Maintains an Active Front (dynamic physics), Frozen Support (back wall),
## and Virtual Core (pure data), virtualizing large volumes of luggage into a minimal node count.

signal slot_excavated(coord: Vector3i, bag: RigidBody3D)
signal slot_promoted(coord: Vector3i, new_state: SlotState)
signal volume_rebuilt(active_count: int, frozen_count: int, virtual_count: int)

enum SlotState {
	VIRTUAL = 0,         ## Pure data in memory; no node exists in the scene tree.
	FROZEN_SUPPORT = 1,  ## Manifested proxy in freeze mode (supporting layer & visual block).
	ACTIVE_FRONT = 2,    ## Manifested proxy in active dynamic mode (Luggage layer, full physics).
	EXCAVATED = 3,       ## Vacated by player / removed from volume; air cell.
}

## Internal lightweight data container for each slot in the 3D volume.
class SlotData extends RefCounted:
	var coord: Vector3i
	var local_transform: Transform3D
	var scene_index: int = 0
	var color: Color = Color.WHITE
	var sticker_index: int = -1
	var tag_index: int = -1
	var tag_mount: int = 0
	var state: SlotState = SlotState.VIRTUAL
	var active_node: RigidBody3D = null
	var dist_from_air: int = 999
	var multimesh_idx: int = -1

class DynamicBodyEntry extends RefCounted:
	var body: RigidBody3D
	var slot: SlotData
	var awake_time: float = 0.0
	var settled_time: float = 0.0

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

## 3D storage: _slots[x][y][z] -> SlotData
var _slots: Array = []
## Pre-warmed pool of nodes separated by scene_index: Array of Array[RigidBody3D]
var _pools: Array[Array] = []
var _pool_container: Node3D
var _active_container: Node3D
var _multimesh_container: Node3D
var _multimesh_instances: Array[MultiMeshInstance3D] = []
var _virtual_slots_by_mesh: Array[Array] = []
var _active_slots: Array[SlotData] = []
var _dynamic_entries: Array[DynamicBodyEntry] = []
var _check_timer: float = 0.0
var _is_initialized: bool = false
var _is_cleaning_up: bool = false


func _ready() -> void:
	_setup_containers()
	if not _is_initialized:
		generate_volume()


func _physics_process(delta: float) -> void:
	if not _is_initialized:
		return

	if not _dynamic_entries.is_empty():
		_update_dynamic_bodies(delta)

	_check_timer += delta
	if _check_timer >= displacement_check_interval:
		_check_timer = 0.0
		_check_displaced_active_bags()


func _setup_containers() -> void:
	if _pool_container == null:
		_pool_container = Node3D.new()
		_pool_container.name = "ObjectPool"
		_pool_container.visible = false
		add_child(_pool_container)

	if _active_container == null:
		_active_container = Node3D.new()
		_active_container.name = "ActiveBaggage"
		add_child(_active_container)

	if _multimesh_container == null:
		_multimesh_container = Node3D.new()
		_multimesh_container.name = "VirtualMultiMeshes"
		add_child(_multimesh_container)

	if _multimesh_instances.is_empty():
		for i: int in range(pile_meshes.size()):
			var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
			mmi.name = "MultiMesh_%d" % i
			var mm: MultiMesh = MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_custom_data = true
			mm.mesh = pile_meshes[i]
			mmi.multimesh = mm
			_multimesh_container.add_child(mmi)
			_multimesh_instances.append(mmi)

	if _pools.is_empty():
		for i: int in range(pile_scenes.size()):
			var p: Array[RigidBody3D] = []
			_pools.append(p)


## Generates the virtual grid data and initial surface shell.
func generate_volume() -> void:
	_cleanup_existing()
	_setup_containers()

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	if generation_seed != 0:
		rng.seed = generation_seed
	else:
		rng.randomize()

	# Initialize 3D array of SlotData
	_slots.clear()
	for x: int in range(dimensions.x):
		var x_slice: Array = []
		for y: int in range(dimensions.y):
			var y_slice: Array = []
			for z: int in range(dimensions.z):
				var slot: SlotData = SlotData.new()
				slot.coord = Vector3i(x, y, z)
				slot.state = SlotState.VIRTUAL

				# Calculate slot position
				var base_pos: Vector3 = origin_offset + Vector3(
					(x - (dimensions.x - 1) * 0.5) * slot_spacing.x,
					y * slot_spacing.y + slot_spacing.y * 0.5,
					z * slot_spacing.z + slot_spacing.z * 0.5
				)

				# Apply jitter
				var jitter: Vector3 = Vector3(
					rng.randf_range(-position_jitter.x, position_jitter.x),
					rng.randf_range(-position_jitter.y, position_jitter.y),
					rng.randf_range(-position_jitter.z, position_jitter.z)
				)
				var yaw: float = deg_to_rad(rng.randf_range(-yaw_jitter_deg, yaw_jitter_deg))
				var pitch: float = deg_to_rad(rng.randf_range(-tilt_jitter_deg, tilt_jitter_deg))
				var roll: float = deg_to_rad(rng.randf_range(-tilt_jitter_deg, tilt_jitter_deg))

				var basis: Basis = Basis.from_euler(Vector3(pitch, yaw, roll))
				slot.local_transform = Transform3D(basis, base_pos + jitter)

				# Randomize visual attributes
				slot.scene_index = rng.randi() % pile_scenes.size()
				slot.color = _pick_slot_color(slot.scene_index, rng)
				slot.sticker_index = rng.randi() % 8 if rng.randf() < 0.35 else -1
				slot.tag_index = rng.randi() % 6 if rng.randf() < 0.55 else -1
				slot.tag_mount = rng.randi() % 2

				y_slice.append(slot)
			x_slice.append(y_slice)
		_slots.append(x_slice)

	_is_initialized = true
	rebuild_shell()


## Computes depth from air for each slot and synchronizes physical nodes.
func rebuild_shell() -> void:
	if not _is_initialized:
		return

	# Step 1: Compute breadth-first distances from air (Z < 0 or excavated slots)
	var queue: Array[Vector3i] = []
	var visited: Dictionary = {}

	# Initialize queue with exterior air boundary at front face (Z = -1) and all EXCAVATED cells
	for x: int in range(dimensions.x):
		for y: int in range(dimensions.y):
			for z: int in range(dimensions.z):
				var slot: SlotData = _slots[x][y][z]
				if slot.state == SlotState.EXCAVATED:
					slot.dist_from_air = 0
					queue.append(slot.coord)
					visited[slot.coord] = 0
				else:
					slot.dist_from_air = 999

	# The natural front face (Z = 0) is adjacent to air at Z = -1
	for x: int in range(dimensions.x):
		for y: int in range(dimensions.y):
			var slot_0: SlotData = _slots[x][y][0]
			if slot_0.state != SlotState.EXCAVATED:
				slot_0.dist_from_air = 1
				queue.append(Vector3i(x, y, 0))
				visited[Vector3i(x, y, 0)] = 1

	# BFS across 6 neighbors
	var directions: Array[Vector3i] = [
		Vector3i(1, 0, 0), Vector3i(-1, 0, 0),
		Vector3i(0, 1, 0), Vector3i(0, -1, 0),
		Vector3i(0, 0, 1), Vector3i(0, 0, -1)
	]

	var head: int = 0
	while head < queue.size():
		var current_coord: Vector3i = queue[head]
		head += 1
		var current_dist: int = visited[current_coord]

		for dir: Vector3i in directions:
			var next_coord: Vector3i = current_coord + dir
			if not is_valid_coord(next_coord):
				continue
			var next_slot: SlotData = _slots[next_coord.x][next_coord.y][next_coord.z]
			if next_slot.state == SlotState.EXCAVATED:
				continue

			var new_dist: int = current_dist + 1
			if not visited.has(next_coord) or new_dist < visited[next_coord]:
				visited[next_coord] = new_dist
				next_slot.dist_from_air = new_dist
				queue.append(next_coord)

	# Step 2: Update slot states and materialize / dematerialize nodes
	var active_count: int = 0
	var frozen_count: int = 0
	var virtual_count: int = 0

	for x: int in range(dimensions.x):
		for y: int in range(dimensions.y):
			for z: int in range(dimensions.z):
				var slot: SlotData = _slots[x][y][z]
				if slot.state == SlotState.EXCAVATED:
					continue

				var target_state: SlotState = SlotState.VIRTUAL
				if slot.dist_from_air <= active_front_depth:
					target_state = SlotState.ACTIVE_FRONT
				elif slot.dist_from_air <= (active_front_depth + frozen_support_depth):
					target_state = SlotState.FROZEN_SUPPORT
				else:
					target_state = SlotState.VIRTUAL

				_apply_slot_state(slot, target_state)

				match slot.state:
					SlotState.ACTIVE_FRONT:
						active_count += 1
					SlotState.FROZEN_SUPPORT:
						frozen_count += 1
					SlotState.VIRTUAL:
						virtual_count += 1

	_update_virtual_multimeshes()
	volume_rebuilt.emit(active_count, frozen_count, virtual_count)


## Manually marks a slot as excavated (e.g. bag picked up by player).
func excavate_slot(coord: Vector3i) -> void:
	if not is_valid_coord(coord):
		return
	var slot: SlotData = _slots[coord.x][coord.y][coord.z]
	if slot.state == SlotState.EXCAVATED:
		return

	var bag: RigidBody3D = slot.active_node
	slot.state = SlotState.EXCAVATED
	slot.active_node = null
	_active_slots.erase(slot)

	for i: int in range(_dynamic_entries.size() - 1, -1, -1):
		if _dynamic_entries[i].slot == slot or _dynamic_entries[i].body == bag:
			_dynamic_entries.remove_at(i)

	if bag != null:
		_disconnect_bag(bag)
		# Detach from active shell container so it no longer counts as part of the volume
		if bag.get_parent() == _active_container:
			var global_tr: Transform3D = bag.global_transform
			_active_container.remove_child(bag)
			if get_parent() != null:
				get_parent().add_child(bag)
				bag.global_transform = global_tr
			else:
				bag.queue_free()
				bag = null

	slot_excavated.emit(coord, bag)
	_local_promote_behind(coord)
	_trigger_proximity_collapse(coord)


## Fast localized promotion of slots exposed to air by the excavation of `coord`.
## Avoids running a full-volume BFS or rewriting all 5000 MultiMesh instances.
func _local_promote_behind(coord: Vector3i) -> void:
	# Direct lateral and vertical neighbors exposed to air
	var lateral_neighbors: Array[Vector3i] = [
		Vector3i(coord.x + 1, coord.y, coord.z),
		Vector3i(coord.x - 1, coord.y, coord.z),
		Vector3i(coord.x, coord.y + 1, coord.z),
		Vector3i(coord.x, coord.y - 1, coord.z),
	]
	for ncoord: Vector3i in lateral_neighbors:
		if not is_valid_coord(ncoord):
			continue
		var nslot: SlotData = _slots[ncoord.x][ncoord.y][ncoord.z]
		if nslot.state == SlotState.VIRTUAL:
			_remove_slot_from_multimesh(nslot)
			_apply_slot_state(nslot, SlotState.ACTIVE_FRONT)
		elif nslot.state == SlotState.FROZEN_SUPPORT:
			_apply_slot_state(nslot, SlotState.ACTIVE_FRONT)

	# Along +Z depth behind the excavated slot
	var total_manifest_depth: int = active_front_depth + frozen_support_depth
	var active_assigned: int = 0
	for dz: int in range(1, total_manifest_depth + 1):
		var z_coord: Vector3i = Vector3i(coord.x, coord.y, coord.z + dz)
		if not is_valid_coord(z_coord):
			break
		var zslot: SlotData = _slots[z_coord.x][z_coord.y][z_coord.z]
		if zslot.state == SlotState.EXCAVATED:
			continue
		if active_assigned < active_front_depth:
			if zslot.state == SlotState.VIRTUAL:
				_remove_slot_from_multimesh(zslot)
			_apply_slot_state(zslot, SlotState.ACTIVE_FRONT)
			active_assigned += 1
		else:
			if zslot.state == SlotState.VIRTUAL:
				_remove_slot_from_multimesh(zslot)
				_apply_slot_state(zslot, SlotState.FROZEN_SUPPORT)
			break


## Removes a single virtual slot from GPU MultiMesh in O(1) time via swap-and-pop.
func _remove_slot_from_multimesh(slot: SlotData) -> void:
	var scene_idx: int = slot.scene_index
	if scene_idx < 0 or scene_idx >= _virtual_slots_by_mesh.size():
		return
	var slots: Array = _virtual_slots_by_mesh[scene_idx]
	var idx: int = slot.multimesh_idx
	if idx < 0 or idx >= slots.size():
		return

	var mmi: MultiMeshInstance3D = _multimesh_instances[scene_idx]
	var mm: MultiMesh = mmi.multimesh
	var last_idx: int = slots.size() - 1

	if idx < last_idx:
		var last_slot: SlotData = slots[last_idx]
		slots[idx] = last_slot
		last_slot.multimesh_idx = idx
		mm.set_instance_transform(idx, last_slot.local_transform)
		mm.set_instance_custom_data(idx, last_slot.color)

	slots.pop_back()
	mm.visible_instance_count = slots.size()
	slot.multimesh_idx = -1


## Wakes stacked neighbour bags above the excavated cavity within the physics budget.
func _trigger_proximity_collapse(coord: Vector3i) -> void:
	if not enable_dynamic_collapse:
		return

	# Priority order of collapse candidates:
	# 1. Direct stack above cavity
	# 2. Upper diagonal stacks
	var candidates: Array[Vector3i] = [
		Vector3i(coord.x, coord.y + 1, coord.z),
		Vector3i(coord.x, coord.y + 2, coord.z),
		Vector3i(coord.x - 1, coord.y + 1, coord.z),
		Vector3i(coord.x + 1, coord.y + 1, coord.z),
	]

	for c: Vector3i in candidates:
		if not is_valid_coord(c):
			continue
		var s: SlotData = _slots[c.x][c.y][c.z]
		if s.state == SlotState.ACTIVE_FRONT and s.active_node != null:
			_wake_slot_body(s)


## Wakes a single slot's body into Jolt physics, enforcing max_dynamic_bodies quota.
func _wake_slot_body(slot: SlotData) -> void:
	if slot.active_node == null or not is_instance_valid(slot.active_node):
		return
	var body: RigidBody3D = slot.active_node

	# Check if already tracked
	for entry: DynamicBodyEntry in _dynamic_entries:
		if entry.slot == slot or entry.body == body:
			return

	# Enforce physics quota (max_dynamic_bodies)
	while _dynamic_entries.size() >= max_dynamic_bodies:
		_freeze_oldest_dynamic_entry()

	body.freeze = false
	body.sleeping = false

	var entry: DynamicBodyEntry = DynamicBodyEntry.new()
	entry.body = body
	entry.slot = slot
	entry.awake_time = 0.0
	entry.settled_time = 0.0
	_dynamic_entries.append(entry)


## Automatically freezes the oldest or most settled dynamic body to respect quota.
func _freeze_oldest_dynamic_entry() -> void:
	if _dynamic_entries.is_empty():
		return
	var best_idx: int = 0
	var best_score: float = -1.0
	for i: int in range(_dynamic_entries.size()):
		var e: DynamicBodyEntry = _dynamic_entries[i]
		var score: float = e.settled_time * 2.0 + e.awake_time
		if score > best_score:
			best_score = score
			best_idx = i

	var entry: DynamicBodyEntry = _dynamic_entries[best_idx]
	_dynamic_entries.remove_at(best_idx)
	if is_instance_valid(entry.body) and not entry.body.is_queued_for_deletion():
		entry.body.freeze = true
		entry.body.sleeping = true
		entry.body.linear_velocity = Vector3.ZERO
		entry.body.angular_velocity = Vector3.ZERO


## Updates awake dynamic bodies and re-freezes them once settled under gravity.
func _update_dynamic_bodies(delta: float) -> void:
	for i: int in range(_dynamic_entries.size() - 1, -1, -1):
		if i >= _dynamic_entries.size():
			continue
		var entry: DynamicBodyEntry = _dynamic_entries[i]
		if not is_instance_valid(entry.body) or entry.body.is_queued_for_deletion():
			_dynamic_entries.remove_at(i)
			continue

		entry.awake_time += delta
		var vel_sq: float = entry.body.linear_velocity.length_squared()
		var ang_sq: float = entry.body.angular_velocity.length_squared()

		if vel_sq < settle_velocity_threshold_sq and ang_sq < settle_velocity_threshold_sq:
			entry.settled_time += delta
		else:
			entry.settled_time = 0.0

		if entry.settled_time >= 0.35 or entry.awake_time >= auto_freeze_timeout:
			entry.body.freeze = true
			entry.body.sleeping = true
			entry.body.linear_velocity = Vector3.ZERO
			entry.body.angular_velocity = Vector3.ZERO
			_dynamic_entries.remove_at(i)


## Applies the target state (manifesting from pool, configuring physics, or recycling).
func _apply_slot_state(slot: SlotData, target_state: SlotState) -> void:
	if slot.state == target_state and slot.active_node != null:
		return

	var previous_state: SlotState = slot.state
	slot.state = target_state

	match target_state:
		SlotState.ACTIVE_FRONT:
			_ensure_slot_node(slot)
			if slot.active_node != null:
				slot.active_node.freeze = true
				slot.active_node.collision_layer = 2
				slot.active_node.collision_mask = 7
				slot.active_node.sleeping = true
			if not _active_slots.has(slot):
				_active_slots.append(slot)

		SlotState.FROZEN_SUPPORT:
			if previous_state == SlotState.ACTIVE_FRONT:
				_active_slots.erase(slot)
			_ensure_slot_node(slot)
			if slot.active_node != null:
				slot.active_node.freeze = true
				slot.active_node.collision_layer = 2
				slot.active_node.collision_mask = 7
				slot.active_node.linear_velocity = Vector3.ZERO
				slot.active_node.angular_velocity = Vector3.ZERO

		SlotState.VIRTUAL:
			if previous_state == SlotState.ACTIVE_FRONT:
				_active_slots.erase(slot)
			if slot.active_node != null:
				_recycle_node(slot.scene_index, slot.active_node)
				slot.active_node = null

	if previous_state != target_state:
		slot_promoted.emit(slot.coord, target_state)


## Ensures slot has an instantiated node configured with its data.
func _ensure_slot_node(slot: SlotData) -> void:
	if slot.active_node != null:
		return

	var node: RigidBody3D = _borrow_node(slot.scene_index)
	slot.active_node = node
	_active_container.add_child(node)
	node.transform = slot.local_transform
	node.visible = true

	# Apply visual styling
	if node.has_method("set_bag_color"):
		node.call("set_bag_color", slot.color)
	if node.has_method("set_sticker"):
		node.call("set_sticker", slot.sticker_index)
	if node.has_method("set_tag"):
		node.call("set_tag", slot.tag_index, slot.tag_mount)

	_connect_bag(node, slot.coord)


## Fetches an available node from pool or instantiates a fresh one.
func _borrow_node(scene_index: int) -> RigidBody3D:
	if scene_index >= 0 and scene_index < _pools.size() and not _pools[scene_index].is_empty():
		var pooled: RigidBody3D = _pools[scene_index].pop_back() as RigidBody3D
		if is_instance_valid(pooled):
			if pooled.get_parent() != null:
				pooled.get_parent().remove_child(pooled)
			return pooled

	# Instantiate fresh instance
	var scene: PackedScene = pile_scenes[scene_index]
	var instance: RigidBody3D = scene.instantiate() as RigidBody3D
	return instance


## Returns an unneeded node to the pool.
func _recycle_node(scene_index: int, node: RigidBody3D) -> void:
	if not is_instance_valid(node):
		return
	_disconnect_bag(node)
	node.set_deferred("freeze", true)
	node.collision_layer = 0
	node.collision_mask = 0
	node.visible = false
	if node.get_parent() != null:
		node.get_parent().remove_child(node)
	_pool_container.add_child(node)
	if scene_index >= 0 and scene_index < _pools.size():
		_pools[scene_index].append(node)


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
		# If the node is leaving the active container (e.g. reparented or freed), excavate
		if is_valid_coord(coord):
			var slot: SlotData = _slots[coord.x][coord.y][coord.z]
			if slot.active_node == bag:
				excavate_slot.call_deferred(coord)


## Detects active bags that have physically rolled/fallen away from their slots.
func _check_displaced_active_bags() -> void:
	var threshold_sq: float = dislodge_distance * dislodge_distance
	for i: int in range(_active_slots.size() - 1, -1, -1):
		if i >= _active_slots.size():
			continue
		var slot: SlotData = _active_slots[i]
		if slot.state != SlotState.ACTIVE_FRONT or slot.active_node == null:
			continue
		var origin: Vector3 = slot.local_transform.origin
		var current_pos: Vector3 = slot.active_node.transform.origin
		if origin.distance_squared_to(current_pos) > threshold_sq:
			excavate_slot(slot.coord)


func _pick_slot_color(scene_index: int, rng: RandomNumberGenerator) -> Color:
	var category: BaggagePalette.Category = BaggagePalette.Category.POLYMER
	match scene_index:
		0: category = BaggagePalette.Category.POLYMER  # Spinner
		1: category = BaggagePalette.Category.FABRIC   # Duck bag
		2: category = BaggagePalette.Category.FABRIC   # Duffel
		3: category = BaggagePalette.Category.LEATHER  # Trunk
		4: category = BaggagePalette.Category.METAL    # Metal case

	var palette: Array[Color]
	match category:
		BaggagePalette.Category.FABRIC: palette = BaggagePalette.PALETTE_FABRIC
		BaggagePalette.Category.LEATHER: palette = BaggagePalette.PALETTE_LEATHER
		BaggagePalette.Category.POLYMER: palette = BaggagePalette.PALETTE_POLYMER
		BaggagePalette.Category.METAL: palette = BaggagePalette.PALETTE_LEATHER # Fallback rich tone

	if palette.is_empty():
		return Color.WHITE
	return palette[rng.randi() % palette.size()]


func is_valid_coord(coord: Vector3i) -> bool:
	return coord.x >= 0 and coord.x < dimensions.x and \
		   coord.y >= 0 and coord.y < dimensions.y and \
		   coord.z >= 0 and coord.z < dimensions.z


## Returns the slot data at the given coordinate.
func get_slot(coord: Vector3i) -> SlotData:
	if not is_valid_coord(coord):
		return null
	return _slots[coord.x][coord.y][coord.z]


## Returns the number of currently manifested nodes (active + frozen).
func get_manifested_node_count() -> int:
	if _active_container == null:
		return 0
	return _active_container.get_child_count()


## Returns the number of bodies currently active in Jolt physics simulation (freeze = false).
func get_dynamic_body_count() -> int:
	return _dynamic_entries.size()


## Returns total slots in grid.
func get_total_slot_count() -> int:
	return dimensions.x * dimensions.y * dimensions.z


## Returns the number of virtual slots currently rendered via MultiMesh.
func get_virtual_slot_count() -> int:
	var total: int = 0
	for mmi: MultiMeshInstance3D in _multimesh_instances:
		if is_instance_valid(mmi) and mmi.multimesh != null:
			var vic: int = mmi.multimesh.visible_instance_count
			total += vic if vic >= 0 else mmi.multimesh.instance_count
	return total


## Returns the list of active MultiMeshInstance3D rendering virtual slots.
func get_multimesh_instances() -> Array[MultiMeshInstance3D]:
	return _multimesh_instances


## Synchronizes all VIRTUAL slots with GPU MultiMesh instances.
func _update_virtual_multimeshes() -> void:
	if _multimesh_instances.is_empty():
		return

	# Pre-compute overall bounding box for frustum culling
	var half_w: float = dimensions.x * slot_spacing.x * 0.5 + 1.0
	var h: float = dimensions.y * slot_spacing.y + 1.0
	var d: float = dimensions.z * slot_spacing.z + 1.0
	var vol_aabb: AABB = AABB(
		origin_offset + Vector3(-half_w, -0.5, -0.5),
		Vector3(half_w * 2.0, h + 1.0, d + 1.0)
	)

	# Group virtual slots by mesh/scene index
	_virtual_slots_by_mesh.clear()
	for i: int in range(pile_meshes.size()):
		var arr: Array[SlotData] = []
		_virtual_slots_by_mesh.append(arr)

	for x: int in range(dimensions.x):
		for y: int in range(dimensions.y):
			for z: int in range(dimensions.z):
				var slot: SlotData = _slots[x][y][z]
				if slot.state == SlotState.VIRTUAL:
					if slot.scene_index >= 0 and slot.scene_index < _virtual_slots_by_mesh.size():
						_virtual_slots_by_mesh[slot.scene_index].append(slot)

	# Update each MultiMesh instance
	for scene_idx: int in range(mini(pile_meshes.size(), _multimesh_instances.size())):
		var slots: Array = _virtual_slots_by_mesh[scene_idx]
		var mmi: MultiMeshInstance3D = _multimesh_instances[scene_idx]
		mmi.custom_aabb = vol_aabb
		mmi.extra_cull_margin = 4.0
		var mm: MultiMesh = mmi.multimesh
		if mm == null:
			continue

		mm.instance_count = slots.size()
		mm.visible_instance_count = slots.size()
		for i: int in range(slots.size()):
			var slot: SlotData = slots[i]
			slot.multimesh_idx = i
			mm.set_instance_transform(i, slot.local_transform)
			mm.set_instance_custom_data(i, slot.color)


func _cleanup_existing() -> void:
	_is_cleaning_up = true
	if _active_container != null:
		for child: Node in _active_container.get_children():
			if child is RigidBody3D:
				_disconnect_bag(child as RigidBody3D)
			_active_container.remove_child(child)
			child.queue_free()
	if _pool_container != null:
		for child: Node in _pool_container.get_children():
			_pool_container.remove_child(child)
			child.queue_free()
	for mmi: MultiMeshInstance3D in _multimesh_instances:
		if is_instance_valid(mmi) and mmi.multimesh != null:
			mmi.multimesh.instance_count = 0
	for p: Array in _pools:
		p.clear()
	_slots.clear()
	_active_slots.clear()
	_dynamic_entries.clear()
	_is_initialized = false
	_is_cleaning_up = false
