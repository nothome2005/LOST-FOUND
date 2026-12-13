class_name ManualReviewQueue
extends StaticBody3D

## Holds exceptions away from the machines until an operator requests a case.
class Shipment:
	var scene: PackedScene
	var manifest: BaggageContentsData
	var seed_value: int
	var display_name: String
	var color: Color
	var sticker: int
	var tag: int
	var tag_mount: int

const MAX_STACK_BAGS: int = 8
const SLOT_SPACING_X: float = 0.58
const SLOT_SPACING_Z: float = 0.54

@onready var _rack_slot: Marker3D = %RackSlot

var workbench: StaticBody3D
var _stacked_bags: Array[Suitcase] = []
var _pending: Array[Shipment] = []


## Returns world transform of the next available slot on the exclusive hold pallet.
func get_slot_transform(luggage: Suitcase = null) -> Transform3D:
	_prune_invalid_stack()
	return _slot_transform_for(_stacked_bags.size(), luggage)


## Returns world position of the next available slot on the exclusive hold pallet.
func get_slot_position(luggage: Suitcase = null) -> Vector3:
	return get_slot_transform(luggage).origin


## Stacks exclusive/protected suitcases visibly on the pallet (2x2x2) and queues overflow.
func enqueue(luggage: Suitcase) -> bool:
	if luggage == null or not is_instance_valid(luggage) or luggage.is_queued_for_deletion():
		return false
	_prune_invalid_stack()
	visible = true
	collision_layer = 1
	if _stacked_bags.size() < MAX_STACK_BAGS:
		_seat_stack_bag(luggage)
		return true
	if luggage.scene_file_path.is_empty():
		return false
	var scene: PackedScene = load(luggage.scene_file_path) as PackedScene
	if scene == null:
		return false
	var shipment: Shipment = Shipment.new()
	shipment.scene = scene
	shipment.manifest = luggage.get_manifest()
	shipment.seed_value = luggage.shipment_seed
	shipment.display_name = luggage.display_name
	shipment.color = luggage.bag_color
	shipment.sticker = luggage.sticker_index if luggage.has_sticker else -1
	shipment.tag = luggage.tag_index if luggage.has_tag else -1
	shipment.tag_mount = luggage.tag_mount
	_pending.append(shipment)
	luggage.queue_free()
	return true


func pending_count() -> int:
	var live_count: int = 0
	for bag: Suitcase in _stacked_bags:
		if is_instance_valid(bag):
			live_count += 1
	return live_count + _pending.size()


func get_door_name() -> String:
	return "Exclusive Hold Pallet  ·  %d waiting" % pending_count()


func get_door_prompt() -> String:
	if pending_count() == 0:
		return "No cases waiting"
	if not is_instance_valid(workbench):
		return "Workbench unavailable"
	return "Workbench occupied" if is_instance_valid(workbench.get("item")) else "E  ·  Send next case to the workbench"


## Sends the top case from the stack to the workbench and promotes any queued overflow.
func toggle_door() -> void:
	_prune_invalid_stack()
	if pending_count() == 0 or not is_instance_valid(workbench) or is_instance_valid(workbench.get("item")):
		return
	if not _stacked_bags.is_empty():
		var bag: Suitcase = _stacked_bags.pop_back()
		if bag.picked_up.is_connected(_on_stack_bag_picked_up):
			bag.picked_up.disconnect(_on_stack_bag_picked_up)
		if workbench.call("place_item", bag):
			_promote_next_pending()
		else:
			_seat_stack_bag(bag)
		return
	_promote_next_pending()


func _bag_vertical_bounds(luggage: Suitcase) -> Vector2:
	# Returns Vector2(bottom_offset_from_origin, height) in local space.
	if luggage != null and is_instance_valid(luggage) and luggage.collision != null:
		var box: BoxShape3D = luggage.collision.shape as BoxShape3D
		if box != null:
			var bottom: float = luggage.collision.position.y - box.size.y * 0.5
			return Vector2(bottom, box.size.y)
	return Vector2(-0.12, 0.24)


func _slot_transform_for(index: int, luggage: Suitcase = null) -> Transform3D:
	var slot_idx: int = index % MAX_STACK_BAGS
	var pile_slot: int = slot_idx % 4
	var col: int = pile_slot % 2
	var row: int = pile_slot / 2
	var base: Transform3D = _rack_slot.global_transform if is_instance_valid(_rack_slot) else global_transform.translated(Vector3(0.0, 0.16, 0.0))
	var stack_y: float = 0.0
	for existing_idx: int in range(mini(index, _stacked_bags.size())):
		if existing_idx % 4 == pile_slot:
			var below: Suitcase = _stacked_bags[existing_idx]
			if is_instance_valid(below):
				stack_y += _bag_vertical_bounds(below).y + 0.008
	var bounds: Vector2 = _bag_vertical_bounds(luggage)
	var origin_y: float = stack_y - bounds.x
	base.origin += Vector3((float(col) - 0.5) * SLOT_SPACING_X, origin_y, (float(row) - 0.5) * SLOT_SPACING_Z)
	return base


func _seat_stack_bag(luggage: Suitcase) -> void:
	_prune_invalid_stack()
	var slot_xf: Transform3D = _slot_transform_for(_stacked_bags.size(), luggage)
	_stacked_bags.append(luggage)
	luggage.begin_automatic_transfer(_rack_slot if is_instance_valid(_rack_slot) else self)
	luggage.global_transform = slot_xf
	luggage.inspection_view = null
	luggage.collision_layer = 2
	luggage.collision_mask = 7
	luggage.set_meta(&"automation_handled", true)
	if not luggage.picked_up.is_connected(_on_stack_bag_picked_up):
		luggage.picked_up.connect(_on_stack_bag_picked_up.bind(luggage), CONNECT_ONE_SHOT)


func _restack_visible_bags() -> void:
	_prune_invalid_stack()
	for idx: int in range(_stacked_bags.size()):
		var bag: Suitcase = _stacked_bags[idx]
		if not is_instance_valid(bag):
			continue
		var target_xf: Transform3D = _slot_transform_for(idx, bag)
		if bag.global_position.distance_squared_to(target_xf.origin) > 0.0004:
			var settle: Tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
			settle.tween_property(bag, "global_transform", target_xf, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _on_stack_bag_picked_up(luggage: Suitcase) -> void:
	_stacked_bags.erase(luggage)
	_restack_visible_bags.call_deferred()
	_promote_next_pending.call_deferred()


func _prune_invalid_stack() -> void:
	for i: int in range(_stacked_bags.size() - 1, -1, -1):
		if not is_instance_valid(_stacked_bags[i]):
			_stacked_bags.remove_at(i)


func _promote_next_pending() -> void:
	_prune_invalid_stack()
	if _stacked_bags.size() >= MAX_STACK_BAGS or _pending.is_empty():
		return
	var shipment: Shipment = _pending.pop_front() as Shipment
	var luggage: Suitcase = shipment.scene.instantiate() as Suitcase
	luggage.contents_data = shipment.manifest
	luggage.shipment_seed = shipment.seed_value
	luggage.set_bag_color(shipment.color)
	luggage.set_sticker(shipment.sticker)
	luggage.set_tag(shipment.tag, shipment.tag_mount)
	luggage.display_name = shipment.display_name
	add_child(luggage)
	_seat_stack_bag(luggage)
