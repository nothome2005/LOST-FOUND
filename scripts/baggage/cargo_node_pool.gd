class_name CargoNodePool
extends Node3D

## Manages pre-warmed pooling of RigidBody3D baggage proxies and regulates the active physics budget.

class DynamicBodyEntry extends RefCounted:
	var body: RigidBody3D
	var slot: CargoGrid.SlotData
	var awake_time: float = 0.0
	var settled_time: float = 0.0

var pile_scenes: Array[PackedScene] = []
var max_dynamic_bodies: int = 8
var auto_freeze_timeout: float = 1.2
var settle_velocity_threshold_sq: float = 0.04

var _pools: Array[Array] = []
var _pool_container: Node3D
var _active_container: Node3D
var _dynamic_entries: Array[DynamicBodyEntry] = []


func setup(scenes: Array[PackedScene]) -> void:
	pile_scenes = scenes
	if _pool_container == null:
		_pool_container = Node3D.new()
		_pool_container.name = "ObjectPool"
		_pool_container.visible = false
		add_child(_pool_container)

	if _active_container == null:
		_active_container = Node3D.new()
		_active_container.name = "ActiveBaggage"
		add_child(_active_container)

	if _pools.is_empty():
		for i: int in range(pile_scenes.size()):
			var p: Array[RigidBody3D] = []
			_pools.append(p)


func get_active_container() -> Node3D:
	return _active_container


func borrow_node(scene_index: int) -> RigidBody3D:
	if scene_index >= 0 and scene_index < _pools.size() and not _pools[scene_index].is_empty():
		var pooled: RigidBody3D = _pools[scene_index].pop_back() as RigidBody3D
		if is_instance_valid(pooled):
			if pooled.get_parent() != null:
				pooled.get_parent().remove_child(pooled)
			return pooled

	var scene: PackedScene = pile_scenes[scene_index]
	var instance: RigidBody3D = scene.instantiate() as RigidBody3D
	return instance


func recycle_node(scene_index: int, node: RigidBody3D) -> void:
	if not is_instance_valid(node):
		return
	node.set_deferred("freeze", true)
	node.collision_layer = 0
	node.collision_mask = 0
	node.visible = false
	if node.get_parent() != null:
		node.get_parent().remove_child(node)
	_pool_container.add_child(node)
	if scene_index >= 0 and scene_index < _pools.size():
		_pools[scene_index].append(node)


func wake_slot_body(slot: CargoGrid.SlotData) -> void:
	if slot.active_node == null or not is_instance_valid(slot.active_node):
		return
	var body: RigidBody3D = slot.active_node

	for entry: DynamicBodyEntry in _dynamic_entries:
		if entry.slot == slot or entry.body == body:
			return

	while _dynamic_entries.size() >= max_dynamic_bodies:
		freeze_oldest_dynamic_entry()

	body.freeze = false
	body.sleeping = false

	var entry: DynamicBodyEntry = DynamicBodyEntry.new()
	entry.body = body
	entry.slot = slot
	entry.awake_time = 0.0
	entry.settled_time = 0.0
	_dynamic_entries.append(entry)


func freeze_oldest_dynamic_entry() -> void:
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


func update_dynamic_bodies(delta: float) -> void:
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


func remove_dynamic_entry_for(slot: CargoGrid.SlotData, bag: RigidBody3D) -> void:
	for i: int in range(_dynamic_entries.size() - 1, -1, -1):
		if _dynamic_entries[i].slot == slot or _dynamic_entries[i].body == bag:
			_dynamic_entries.remove_at(i)


func has_dynamic_entries() -> bool:
	return not _dynamic_entries.is_empty()


func get_dynamic_body_count() -> int:
	return _dynamic_entries.size()


func get_manifested_node_count() -> int:
	return _active_container.get_child_count() if _active_container != null else 0


func cleanup() -> void:
	if _active_container != null:
		for child: Node in _active_container.get_children():
			_active_container.remove_child(child)
			child.queue_free()
	if _pool_container != null:
		for child: Node in _pool_container.get_children():
			_pool_container.remove_child(child)
			child.queue_free()
	for p: Array in _pools:
		p.clear()
	_dynamic_entries.clear()
