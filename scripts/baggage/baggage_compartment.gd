class_name BaggageCompartment
extends Node3D

const FindItem = preload("res://scenes/items/find_item.gd")
const BaggageContentsData = preload("res://scripts/resources/baggage_contents_data.gd")
const BaggageSlotRecord = preload("res://scripts/resources/baggage_slot_record.gd")
const BaggageItemPlacement = preload("res://scripts/resources/baggage_item_placement.gd")
const FindItemRegistry = preload("res://scripts/resources/find_item_registry.gd")
const FindItemData = preload("res://scripts/resources/find_item_data.gd")

## Manages the physical presence and persistent packing layout of items inside baggage.
## Items are physically present ONLY when the baggage is placed on the workbench.
## Uses per-item, per-baggage BaggageItemPlacement resources for exact floor contact,
## rounded-wall containment, and zero-clipping alignment.

signal contents_changed
signal item_taken_out(item: FindItem)
signal item_put_inside(item: FindItem)

@export_group("Compartment Cavity")
## Baggage type identifier ("duck_bag", "travel_duffel", "metal_case", "leather_trunk", "spinner_suitcase").
@export var bag_kind: String = "spinner_suitcase"
## Clear interior box dimensions (width X, max item height Y, depth Z) in meters.
@export var compartment_size: Vector3 = Vector3(0.344, 0.120, 0.520)
## Local origin offset of the compartment floor center relative to the baggage root.
@export var compartment_offset: Vector3 = Vector3(0.0, 0.099, 0.0)
## Interior horizontal corner radius in meters for rounded-rectangle wall containment.
@export_range(0.0, 0.12, 0.002, "suffix:m") var corner_radius: float = 0.055
## When true, preserves cavity bounds configured in the scene Inspector instead of overwriting on _ready().
@export var use_scene_bounds: bool = false

@export_group("Contents")
## Persistent contents manifest for this baggage instance.
@export var contents_data: BaggageContentsData

## Preloaded find item scene used for instantiation.
var find_item_scene: PackedScene = preload("res://scenes/items/find_item.tscn")

## Maps item_id -> currently spawned FindItem node.
var live_items: Dictionary = {}
var _is_docked: bool = false
var _allow_player: bool = true
var _suitcase: RigidBody3D

const MIN_ITEM_GAP: float = 0.008
const DEFAULT_WALL_MARGIN: Vector2 = Vector2(0.008, 0.008)


func _ready() -> void:
	_suitcase = get_parent() as RigidBody3D
	if contents_data == null:
		contents_data = BaggageContentsData.new()


## Configures calibrated compartment dimensions based on the bag kind.
func set_bag_kind(kind: String) -> void:
	bag_kind = kind
	match kind:
		"duck_bag":
			compartment_size = Vector3(0.354, 0.114, 0.214)
			compartment_offset = Vector3(0.0, 0.039, 0.0)
			corner_radius = 0.055
		"travel_duffel":
			compartment_size = Vector3(0.332, 0.180, 0.232)
			compartment_offset = Vector3(0.0, 0.038, 0.0)
			corner_radius = 0.025
		"metal_case":
			compartment_size = Vector3(0.324, 0.098, 0.268)
			compartment_offset = Vector3(0.0, 0.041, 0.0)
			corner_radius = 0.018
		"leather_trunk":
			compartment_size = Vector3(0.468, 0.190, 0.324)
			compartment_offset = Vector3(0.0, 0.039, 0.0)
			corner_radius = 0.025
		"spinner_suitcase":
			compartment_size = Vector3(0.344, 0.120, 0.520)
			compartment_offset = Vector3(0.0, 0.099, 0.0)
			corner_radius = 0.055


## Reports whether the bag's primary long axis is Z (spinner suitcase) rather than X.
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

	var items_to_process: Array = live_items.values().duplicate()
	for item_obj: Variant in items_to_process:
		var item: FindItem = item_obj as FindItem
		if not is_instance_valid(item):
			continue
		if is_point_inside(item.global_position):
			var local_pose: Transform3D = global_transform.affine_inverse() * item.global_transform
			contents_data.add_or_update_record(item.item_id, local_pose, false)
			item.queue_free()
		else:
			contents_data.set_removed(item.item_id, true)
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
	if _suitcase != null and _suitcase.has_method("get_special_find"):
		var special_find: StringName = _suitcase.call("get_special_find")
		if not special_find.is_empty():
			items[0] = FindItemRegistry.get_item_data(special_find)
	var count: int = items.size()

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


## Computes the bottom offset of an item in a given orientation basis.
func _get_bottom_offset_in_basis(item_data: FindItemData, b: Basis) -> float:
	return _get_half_extents_in_basis(item_data, b).y


## Computes transformed AABB half-extents in the given orientation basis along X, Y, Z.
func _get_half_extents_in_basis(item_data: FindItemData, b: Basis) -> Vector3:
	if item_data == null:
		return Vector3(0.05, 0.05, 0.05)
	var hs: Vector3 = item_data.collision_size * 0.5
	var hx: float = absf(b.x.x) * hs.x + absf(b.y.x) * hs.y + absf(b.z.x) * hs.z
	var hy: float = absf(b.x.y) * hs.x + absf(b.y.y) * hs.y + absf(b.z.y) * hs.z
	var hz: float = absf(b.x.z) * hs.x + absf(b.y.z) * hs.y + absf(b.z.z) * hs.z
	return Vector3(hx, hy, hz)


## Returns the individual BaggageItemPlacement configured for this item in the current bag_kind.
func _get_item_placement(item_data: FindItemData) -> BaggageItemPlacement:
	if item_data == null:
		return null
	return item_data.get_baggage_placement(bag_kind)


## Computes the item's resting orientation basis from its per-baggage BaggageItemPlacement.
func _get_item_natural_basis(item_data: FindItemData, long_z: bool) -> Basis:
	if item_data == null:
		return Basis.IDENTITY

	var placement: BaggageItemPlacement = _get_item_placement(item_data)
	if placement != null:
		var r: Vector3 = placement.rotation_deg
		return Basis.from_euler(Vector3(deg_to_rad(r.x), deg_to_rad(r.y), deg_to_rad(r.z)))

	# Fallback for unconfigured/dummy items: use natural_rotation_deg and align long horizontal axis
	var rot: Vector3 = item_data.natural_rotation_deg
	var base: Basis = Basis.IDENTITY
	if rot != Vector3.ZERO:
		base = Basis.from_euler(Vector3(deg_to_rad(rot.x), deg_to_rad(rot.y), deg_to_rad(rot.z)))
	var ext: Vector3 = _get_half_extents_in_basis(item_data, base)
	if long_z and ext.x > ext.z * 1.15:
		return Basis(Vector3.UP, PI * 0.5) * base
	if not long_z and ext.z > ext.x * 1.15:
		return Basis(Vector3.UP, PI * 0.5) * base
	return base


## Clamps an item's geometric XZ center inside the bag's rounded-rectangle inner cavity.
func _clamp_center_to_cavity(center_xz: Vector2, ext_xz: Vector2, half_x: float, half_z: float, radius: float) -> Vector2:
	var max_x: float = maxf(0.0, half_x - ext_xz.x)
	var max_z: float = maxf(0.0, half_z - ext_xz.y)
	var cx: float = clampf(center_xz.x, -max_x, max_x)
	var cz: float = clampf(center_xz.y, -max_z, max_z)

	var eff_r: float = clampf(radius, 0.0, minf(half_x, half_z))
	if eff_r > 0.001:
		var arc_cx: float = maxf(0.0, half_x - eff_r)
		var arc_cz: float = maxf(0.0, half_z - eff_r)
		var ox: float = absf(cx) + ext_xz.x
		var oz: float = absf(cz) + ext_xz.y
		if ox > arc_cx and oz > arc_cz:
			var dx: float = ox - arc_cx
			var dz: float = oz - arc_cz
			var dist: float = sqrt(dx * dx + dz * dz)
			if dist > eff_r and dist > 0.0001:
				var push: float = dist - eff_r + 0.001
				var sx: float = 1.0 if cx >= 0.0 else -1.0
				var sz: float = 1.0 if cz >= 0.0 else -1.0
				var new_abs_x: float = maxf(0.0, absf(cx) - (dx / dist) * push)
				var new_abs_z: float = maxf(0.0, absf(cz) - (dz / dist) * push)
				cx = sx * minf(new_abs_x, max_x)
				cz = sz * minf(new_abs_z, max_z)

	return Vector2(cx, cz)


## Computes the preferred geometric XZ anchor for an item according to its wall_alignment rule.
func _get_preferred_anchor(
	wall_alignment: String,
	ext_xz: Vector2,
	avail_x: float,
	avail_z: float,
	long_z: bool,
	long_wall_side: int
) -> Vector2:
	var side_sign: float = -1.0 if (long_wall_side % 2 == 0) else 1.0
	match wall_alignment:
		"center":
			return Vector2.ZERO
		"rear_wall":
			return Vector2(0.0, -(avail_z - ext_xz.y))
		"front_wall":
			return Vector2(0.0, avail_z - ext_xz.y)
		"left_wall":
			return Vector2(-(avail_x - ext_xz.x), 0.0)
		"right_wall":
			return Vector2(avail_x - ext_xz.x, 0.0)
		"along_long_wall":
			if long_z:
				return Vector2(side_sign * (avail_x - ext_xz.x), 0.0)
			return Vector2(0.0, side_sign * (avail_z - ext_xz.y))
		_:
			return Vector2.ZERO


## Computes total pairwise AABB overlap penalty between a candidate position and already-placed items.
func _compute_overlap_score(
	cand: Vector2,
	ext_xz: Vector2,
	placed_indices: Array[int],
	centers: Array[Vector2],
	extents_list: Array[Vector3]
) -> float:
	var penalty: float = 0.0
	for p_idx: int in placed_indices:
		var delta: Vector2 = cand - centers[p_idx]
		var req_x: float = ext_xz.x + extents_list[p_idx].x + MIN_ITEM_GAP
		var req_z: float = ext_xz.y + extents_list[p_idx].z + MIN_ITEM_GAP
		var ox: float = req_x - absf(delta.x)
		var oz: float = req_z - absf(delta.y)
		if ox > 0.0 and oz > 0.0:
			penalty += minf(ox, oz) * 100.0 + ox * oz * 400.0
	return penalty


## Calculates tailored, collision-free slot poses on the lining for the given items.
func _calculate_item_poses(items: Array[FindItemData], floor_y: float) -> Array[Transform3D]:
	var count: int = items.size()
	if count == 0:
		return []

	var long_z: bool = is_long_z()
	var bases: Array[Basis] = []
	var extents_list: Array[Vector3] = []
	var avail_list: Array[Vector2] = []
	var floor_offsets: Array[float] = []
	var alignments: Array[String] = []
	var pos_offsets: Array[Vector2] = []

	for i: int in range(count):
		var data: FindItemData = items[i]
		var placement: BaggageItemPlacement = _get_item_placement(data)
		var natural_basis: Basis = _get_item_natural_basis(data, long_z)

		var jitter_deg: float = placement.yaw_jitter_deg if placement != null else 1.5
		var jitter_rad: float = deg_to_rad(randf_range(-jitter_deg, jitter_deg))
		var item_basis: Basis = (Basis(Vector3.UP, jitter_rad) * natural_basis).orthonormalized()
		bases.append(item_basis)
		extents_list.append(_get_half_extents_in_basis(data, item_basis))

		var margin: Vector2 = placement.wall_margin if placement != null else DEFAULT_WALL_MARGIN
		var ax: float = maxf(0.01, compartment_size.x * 0.5 - margin.x)
		var az: float = maxf(0.01, compartment_size.z * 0.5 - margin.y)
		avail_list.append(Vector2(ax, az))
		floor_offsets.append(placement.floor_offset_y if placement != null else 0.0)
		alignments.append(placement.wall_alignment if placement != null else "auto")
		pos_offsets.append(placement.position_offset_xz if placement != null else Vector2.ZERO)

	var centers: Array[Vector2] = []
	centers.resize(count)

	if count == 1:
		var ext0: Vector2 = Vector2(extents_list[0].x, extents_list[0].z)
		var pref0: Vector2 = _get_preferred_anchor(alignments[0], ext0, avail_list[0].x, avail_list[0].y, long_z, 0) + pos_offsets[0]
		centers[0] = _clamp_center_to_cavity(pref0, ext0, avail_list[0].x, avail_list[0].y, corner_radius)
	else:
		# Place largest-footprint items first so smaller wall-aligned items tuck cleanly beside them
		var order: Array[int] = []
		for i: int in range(count):
			order.append(i)
		order.sort_custom(func(a: int, b: int) -> bool:
			var area_a: float = extents_list[a].x * extents_list[a].z
			var area_b: float = extents_list[b].x * extents_list[b].z
			return area_a > area_b
		)

		var placed: Array[int] = []
		var long_wall_counter: int = 0

		for idx: int in order:
			var ext_xz: Vector2 = Vector2(extents_list[idx].x, extents_list[idx].z)
			var ax: float = avail_list[idx].x
			var az: float = avail_list[idx].y
			var align: String = alignments[idx]
			var pref: Vector2 = _get_preferred_anchor(align, ext_xz, ax, az, long_z, long_wall_counter) + pos_offsets[idx]
			if align == "along_long_wall":
				long_wall_counter += 1
			pref = _clamp_center_to_cavity(pref, ext_xz, ax, az, corner_radius)

			# Build candidate positions: preferred wall anchor + wall edges + interior grid
			var candidates: Array[Vector2] = [pref]
			if align == "along_long_wall":
				var alt_pref: Vector2 = _get_preferred_anchor(align, ext_xz, ax, az, long_z, long_wall_counter) + pos_offsets[idx]
				candidates.append(_clamp_center_to_cavity(alt_pref, ext_xz, ax, az, corner_radius))

			var max_x: float = maxf(0.0, ax - ext_xz.x)
			var max_z: float = maxf(0.0, az - ext_xz.y)
			var steps_x: int = 7 if max_x > 0.012 else 1
			var steps_z: int = 7 if max_z > 0.012 else 1
			for sx: int in range(steps_x):
				var fx: float = 0.0 if steps_x == 1 else lerpf(-max_x, max_x, float(sx) / float(steps_x - 1))
				for sz: int in range(steps_z):
					var fz: float = 0.0 if steps_z == 1 else lerpf(-max_z, max_z, float(sz) / float(steps_z - 1))
					candidates.append(_clamp_center_to_cavity(Vector2(fx, fz), ext_xz, ax, az, corner_radius))

			var best_pos: Vector2 = pref
			var best_score: float = INF
			for cand: Vector2 in candidates:
				var score: float = _compute_overlap_score(cand, ext_xz, placed, centers, extents_list)
				if align != "auto":
					score += cand.distance_to(pref) * 1.4
				else:
					# Encourage balanced spread away from already-placed items
					var min_neighbor_dist: float = 1.0
					for p_idx: int in placed:
						min_neighbor_dist = minf(min_neighbor_dist, cand.distance_to(centers[p_idx]))
					score -= min_neighbor_dist * 0.35
					score += cand.length() * 0.08
				# Mild preference to clear the center strap buckle in spinner_suitcase
				if bag_kind == "spinner_suitcase" and cand.length() < 0.04:
					score += 0.04
				if score < best_score:
					best_score = score
					best_pos = cand

			# Last-resort 90 deg yaw fallback if an extreme 4-large-item combo still overlaps
			if best_score > 0.5 and items[idx] != null:
				var alt_basis: Basis = (Basis(Vector3.UP, PI * 0.5) * bases[idx]).orthonormalized()
				var alt_ext3: Vector3 = _get_half_extents_in_basis(items[idx], alt_basis)
				var alt_ext_xz: Vector2 = Vector2(alt_ext3.x, alt_ext3.z)
				if alt_ext_xz.x <= ax and alt_ext_xz.y <= az:
					var alt_max_x: float = maxf(0.0, ax - alt_ext_xz.x)
					var alt_max_z: float = maxf(0.0, az - alt_ext_xz.y)
					var alt_best_pos: Vector2 = best_pos
					var alt_best_score: float = best_score
					for sx: int in range(5):
						var fx: float = lerpf(-alt_max_x, alt_max_x, float(sx) / 4.0)
						for sz: int in range(5):
							var fz: float = lerpf(-alt_max_z, alt_max_z, float(sz) / 4.0)
							var cand: Vector2 = _clamp_center_to_cavity(Vector2(fx, fz), alt_ext_xz, ax, az, corner_radius)
							var sc: float = _compute_overlap_score(cand, alt_ext_xz, placed, centers, extents_list) + 0.05
							if sc < alt_best_score:
								alt_best_score = sc
								alt_best_pos = cand
					if alt_best_score + 0.2 < best_score:
						bases[idx] = alt_basis
						extents_list[idx] = alt_ext3
						best_pos = alt_best_pos

			centers[idx] = best_pos
			placed.append(idx)

		# Final overlap relaxation + rounded-cavity clamping pass
		for _iter: int in range(32):
			var any_overlap: bool = false
			for i: int in range(count):
				for j: int in range(i + 1, count):
					var delta: Vector2 = centers[j] - centers[i]
					var req_x: float = extents_list[i].x + extents_list[j].x + MIN_ITEM_GAP
					var req_z: float = extents_list[i].z + extents_list[j].z + MIN_ITEM_GAP
					var overlap_x: float = req_x - absf(delta.x)
					var overlap_z: float = req_z - absf(delta.y)
					if overlap_x > 0.0 and overlap_z > 0.0:
						any_overlap = true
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

						centers[i] = _clamp_center_to_cavity(
							centers[i], Vector2(extents_list[i].x, extents_list[i].z),
							avail_list[i].x, avail_list[i].y, corner_radius
						)
						centers[j] = _clamp_center_to_cavity(
							centers[j], Vector2(extents_list[j].x, extents_list[j].z),
							avail_list[j].x, avail_list[j].y, corner_radius
						)
			if not any_overlap:
				break

	# Convert geometric AABB centers into node origins by subtracting rotated collision_center
	var result: Array[Transform3D] = []
	for i: int in range(count):
		var b: Basis = bases[i]
		var data: FindItemData = items[i]
		var local_center: Vector3 = data.collision_center if data != null else Vector3.ZERO
		var geom_center: Vector3 = Vector3(
			compartment_offset.x + centers[i].x,
			floor_y + floor_offsets[i] + extents_list[i].y,
			compartment_offset.z + centers[i].y
		)
		var origin: Vector3 = geom_center - (b * local_center)
		result.append(Transform3D(b, origin))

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


## Puts an item into the compartment, snapping it flush to the lining and clamping inside walls.
func put_item_inside(item: FindItem) -> void:
	if not is_instance_valid(item):
		return
	var global_pose: Transform3D = item.global_transform
	if item.get_parent() != self:
		item.reparent(self)

	var local_pose: Transform3D = global_transform.affine_inverse() * global_pose
	var data: FindItemData = item.item_data
	var placement: BaggageItemPlacement = _get_item_placement(data)
	var b: Basis = local_pose.basis.orthonormalized()
	var ext: Vector3 = _get_half_extents_in_basis(data, b)

	# If the player drops a tall upright item (e.g. standing bottle) into a shallow bag, lay it flat naturally
	if data != null and ext.y * 2.0 > compartment_size.y + 0.004:
		b = _get_item_natural_basis(data, is_long_z())
		ext = _get_half_extents_in_basis(data, b)
		local_pose.basis = b

	var local_center: Vector3 = data.collision_center if data != null else Vector3.ZERO
	var rot_center: Vector3 = b * local_center
	var geom_center: Vector3 = local_pose.origin + rot_center

	var margin: Vector2 = placement.wall_margin if placement != null else DEFAULT_WALL_MARGIN
	var floor_off: float = placement.floor_offset_y if placement != null else 0.0
	var avail_x: float = maxf(0.01, compartment_size.x * 0.5 - margin.x)
	var avail_z: float = maxf(0.01, compartment_size.z * 0.5 - margin.y)

	var rel_xz: Vector2 = Vector2(geom_center.x - compartment_offset.x, geom_center.z - compartment_offset.z)
	var clamped_xz: Vector2 = _clamp_center_to_cavity(rel_xz, Vector2(ext.x, ext.z), avail_x, avail_z, corner_radius)

	var final_geom_center: Vector3 = Vector3(
		compartment_offset.x + clamped_xz.x,
		compartment_offset.y + floor_off + ext.y,
		compartment_offset.z + clamped_xz.y
	)
	local_pose.origin = final_geom_center - rot_center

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
