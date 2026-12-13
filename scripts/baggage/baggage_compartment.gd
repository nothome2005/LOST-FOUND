class_name BaggageCompartment
extends Node3D

const FindItem = preload("res://scenes/items/find_item.gd")
const BaggageContentsData = preload("res://scripts/resources/baggage_contents_data.gd")
const BaggageSlotRecord = preload("res://scripts/resources/baggage_slot_record.gd")
const BaggageItemPlacement = preload("res://scripts/resources/baggage_item_placement.gd")
const FindItemRegistry = preload("res://scripts/resources/find_item_registry.gd")
const FindItemData = preload("res://scripts/resources/find_item_data.gd")
const BaggagePacker = preload("res://scripts/baggage/baggage_packer.gd")

## Manages the physical presence and persistent packing layout of items inside baggage.

signal contents_changed
signal item_taken_out(item: FindItem)
signal item_put_inside(item: FindItem)

@export_group("Compartment Cavity")
@export var bag_kind: String = "spinner_suitcase"
@export var compartment_size: Vector3 = Vector3(0.344, 0.120, 0.520)
@export var compartment_offset: Vector3 = Vector3(0.0, 0.099, 0.0)
@export_range(0.0, 0.12, 0.002, "suffix:m") var corner_radius: float = 0.055
@export var use_scene_bounds: bool = false
@export_group("Contents")
@export var contents_data: BaggageContentsData

var find_item_scene: PackedScene = preload("res://scenes/items/find_item.tscn")
var live_items: Dictionary = {}
var _is_docked: bool = false
var _allow_player: bool = true
var _suitcase: RigidBody3D

const BAG_BOUNDS: Dictionary = {
	"duck_bag": [Vector3(0.354, 0.114, 0.214), Vector3(0.0, 0.039, 0.0), 0.055],
	"travel_duffel": [Vector3(0.332, 0.180, 0.232), Vector3(0.0, 0.038, 0.0), 0.025],
	"metal_case": [Vector3(0.324, 0.098, 0.268), Vector3(0.0, 0.041, 0.0), 0.018],
	"leather_trunk": [Vector3(0.468, 0.190, 0.324), Vector3(0.0, 0.039, 0.0), 0.025],
	"spinner_suitcase": [Vector3(0.344, 0.120, 0.520), Vector3(0.0, 0.099, 0.0), 0.055],
}


func _ready() -> void:
	_suitcase = get_parent() as RigidBody3D
	if contents_data == null:
		contents_data = BaggageContentsData.new()


func set_bag_kind(kind: String) -> void:
	bag_kind = kind
	var bounds: Array = BAG_BOUNDS.get(kind, [])
	if not bounds.is_empty():
		compartment_size = bounds[0]
		compartment_offset = bounds[1]
		corner_radius = bounds[2]


func is_long_z() -> bool: return bag_kind == "spinner_suitcase"


func on_docked(allow_player: bool = true) -> void:
	_is_docked = true
	_allow_player = allow_player
	if contents_data == null:
		contents_data = BaggageContentsData.new()
	if contents_data.is_generated and not contents_data.awaiting_first_open:
		_spawn_saved_items()


func on_lid_first_opened() -> void:
	if not _is_docked:
		return
	ensure_manifest().awaiting_first_open = false
	_spawn_saved_items()
	contents_changed.emit()


func ensure_manifest() -> BaggageContentsData:
	if contents_data == null:
		contents_data = BaggageContentsData.new()
	if not contents_data.is_generated:
		contents_data.awaiting_first_open = true
		_generate_initial_contents()
	return contents_data


func on_undocked() -> void:
	_is_docked = false
	if contents_data == null:
		return
	if _suitcase is BaggageBase:
		(_suitcase as BaggageBase).contents_data = contents_data
	for item_obj: Variant in live_items.values().duplicate():
		var item: FindItem = item_obj as FindItem
		if not is_instance_valid(item):
			continue
		if is_point_inside(item.global_position):
			contents_data.add_or_update_record(item.item_id, global_transform.affine_inverse() * item.global_transform, false)
			item.queue_free()
		else:
			contents_data.set_removed(item.item_id, true)
			if is_ancestor_of(item):
				var pose: Transform3D = item.global_transform
				item.reparent(_suitcase.get_parent() if _suitcase != null else get_tree().current_scene)
				item.global_transform = pose
	live_items.clear()


func is_point_inside(global_pt: Vector3) -> bool:
	var p: Vector3 = to_local(global_pt)
	return absf(p.x - compartment_offset.x) <= compartment_size.x * 0.5 + 0.06 \
		and absf(p.z - compartment_offset.z) <= maxf(compartment_size.z * 0.5 + 0.06, 0.38) \
		and p.y >= compartment_offset.y - 0.20 and p.y <= compartment_offset.y + 0.50


func _generate_initial_contents() -> void:
	contents_data.is_generated = true
	var items: Array[FindItemData] = _starter_practice_items()
	if items.is_empty():
		items = FindItemRegistry.pick_items_for_bag(bag_kind)
	if _suitcase != null and _suitcase.has_method("get_special_find"):
		var special_find: StringName = _suitcase.call("get_special_find")
		if not special_find.is_empty():
			items[0] = FindItemRegistry.get_item_data(special_find)
	var poses: Array[Transform3D] = _calculate_item_poses(items, compartment_offset.y)
	for i: int in range(items.size()):
		contents_data.add_or_update_record(items[i].id, poses[i], false)


func _starter_practice_items() -> Array[FindItemData]:
	var items: Array[FindItemData] = []
	if _suitcase == null or not _suitcase.is_in_group(&"tutorial_starter"):
		return items
	var economy: DirectiveEconomy = get_node_or_null("/root/Directives") as DirectiveEconomy
	if economy == null:
		return items
	var entries: Array[ContrabandEntry] = economy.get_board_entries(1)
	if entries.is_empty():
		return items
	items.append(FindItemRegistry.get_item_data(entries[0].item_id))
	var candidates: Array[StringName] = [&"travel_mug", &"folded_scarf"]
	candidates.append_array(FindItemRegistry.ALL_ITEM_IDS)
	for id: StringName in candidates:
		var data: FindItemData = FindItemRegistry.get_item_data(id)
		if not economy.is_item_prohibited(id) and not items.has(data):
			items.append(data)
		if items.size() == 3:
			break
	return items


func _spawn_saved_items() -> void:
	for slot: BaggageSlotRecord in contents_data.get_active_records():
		if live_items.has(slot.item_id) and is_instance_valid(live_items[slot.item_id]):
			continue
		var data: FindItemData = FindItemRegistry.get_item_data(slot.item_id)
		var instance: FindItem = find_item_scene.instantiate() as FindItem if data != null else null
		if instance == null:
			continue
		add_child(instance)
		instance.setup_item(data)
		instance.transform = slot.local_transform
		if not _allow_player:
			instance.collision_layer = 0
			instance.collision_mask = 0
			instance.grip_area.set_deferred("collision_layer", 0)
		instance.source_baggage = _suitcase
		instance.freeze = true
		live_items[slot.item_id] = instance


func _calculate_item_poses(items: Array[FindItemData], floor_y: float) -> Array[Transform3D]:
	return BaggagePacker.calculate_item_poses(items, bag_kind, compartment_size, compartment_offset, corner_radius, floor_y)


func _calculate_slot_poses(count: int, floor_y: float) -> Array[Transform3D]:
	var dummy_items: Array[FindItemData] = []
	for _i: int in range(count):
		var dummy := FindItemData.new()
		dummy.collision_size = Vector3(0.10, 0.05, 0.10)
		dummy.collision_center = Vector3(0.0, 0.025, 0.0)
		dummy_items.append(dummy)
	return _calculate_item_poses(dummy_items, floor_y)


func put_item_inside(item: FindItem) -> void:
	if not is_instance_valid(item):
		return
	var global_pose: Transform3D = item.global_transform
	if item.get_parent() != self:
		item.reparent(self)
	var local_pose: Transform3D = global_transform.affine_inverse() * global_pose
	var data: FindItemData = item.item_data
	var placement: BaggageItemPlacement = data.get_baggage_placement(bag_kind) if data != null else null
	var b: Basis = local_pose.basis.orthonormalized()
	var ext: Vector3 = BaggagePacker.get_half_extents_in_basis(data, b)
	if data != null and ext.y * 2.0 > compartment_size.y + 0.004:
		b = BaggagePacker.get_item_natural_basis(data, bag_kind, is_long_z())
		ext = BaggagePacker.get_half_extents_in_basis(data, b)
		local_pose.basis = b
	var rot_center: Vector3 = b * (data.collision_center if data != null else Vector3.ZERO)
	var geom_center: Vector3 = local_pose.origin + rot_center
	var margin: Vector2 = placement.wall_margin if placement != null else BaggagePacker.DEFAULT_WALL_MARGIN
	var floor_off: float = placement.floor_offset_y if placement != null else 0.0
	var clamped_xz: Vector2 = BaggagePacker.clamp_center_to_cavity(
		Vector2(geom_center.x - compartment_offset.x, geom_center.z - compartment_offset.z),
		Vector2(ext.x, ext.z),
		maxf(0.01, compartment_size.x * 0.5 - margin.x),
		maxf(0.01, compartment_size.z * 0.5 - margin.y),
		corner_radius
	)
	local_pose.origin = Vector3(compartment_offset.x + clamped_xz.x, compartment_offset.y + floor_off + ext.y, compartment_offset.z + clamped_xz.y) - rot_center
	item.transform = local_pose
	_settle_item_physics(item)
	item.source_baggage = _suitcase
	live_items[item.item_id] = item
	contents_data.add_or_update_record(item.item_id, local_pose, false)
	item_put_inside.emit(item)
	contents_changed.emit()


func update_item_pose(item: FindItem) -> void:
	if is_instance_valid(item) and live_items.has(item.item_id):
		contents_data.add_or_update_record(item.item_id, item.transform, false)
		contents_changed.emit()


func put_item_outside(item: FindItem, target_parent: Node, target_global_transform: Transform3D) -> void:
	if not is_instance_valid(item):
		return
	contents_data.set_removed(item.item_id, true)
	live_items.erase(item.item_id)
	if target_parent != null:
		item.reparent(target_parent)
	item.global_transform = target_global_transform
	_settle_item_physics(item)
	item_taken_out.emit(item)
	contents_changed.emit()


func _settle_item_physics(item: FindItem) -> void:
	item.freeze = true
	item.collision_layer = 2
	item.collision_mask = 7
	item.linear_velocity = Vector3.ZERO
	item.angular_velocity = Vector3.ZERO
	item.play_drop()
