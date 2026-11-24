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

var workbench: StaticBody3D
var _pending: Array[Shipment] = []


## Stores the manifest and appearance without leaving rigid bodies in the aisle.
func enqueue(luggage: Suitcase) -> bool:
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
	visible = true
	collision_layer = 1
	luggage.queue_free()
	return true


func pending_count() -> int:
	return _pending.size()


func get_door_name() -> String:
	return "Manual Review Queue  ·  %d waiting" % pending_count()


func get_door_prompt() -> String:
	if _pending.is_empty():
		return "No cases waiting"
	if not is_instance_valid(workbench):
		return "Workbench unavailable"
	return "Workbench occupied" if is_instance_valid(workbench.get("item")) else "E  ·  Send next case to the workbench"


## Restores one case to the workbench using its original seed and saved contents.
func toggle_door() -> void:
	if _pending.is_empty() or not is_instance_valid(workbench) or is_instance_valid(workbench.get("item")):
		return
	var shipment: Shipment = _pending.front()
	var luggage: Suitcase = shipment.scene.instantiate() as Suitcase
	luggage.contents_data = shipment.manifest
	luggage.shipment_seed = shipment.seed_value
	luggage.set_bag_color(shipment.color)
	luggage.set_sticker(shipment.sticker)
	luggage.set_tag(shipment.tag, shipment.tag_mount)
	luggage.freeze = true
	luggage.collision_layer = 0
	luggage.set_meta(&"automation_handled", true)
	add_child(luggage)
	luggage.display_name = shipment.display_name
	if workbench.call("place_item", luggage):
		_pending.pop_front()
	else:
		luggage.queue_free()
