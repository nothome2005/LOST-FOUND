class_name BaggageCompartment
extends Node3D

const FindItem = preload("res://scenes/items/find_item.gd")
const BaggageContentsData = preload("res://scripts/resources/baggage_contents_data.gd")
const BaggageSlotRecord = preload("res://scripts/resources/baggage_slot_record.gd")
const FindItemRegistry = preload("res://scripts/resources/find_item_registry.gd")
const FindItemData = preload("res://scripts/resources/find_item_data.gd")

## Manages the physical presence and persistent packing layout of items inside baggage.
## Items are physically present ONLY when the baggage is placed on the workbench.
## Implements tailored zero-clipping placement and alignment with bag lining and walls.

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
var _allow_player: bool = true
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
			compartment_size = Vector3(0.38, 0.10, 0.236)
			compartment_offset = Vector3(0.0, 0.05, 0.0)
		"travel_duffel":
			compartment_size = Vector3(0.50, 0.12, 0.260)
			compartment_offset = Vector3(0.0, 0.05, 0.0)
		"metal_case":
			compartment_size = Vector3(0.428, 0.09, 0.284)
			compartment_offset = Vector3(0.0, 0.05, 0.0)
		"leather_trunk":
			compartment_size = Vector3(0.538, 0.14, 0.310)
			compartment_offset = Vector3(0.0, 0.08, 0.0)
		"spinner_suitcase":
			compartment_size = Vector3(0.32, 0.10, 0.50)
			compartment_offset = Vector3(0.0, 0.06, 0.0)


## Reports whether the bag's primary long axis is Z (spinner suitcase) rather than X (duffel/trunk/etc.).
func is_long_z() -> bool:
	return bag_kind == "spinner_suitcase"


## Called when the suitcase is placed on the workbench.
func on_docked(allow_player: bool = true) -> void:
	_is_docked = true
	_allow_player = allow_player
	if contents_data == null:
		contents_data = BaggageContentsData.new()
	if contents_data.is_generated and not contents_data.awaiting_first_open:
		_spawn_saved_items()


## Called when the lid is first opened on the workbench.
func on_lid_first_opened() -> void:
	if not _is_docked:
		return
	ensure_manifest().awaiting_first_open = false
	_spawn_saved_items()
	contents_changed.emit()


## Generates the same manifest used by both manual inspection and the analyzer.
func ensure_manifest() -> BaggageContentsData:
	if contents_data == null:
		contents_data = BaggageContentsData.new()
	if not contents_data.is_generated:
		contents_data.awaiting_first_open = true
		_generate_initial_contents()
	return contents_data


## Called when the suitcase is picked up from the workbench.
## Despawns all physical items currently inside so they do not exist while carried.
func on_undocked() -> void:
	_is_docked = false
	if contents_data == null:
		return
	if _suitcase is BaggageBase:
		(_suitcase as BaggageBase).contents_data = contents_data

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
	if _suitcase.has_method("get_special_find"):
		var special_find: StringName = _suitcase.call("get_special_find")
		if not special_find.is_empty():
			items[0] = FindItemRegistry.get_item_data(special_find)
	var count: int = items.size()
	
	# Layout slot positions on the bottom lining with tailored collision fit & zero clipping
	var floor_y: float = compartment_offset.y
	var poses: Array[Transform3D] = _calculate_item_poses(items, floor_y)
	
	for i: int in range(count):
		var item_data: FindItemData = items[i]
		var pose: Transform3D = poses[i]
		contents_data.add_or_update_record(item_data.id, pose, false)
	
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
		if not _allow_player:
			instance.collision_layer = 0
			instance.collision_mask = 0
			instance.grip_area.set_deferred("collision_layer", 0)
		instance.source_baggage = _suitcase
		instance.freeze = true
		live_items[slot.item_id] = instance


## Computes the bottom offset of an item in a given orientation basis,
## so its lowest collision vertex touches the lining without sinking or floating.
func _get_bottom_offset_in_basis(item_data: FindItemData, b: Basis) -> float:
	return _get_half_extents_in_basis(item_data, b).y


## Computes transformed horizontal half-extents in the given orientation basis along X, Y, Z.
func _get_half_extents_in_basis(item_data: FindItemData, b: Basis) -> Vector3:
	if item_data == null:
		return Vector3(0.05, 0.05, 0.05)
	var hs: Vector3 = item_data.collision_size * 0.5
	var hx: float = absf(b.x.x) * hs.x + absf(b.y.x) * hs.y + absf(b.z.x) * hs.z
	var hy: float = absf(b.x.y) * hs.x + absf(b.y.y) * hs.y + absf(b.z.y) * hs.z
	var hz: float = absf(b.x.z) * hs.x + absf(b.y.z) * hs.z + absf(b.z.z) * hs.z
	return Vector3(hx, hy, hz)


## Computes the item's natural resting orientation tailored to the bag's orientation.
func _get_item_natural_basis(item_data: FindItemData, long_z: bool) -> Basis:
	if item_data == null:
		return Basis.IDENTITY
	
	var id: StringName = item_data.id
	match id:
		&"water_bottle", &"travel_mug":
			# Cylindrical items lying flat: align along the bag's long axis
			if long_z:
				return Basis(Vector3.RIGHT, PI * 0.5) # Length along Z
			else:
				return Basis(Vector3.FORWARD, PI * 0.5) # Length along X
		&"travel_umbrella", &"flashlight", &"wristwatch":
			# Long along Z in model space: in wide bags, rotate 90 deg yaw to align along X
			if long_z:
				return Basis.IDENTITY
			else:
				return Basis(Vector3.UP, PI * 0.5)
		&"alarm_clock":
			# Lying face-up for easy dial inspection
			return Basis(Vector3.RIGHT, -PI * 0.5)
		&"toy_duck", &"toy_train", &"ski_gloves":
			# In wide bags, orient sideways to minimize depth footprint
			if long_z:
				return Basis.IDENTITY
			else:
				return Basis(Vector3.UP, PI * 0.5)
		_:
			var rot: Vector3 = item_data.natural_rotation_deg
			if rot != Vector3.ZERO:
				return Basis.from_euler(Vector3(deg_to_rad(rot.x), deg_to_rad(rot.y), deg_to_rad(rot.z)))
			return Basis.IDENTITY


## Calculates tailored, collision-free slot poses on the lining for the given items.
func _calculate_item_poses(items: Array[FindItemData], floor_y: float) -> Array[Transform3D]:
	var count: int = items.size()
	if count == 0:
		return []
	
	var long_z: bool = is_long_z()
	var safe_x: float = compartment_size.x * 0.5 - 0.008
	var safe_z: float = compartment_size.z * 0.5 - 0.008

	var bases: Array[Basis] = []
	var extents_list: Array[Vector3] = []

	# Determine each item's natural resting basis and extents
	for i: int in range(count):
		var data: FindItemData = items[i]
		var natural_basis: Basis = _get_item_natural_basis(data, long_z)
		
		# Tasteful organic human placement tilt (±1 degree)
		var jitter_yaw: float = randf_range(-0.015, 0.015)
		var item_basis: Basis = Basis(Vector3.UP, jitter_yaw) * natural_basis
		bases.append(item_basis)
		extents_list.append(_get_half_extents_in_basis(data, item_basis))

	var centers: Array[Vector2] = []
	centers.resize(count)

	match count:
		1:
			centers[0] = Vector2.ZERO
		2:
			if long_z:
				var z0: float = -safe_z + extents_list[0].z + 0.008
				var z1: float = safe_z - extents_list[1].z - 0.008
				centers[0] = Vector2(-0.02, z0)
				centers[1] = Vector2(0.02, z1)
			else:
				var x0: float = -safe_x + extents_list[0].x + 0.008
				var x1: float = safe_x - extents_list[1].x - 0.008
				centers[0] = Vector2(x0, -0.02)
				centers[1] = Vector2(x1, 0.02)
		3:
			if long_z:
				var z0: float = -safe_z + extents_list[0].z + 0.008
				var z2: float = safe_z - extents_list[2].z - 0.008
				var z1: float = (z0 + z2) * 0.5
				var xs: float = minf(safe_x * 0.45, 0.05)
				centers[0] = Vector2(-xs, z0)
				centers[1] = Vector2(xs, z1)
				centers[2] = Vector2(-xs, z2)
			elif bag_kind == "duck_bag":
				# Deepest item on left (alone), remaining 2 items in right column (front and rear)
				var idxs: Array[int] = [0, 1, 2]
				idxs.sort_custom(func(a: int, b: int) -> bool:
					return extents_list[a].z > extents_list[b].z
				)
				var i_deep: int = idxs[0]
				var i_rear: int = idxs[1]
				var i_front: int = idxs[2]
				
				var x_left: float = -safe_x + extents_list[i_deep].x + 0.006
				var x_right: float = safe_x - maxf(extents_list[i_rear].x, extents_list[i_front].x) - 0.006
				var z_rear: float = -safe_z + extents_list[i_rear].z + 0.006
				var z_front: float = safe_z - extents_list[i_front].z - 0.006
				
				centers[i_deep] = Vector2(x_left, 0.0)
				centers[i_rear] = Vector2(x_right, z_rear)
				centers[i_front] = Vector2(x_right, z_front)
			else:
				var x0: float = -safe_x + extents_list[0].x + 0.008
				var x2: float = safe_x - extents_list[2].x - 0.008
				var x1: float = (x0 + x2) * 0.5
				var zs: float = minf(safe_z * 0.5, 0.045)
				centers[0] = Vector2(x0, -zs)
				centers[1] = Vector2(x1, zs)
				centers[2] = Vector2(x2, -zs)
		_:
			if long_z:
				# 4 items in long_z bag (spinner): spread along Z with alternating X
				var z0: float = -safe_z + extents_list[0].z + 0.008
				var z3: float = safe_z - extents_list[3].z - 0.008
				var z1: float = z0 + (z3 - z0) * 0.333
				var z2: float = z0 + (z3 - z0) * 0.666
				var xs: float = minf(safe_x * 0.45, 0.055)
				centers[0] = Vector2(-xs, z0)
				centers[1] = Vector2(xs, z1)
				centers[2] = Vector2(-xs, z2)
				centers[3] = Vector2(xs, z3)
			elif bag_kind == "duck_bag" or bag_kind == "travel_duffel":
				# 2x2 with optimal pairing
				var idxs: Array[int] = [0, 1, 2, 3]
				if bag_kind == "travel_duffel":
					idxs.sort_custom(func(a: int, b: int) -> bool:
						return extents_list[a].x > extents_list[b].x
					)
					var i_w1: int = idxs[0] # widest (e.g. umbrella) -> Rear Left
					var i_w2: int = idxs[1] # 2nd widest (e.g. bottle) -> Front Left
					var i_c1: int = idxs[2] # 3rd widest (e.g. gloves) -> Front Right
					var i_c2: int = idxs[3] # 4th widest (e.g. souvenir) -> Rear Right
					
					var x_left: float = -safe_x + maxf(extents_list[i_w1].x, extents_list[i_w2].x) + 0.005
					var x_right: float = safe_x - maxf(extents_list[i_c1].x, extents_list[i_c2].x) - 0.005
					var z_rear: float = -safe_z + maxf(extents_list[i_w1].z, extents_list[i_c2].z) + 0.005
					var z_front: float = safe_z - maxf(extents_list[i_w2].z, extents_list[i_c1].z) - 0.005
					
					centers[i_w1] = Vector2(x_left, z_rear)
					centers[i_w2] = Vector2(x_left, z_front)
					centers[i_c2] = Vector2(x_right, z_rear)
					centers[i_c1] = Vector2(x_right, z_front)
				else:
					idxs.sort_custom(func(a: int, b: int) -> bool:
						return extents_list[a].z > extents_list[b].z
					)
					var i_ld: int = idxs[0]
					var i_ls: int = idxs[3]
					var i_rd: int = idxs[1]
					var i_rs: int = idxs[2]
					
					var x_left: float = -safe_x + maxf(extents_list[i_ld].x, extents_list[i_ls].x) + 0.005
					var x_right: float = safe_x - maxf(extents_list[i_rd].x, extents_list[i_rs].x) - 0.005
					var z_rear_l: float = -safe_z + extents_list[i_ld].z + 0.005
					var z_front_l: float = safe_z - extents_list[i_ls].z - 0.005
					var z_rear_r: float = -safe_z + extents_list[i_rd].z + 0.005
					var z_front_r: float = safe_z - extents_list[i_rs].z - 0.005
					
					centers[i_ld] = Vector2(x_left, z_rear_l)
					centers[i_ls] = Vector2(x_left, z_front_l)
					centers[i_rd] = Vector2(x_right, z_rear_r)
					centers[i_rs] = Vector2(x_right, z_front_r)
			else:
				var x0: float = -safe_x + extents_list[0].x + 0.008
				var x3: float = safe_x - extents_list[3].x - 0.008
				var x1: float = x0 + (x3 - x0) * 0.333
				var x2: float = x0 + (x3 - x0) * 0.666
				var zs: float = minf(safe_z * 0.45, 0.045)
				centers[0] = Vector2(x0, -zs)
				centers[1] = Vector2(x1, zs)
				centers[2] = Vector2(x2, -zs)
				centers[3] = Vector2(x3, zs)

	# Clamping
	for i: int in range(count):
		var ext: Vector3 = extents_list[i]
		var mx: float = maxf(0.002, safe_x - ext.x)
		var mz: float = maxf(0.002, safe_z - ext.z)
		centers[i].x = clampf(centers[i].x, -mx, mx)
		centers[i].y = clampf(centers[i].y, -mz, mz)

	# Overlap relaxation: iteratively separate any items whose footprints intersect
	for iter: int in range(32):
		for i: int in range(count):
			for j: int in range(i + 1, count):
				var delta: Vector2 = centers[j] - centers[i]
				var req_x: float = extents_list[i].x + extents_list[j].x + 0.008
				var req_z: float = extents_list[i].z + extents_list[j].z + 0.008
				var overlap_x: float = req_x - absf(delta.x)
				var overlap_z: float = req_z - absf(delta.y)
				
				if overlap_x > 0.0 and overlap_z > 0.0:
					if overlap_x < overlap_z:
						var push_x: float = overlap_x * 0.55
						var s_x: float = 1.0 if delta.x >= 0.0 else -1.0
						centers[j].x += s_x * push_x
						centers[i].x -= s_x * push_x
					else:
						var push_z: float = overlap_z * 0.55
						var s_z: float = 1.0 if delta.y >= 0.0 else -1.0
						centers[j].y += s_z * push_z
						centers[i].y -= s_z * push_z
						
					var mxi: float = maxf(0.002, safe_x - extents_list[i].x)
					var mzi: float = maxf(0.002, safe_z - extents_list[i].z)
					centers[i].x = clampf(centers[i].x, -mxi, mxi)
					centers[i].y = clampf(centers[i].y, -mzi, mzi)

					var mxj: float = maxf(0.002, safe_x - extents_list[j].x)
					var mzj: float = maxf(0.002, safe_z - extents_list[j].z)
					centers[j].x = clampf(centers[j].x, -mxj, mxj)
					centers[j].y = clampf(centers[j].y, -mzj, mzj)

	var result: Array[Transform3D] = []
	for i: int in range(count):
		var b: Basis = bases[i]
		var hy: float = extents_list[i].y
		var y_pos: float = floor_y + hy
		result.append(Transform3D(b, Vector3(centers[i].x, y_pos, centers[i].y)))

	return result


## Legacy compatibility wrapper for calculating layout poses with a simple count.
func _calculate_slot_poses(count: int, floor_y: float) -> Array[Transform3D]:
	var dummy_items: Array[FindItemData] = []
	for i: int in range(count):
		var dummy: FindItemData = FindItemData.new()
		dummy.collision_size = Vector3(0.10, 0.05, 0.10)
		dummy.collision_center = Vector3(0.0, 0.025, 0.0)
		dummy_items.append(dummy)
	return _calculate_item_poses(dummy_items, floor_y)


## Puts an item into the compartment, snapping it cleanly to the lining and updating saved layout.
func put_item_inside(item: FindItem) -> void:
	if not is_instance_valid(item):
		return
	var global_pose: Transform3D = item.global_transform
	if item.get_parent() != self:
		item.reparent(self)
	
	var local_pose: Transform3D = global_transform.affine_inverse() * global_pose
	
	# Snap Y to lining floor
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


## Updates the recorded pose of an item that was rotated or moved while staying inside the compartment.
func update_item_pose(item: FindItem) -> void:
	if not is_instance_valid(item) or not live_items.has(item.item_id):
		return
	contents_data.add_or_update_record(item.item_id, item.transform, false)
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
