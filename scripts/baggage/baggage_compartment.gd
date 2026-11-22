class_name BaggageCompartment
extends Node3D

const FindItem = preload("res://scenes/items/find_item.gd")
const BaggageContentsData = preload("res://scripts/resources/baggage_contents_data.gd")
const BaggageSlotRecord = preload("res://scripts/resources/baggage_slot_record.gd")
const FindItemRegistry = preload("res://scripts/resources/find_item_registry.gd")
const FindItemData = preload("res://scripts/resources/find_item_data.gd")

## Manages the physical presence and persistent packing layout of items inside baggage.
## Items are physically present ONLY when the baggage is placed on the workbench.

signal contents_changed
signal item_taken_out(item: FindItem)
signal item_put_inside(item: FindItem)

@export var bag_kind: String = "spinner_suitcase"
@export var compartment_size: Vector3 = Vector3(0.34, 0.10, 0.52)
@export var compartment_offset: Vector3 = Vector3(0.0, 0.06, 0.0)
@export var contents_data: BaggageContentsData

## Preloaded find item scene used for instantiation.
var find_item_scene: PackedScene = preload("res://scenes/items/find_item.tscn")

## Maps item_id -> currently spawned FindItem node.
var live_items: Dictionary = {}
var _is_docked: bool = false
var _suitcase: RigidBody3D


func _ready() -> void:
	_suitcase = get_parent() as RigidBody3D
	if contents_data == null:
		contents_data = BaggageContentsData.new()


## Configures compartment dimensions based on the bag kind.
func set_bag_kind(kind: String) -> void:
	bag_kind = kind
	match kind:
		"duck_bag":
			compartment_size = Vector3(0.38, 0.10, 0.26)
			compartment_offset = Vector3(0.0, 0.05, 0.0)
		"travel_duffel":
			compartment_size = Vector3(0.48, 0.14, 0.26)
			compartment_offset = Vector3(0.0, 0.07, 0.0)
		"metal_case":
			compartment_size = Vector3(0.44, 0.09, 0.28)
			compartment_offset = Vector3(0.0, 0.05, 0.0)
		"leather_trunk":
			compartment_size = Vector3(0.54, 0.14, 0.34)
			compartment_offset = Vector3(0.0, 0.08, 0.0)
		"spinner_suitcase":
			compartment_size = Vector3(0.34, 0.10, 0.52)
			compartment_offset = Vector3(0.0, 0.06, 0.0)


## Called when the suitcase is placed on the workbench.
func on_docked() -> void:
	_is_docked = true
	if contents_data == null:
		contents_data = BaggageContentsData.new()
	if contents_data.is_generated:
		_spawn_saved_items()


## Called when the lid is first opened on the workbench.
func on_lid_first_opened() -> void:
	if not _is_docked:
		return
	if contents_data == null:
		contents_data = BaggageContentsData.new()
	if not contents_data.is_generated:
		_generate_initial_contents()


## Called when the suitcase is picked up from the workbench.
## Despawns all physical items currently inside so they do not exist while carried.
func on_undocked() -> void:
	_is_docked = false
	if contents_data == null:
		return

	# Check every live item: if still inside, update stored pose and despawn.
	# If placed outside on the table, mark as removed and keep alive in the world!
	var items_to_process: Array = live_items.values().duplicate()
	for item_obj: Variant in items_to_process:
		var item: FindItem = item_obj as FindItem
		if not is_instance_valid(item):
			continue
		if is_point_inside(item.global_position):
			# Item is still packed inside the baggage
			var local_pose: Transform3D = global_transform.affine_inverse() * item.global_transform
			contents_data.add_or_update_record(item.item_id, local_pose, false)
			item.queue_free()
		else:
			# Item was taken out and remains in the world
			contents_data.set_removed(item.item_id, true)
			# Ensure it is parented outside the suitcase
			if is_ancestor_of(item):
				var world_parent: Node = _suitcase.get_parent() if _suitcase != null else get_tree().current_scene
				var item_pose: Transform3D = item.global_transform
				item.reparent(world_parent)
				item.global_transform = item_pose

	live_items.clear()


## Checks whether a global 3D point is inside or directly above the open compartment cavity.
func is_point_inside(global_pt: Vector3) -> bool:
	var local_pt: Vector3 = to_local(global_pt)
	var rel_x: float = absf(local_pt.x - compartment_offset.x)
	var rel_z: float = absf(local_pt.z - compartment_offset.z)
	var half_w: float = compartment_size.x * 0.5 + 0.06
	var half_d: float = maxf(compartment_size.z * 0.5 + 0.06, 0.38)
	var min_y: float = compartment_offset.y - 0.20
	var max_y: float = compartment_offset.y + 0.50
	return rel_x <= half_w and rel_z <= half_d and local_pt.y >= min_y and local_pt.y <= max_y


## Populates initial contents on first opening and saves layout.
func _generate_initial_contents() -> void:
	contents_data.is_generated = true
	var items: Array[FindItemData] = FindItemRegistry.pick_items_for_bag(bag_kind)
	var count: int = items.size()
	
	# Layout slot positions on the bottom lining
	var floor_y: float = compartment_offset.y
	var poses: Array[Transform3D] = _calculate_slot_poses(count, floor_y)
	
	for i: int in range(count):
		var item_data: FindItemData = items[i]
		var pose: Transform3D = poses[i]
		contents_data.add_or_update_record(item_data.id, pose, false)
	
	_spawn_saved_items()
	contents_changed.emit()


## Spawns physical FindItem instances for all non-removed records.
func _spawn_saved_items() -> void:
	for slot: BaggageSlotRecord in contents_data.get_active_records():
		if live_items.has(slot.item_id) and is_instance_valid(live_items[slot.item_id]):
			continue
		var data: FindItemData = FindItemRegistry.get_item_data(slot.item_id)
		if data == null:
			continue
		var instance: FindItem = find_item_scene.instantiate() as FindItem
		if instance == null:
			continue
		add_child(instance)
		instance.setup_item(data)
		instance.transform = slot.local_transform
		instance.source_baggage = _suitcase
		instance.freeze = true
		live_items[slot.item_id] = instance


## Calculates neat layout poses on the suitcase lining for 1 to 4 items.
func _calculate_slot_poses(count: int, floor_y: float) -> Array[Transform3D]:
	var result: Array[Transform3D] = []
	var half_w: float = compartment_size.x * 0.28
	var half_d: float = compartment_size.z * 0.28
	
	match count:
		1:
			result.append(Transform3D(Basis.IDENTITY, Vector3(0.0, floor_y, 0.0)))
		2:
			result.append(Transform3D(Basis(Vector3.UP, 0.05), Vector3(0.0, floor_y, -half_d)))
			result.append(Transform3D(Basis(Vector3.UP, -0.05), Vector3(0.0, floor_y, half_d)))
		3:
			result.append(Transform3D(Basis(Vector3.UP, 0.1), Vector3(-half_w, floor_y, -half_d * 0.8)))
			result.append(Transform3D(Basis(Vector3.UP, -0.08), Vector3(half_w, floor_y, -half_d * 0.8)))
			result.append(Transform3D(Basis.IDENTITY, Vector3(0.0, floor_y, half_d * 0.8)))
		_:
			result.append(Transform3D(Basis(Vector3.UP, 0.1), Vector3(-half_w, floor_y, -half_d)))
			result.append(Transform3D(Basis(Vector3.UP, -0.1), Vector3(half_w, floor_y, -half_d)))
			result.append(Transform3D(Basis(Vector3.UP, 0.05), Vector3(-half_w, floor_y, half_d)))
			result.append(Transform3D(Basis(Vector3.UP, -0.05), Vector3(half_w, floor_y, half_d)))
	return result


## Puts an item into the compartment, snapping it to the lining and updating saved layout.
func put_item_inside(item: FindItem) -> void:
	if not is_instance_valid(item):
		return
	var global_pose: Transform3D = item.global_transform
	item.reparent(self)
	
	# Keep local orientation, snap Y to lining
	var local_pose: Transform3D = global_transform.affine_inverse() * global_pose
	local_pose.origin.y = compartment_offset.y
	
	# Clamp X and Z inside compartment walls
	var max_x: float = compartment_size.x * 0.5 - 0.03
	var max_z: float = compartment_size.z * 0.5 - 0.03
	local_pose.origin.x = clampf(local_pose.origin.x, -max_x, max_x)
	local_pose.origin.z = clampf(local_pose.origin.z, -max_z, max_z)
	
	item.transform = local_pose
	item.freeze = true
	item.collision_layer = 2
	item.collision_mask = 7
	item.linear_velocity = Vector3.ZERO
	item.angular_velocity = Vector3.ZERO
	item.source_baggage = _suitcase
	live_items[item.item_id] = item
	
	contents_data.add_or_update_record(item.item_id, local_pose, false)
	item.play_drop()
	item_put_inside.emit(item)
	contents_changed.emit()


## Marks an item as removed and reparents it to the workbench/world.
func put_item_outside(item: FindItem, target_parent: Node, target_global_transform: Transform3D) -> void:
	if not is_instance_valid(item):
		return
	contents_data.set_removed(item.item_id, true)
	live_items.erase(item.item_id)
	
	if target_parent != null:
		item.reparent(target_parent)
	item.global_transform = target_global_transform
	item.freeze = true
	item.collision_layer = 2
	item.collision_mask = 7
	item.linear_velocity = Vector3.ZERO
	item.angular_velocity = Vector3.ZERO
	item.play_drop()
	item_taken_out.emit(item)
	contents_changed.emit()
