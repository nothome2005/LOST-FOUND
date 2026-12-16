class_name LooseFindPool
extends RefCounted

## Tracks loose extracted FindItems in FIFO order and evicts the oldest beyond max_count.

var max_count: int = 12
var _fifo: Array[Node] = []


func _init(limit: int = 12) -> void:
	max_count = limit


func register(find: Node) -> void:
	if find == null or not is_instance_valid(find) or find.is_queued_for_deletion():
		return
	if find.is_in_group(&"intake_bin"):
		return
	if not _fifo.has(find):
		_fifo.append(find)
	enforce_limit()


func unregister(find: Node) -> void:
	_fifo.erase(find)


func enforce_limit() -> void:
	var valid_pool: Array[Node] = []
	for item: Node in _fifo:
		if not is_instance_valid(item) or item.is_queued_for_deletion():
			continue
		if _is_protected(item):
			continue
		valid_pool.append(item)
	_fifo = valid_pool

	var idx: int = 0
	while _fifo.size() > max_count and idx < _fifo.size():
		var candidate: Node = _fifo[idx]
		var body: RigidBody3D = candidate as RigidBody3D
		if body != null and body.collision_layer == 0:
			idx += 1
			continue
		_fifo.remove_at(idx)
		candidate.queue_free()


func _is_protected(item: Node) -> bool:
	var p: Node = item.get_parent()
	while p != null:
		if p.is_in_group(&"display_shelf"):
			return true
		p = p.get_parent()
	return false
