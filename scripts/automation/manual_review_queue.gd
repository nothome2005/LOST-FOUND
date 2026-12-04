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

@onready var _rack_slot: Marker3D = %RackSlot

var workbench: StaticBody3D
var _display_bag: Suitcase
var _pending: Array[Shipment] = []


## Returns world position of the physical display slot on top of the review rack.
func get_slot_position() -> Vector3:
	return _rack_slot.global_position if is_instance_valid(_rack_slot) else global_position + Vector3(0.0, 0.83, 0.0)


## Places the first suitcase visibly on the review rack and queues any overflow without deleting it.
func enqueue(luggage: Suitcase) -> bool:
	if luggage == null or not is_instance_valid(luggage) or luggage.is_queued_for_deletion():
		return false
	visible = true
	collision_layer = 1
	if not is_instance_valid(_display_bag):
		_seat_display_bag(luggage)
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
	return (1 if is_instance_valid(_display_bag) else 0) + _pending.size()


func get_door_name() -> String:
	return "Manual Review Queue  ·  %d waiting" % pending_count()


func get_door_prompt() -> String:
	if pending_count() == 0:
		return "No cases waiting"
	if not is_instance_valid(workbench):
		return "Workbench unavailable"
	return "Workbench occupied" if is_instance_valid(workbench.get("item")) else "E  ·  Send next case to the workbench"


## Sends the case currently sitting on the rack to the workbench and promotes the next queued case.
func toggle_door() -> void:
	if pending_count() == 0 or not is_instance_valid(workbench) or is_instance_valid(workbench.get("item")):
		return
	if is_instance_valid(_display_bag):
		var bag: Suitcase = _display_bag
		_clear_display_bag()
		if workbench.call("place_item", bag):
			_promote_next_pending()
		else:
			_seat_display_bag(bag)
		return
	_promote_next_pending()


func _seat_display_bag(luggage: Suitcase) -> void:
	_display_bag = luggage
	var slot_xf: Transform3D = _rack_slot.global_transform if is_instance_valid(_rack_slot) else global_transform.translated(Vector3(0.0, 0.83, 0.0))
	luggage.begin_automatic_transfer(_rack_slot if is_instance_valid(_rack_slot) else self)
	luggage.global_transform = slot_xf
	luggage.inspection_view = null
	luggage.collision_layer = 2
	luggage.collision_mask = 7
	luggage.set_meta(&"automation_handled", true)
	if not luggage.picked_up.is_connected(_on_display_bag_picked_up):
		luggage.picked_up.connect(_on_display_bag_picked_up.bind(luggage), CONNECT_ONE_SHOT)


func _clear_display_bag() -> void:
	if is_instance_valid(_display_bag) and _display_bag.picked_up.is_connected(_on_display_bag_picked_up):
		_display_bag.picked_up.disconnect(_on_display_bag_picked_up)
	_display_bag = null


func _on_display_bag_picked_up(luggage: Suitcase) -> void:
	if _display_bag == luggage:
		_display_bag = null
		_promote_next_pending.call_deferred()


func _promote_next_pending() -> void:
	if is_instance_valid(_display_bag) or _pending.is_empty():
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
	_seat_display_bag(luggage)
