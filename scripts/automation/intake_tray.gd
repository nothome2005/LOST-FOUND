class_name IntakeTray
extends StaticBody3D

## Multi-slot conveyor output buffer (up to 8 visibly stacked cases).
## Supports 1-click batch archiving of cleared/empty bags or sending the next staged case to the workbench.

signal batch_archive_requested
signal workbench_send_requested

const MAX_STACK_BAGS: int = 8

var _stacked_bags: Array[Suitcase] = []


## Returns whether the tray has room for another suitcase from the conveyor belt.
func can_accept_stack() -> bool:
	_prune_invalid_stack()
	return _stacked_bags.size() < MAX_STACK_BAGS


## Seats a suitcase onto the next neat 2x2x2 stack slot above the tray deck.
func enqueue(luggage: Suitcase) -> bool:
	_prune_invalid_stack()
	if not is_instance_valid(luggage) or luggage.is_queued_for_deletion():
		return false
	if _stacked_bags.size() >= MAX_STACK_BAGS:
		return false
	if _stacked_bags.has(luggage):
		return true
	_seat_stack_bag(luggage)
	return true


## Returns total valid bags currently staged on this tray.
func count_total() -> int:
	_prune_invalid_stack()
	return _stacked_bags.size()


## Returns how many staged bags are eligible for immediate archive credit.
func count_archivable() -> int:
	_prune_invalid_stack()
	var count: int = 0
	for bag: Suitcase in _stacked_bags:
		if bag.is_archivable_for_credit():
			count += 1
	return count


## Returns how many staged bags still need workbench inspection.
func count_unscanned() -> int:
	_prune_invalid_stack()
	var count: int = 0
	for bag: Suitcase in _stacked_bags:
		if not bag.is_archivable_for_credit():
			count += 1
	return count


## Pops the topmost staged suitcase that is not yet cleared for archive.
func pop_next_unscanned() -> Suitcase:
	_prune_invalid_stack()
	for i: int in range(_stacked_bags.size() - 1, -1, -1):
		var bag: Suitcase = _stacked_bags[i]
		if not bag.is_archivable_for_credit():
			_stacked_bags.remove_at(i)
			_disconnect_pickup(bag)
			return bag
	return null


## Pops all staged suitcases eligible for archive credit (empty, scanner-cleared, or arm-cleared).
func pop_all_archivable() -> Array[Suitcase]:
	_prune_invalid_stack()
	var result: Array[Suitcase] = []
	for i: int in range(_stacked_bags.size() - 1, -1, -1):
		var bag: Suitcase = _stacked_bags[i]
		if bag.is_archivable_for_credit():
			_stacked_bags.remove_at(i)
			_disconnect_pickup(bag)
			result.append(bag)
	return result


## Removes and returns all staged suitcases cleanly (e.g. when Flipper replaces IntakeTray).
func drain_all() -> Array[Suitcase]:
	_prune_invalid_stack()
	var result: Array[Suitcase] = _stacked_bags.duplicate()
	_stacked_bags.clear()
	for bag: Suitcase in result:
		_disconnect_pickup(bag)
	return result


## Restores a suitcase back onto the tray stack if a downstream handoff was busy.
func return_bag(luggage: Suitcase) -> void:
	if is_instance_valid(luggage) and not luggage.is_queued_for_deletion():
		enqueue(luggage)


func is_door_available() -> bool:
	return visible and count_total() > 0


func get_door_name() -> String:
	var cleared: int = count_archivable()
	if cleared > 0:
		return "Conveyor Output Tray  ·  %d cleared" % cleared
	return "Conveyor Output Tray  ·  %d staged" % count_total()


func get_door_prompt() -> String:
	var cleared: int = count_archivable()
	if cleared > 0:
		return "E  ·  Batch-send %d cleared bag(s) to Archive Lift" % cleared
	var bench: Node = get_tree().get_first_node_in_group(&"workbench")
	if is_instance_valid(bench) and not is_instance_valid(bench.get("item")):
		return "E  ·  Send next bag to Workbench"
	return "Workbench occupied  ·  Pick up a bag directly"


func toggle_door() -> void:
	if not visible or count_total() == 0:
		return
	if count_archivable() > 0:
		batch_archive_requested.emit()
	else:
		workbench_send_requested.emit()


func _slot_transform(index: int) -> Transform3D:
	var slot_idx: int = index % MAX_STACK_BAGS
	var pile_slot: int = slot_idx % 4
	var col: int = pile_slot % 2
	var row: int = pile_slot / 2
	var tier: int = slot_idx / 4
	var world_origin: Vector3 = global_position + Vector3(
		(float(col) - 0.5) * 0.44,
		0.84 + float(tier) * 0.34,
		(float(row) - 0.5) * 0.30
	)
	return Transform3D(Basis.IDENTITY, world_origin)


func _seat_stack_bag(luggage: Suitcase) -> void:
	var slot_xf: Transform3D = _slot_transform(_stacked_bags.size())
	_stacked_bags.append(luggage)
	luggage.begin_automatic_transfer(self)
	luggage.global_transform = slot_xf
	luggage.inspection_view = null
	luggage.collision_layer = 2
	luggage.collision_mask = 7
	luggage.set_meta(&"automation_handled", true)
	if not luggage.picked_up.is_connected(_on_stack_bag_picked_up):
		luggage.picked_up.connect(_on_stack_bag_picked_up.bind(luggage), CONNECT_ONE_SHOT)


func _on_stack_bag_picked_up(luggage: Suitcase) -> void:
	_stacked_bags.erase(luggage)


func _disconnect_pickup(luggage: Suitcase) -> void:
	if is_instance_valid(luggage) and luggage.picked_up.is_connected(_on_stack_bag_picked_up):
		luggage.picked_up.disconnect(_on_stack_bag_picked_up)


func _prune_invalid_stack() -> void:
	for i: int in range(_stacked_bags.size() - 1, -1, -1):
		if not is_instance_valid(_stacked_bags[i]) or _stacked_bags[i].is_queued_for_deletion():
			_stacked_bags.remove_at(i)
