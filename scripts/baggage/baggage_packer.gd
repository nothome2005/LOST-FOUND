class_name BaggagePacker
extends RefCounted

## Pure geometric layout solver for placing FindItem instances inside a rounded-rectangle baggage cavity.

const FindItemData = preload("res://scripts/resources/find_item_data.gd")
const BaggageItemPlacement = preload("res://scripts/resources/baggage_item_placement.gd")

const MIN_ITEM_GAP: float = 0.008
const DEFAULT_WALL_MARGIN: Vector2 = Vector2(0.008, 0.008)


static func get_half_extents_in_basis(item_data: FindItemData, b: Basis) -> Vector3:
	if item_data == null:
		return Vector3(0.05, 0.05, 0.05)
	var hs: Vector3 = item_data.collision_size * 0.5
	return Vector3(
		absf(b.x.x) * hs.x + absf(b.y.x) * hs.y + absf(b.z.x) * hs.z,
		absf(b.x.y) * hs.x + absf(b.y.y) * hs.y + absf(b.z.y) * hs.z,
		absf(b.x.z) * hs.x + absf(b.y.z) * hs.y + absf(b.z.z) * hs.z
	)


static func get_item_natural_basis(item_data: FindItemData, bag_kind: String, long_z: bool) -> Basis:
	if item_data == null:
		return Basis.IDENTITY
	var placement: BaggageItemPlacement = item_data.get_baggage_placement(bag_kind)
	if placement != null:
		var r: Vector3 = placement.rotation_deg
		return Basis.from_euler(Vector3(deg_to_rad(r.x), deg_to_rad(r.y), deg_to_rad(r.z)))

	var rot: Vector3 = item_data.natural_rotation_deg
	var base: Basis = Basis.IDENTITY if rot == Vector3.ZERO else Basis.from_euler(Vector3(deg_to_rad(rot.x), deg_to_rad(rot.y), deg_to_rad(rot.z)))
	var ext: Vector3 = get_half_extents_in_basis(item_data, base)
	if (long_z and ext.x > ext.z * 1.15) or (not long_z and ext.z > ext.x * 1.15):
		return Basis(Vector3.UP, PI * 0.5) * base
	return base


static func clamp_center_to_cavity(center_xz: Vector2, ext_xz: Vector2, half_x: float, half_z: float, radius: float) -> Vector2:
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
				cx = sx * minf(maxf(0.0, absf(cx) - (dx / dist) * push), max_x)
				cz = sz * minf(maxf(0.0, absf(cz) - (dz / dist) * push), max_z)

	return Vector2(cx, cz)


static func get_preferred_anchor(
	wall_alignment: String,
	ext_xz: Vector2,
	avail_x: float,
	avail_z: float,
	long_z: bool,
	long_wall_side: int
) -> Vector2:
	var side_sign: float = -1.0 if (long_wall_side % 2 == 0) else 1.0
	match wall_alignment:
		"rear_wall":
			return Vector2(0.0, -(avail_z - ext_xz.y))
		"front_wall":
			return Vector2(0.0, avail_z - ext_xz.y)
		"left_wall":
			return Vector2(-(avail_x - ext_xz.x), 0.0)
		"right_wall":
			return Vector2(avail_x - ext_xz.x, 0.0)
		"along_long_wall":
			return Vector2(side_sign * (avail_x - ext_xz.x), 0.0) if long_z else Vector2(0.0, side_sign * (avail_z - ext_xz.y))
		_:
			return Vector2.ZERO


static func compute_overlap_score(
	cand: Vector2,
	ext_xz: Vector2,
	placed_indices: Array[int],
	centers: Array[Vector2],
	extents_list: Array[Vector3]
) -> float:
	var penalty: float = 0.0
	for p_idx: int in placed_indices:
		var delta: Vector2 = cand - centers[p_idx]
		var ox: float = (ext_xz.x + extents_list[p_idx].x + MIN_ITEM_GAP) - absf(delta.x)
		var oz: float = (ext_xz.y + extents_list[p_idx].z + MIN_ITEM_GAP) - absf(delta.y)
		if ox > 0.0 and oz > 0.0:
			penalty += minf(ox, oz) * 100.0 + ox * oz * 400.0
	return penalty


static func calculate_item_poses(
	items: Array[FindItemData],
	bag_kind: String,
	compartment_size: Vector3,
	compartment_offset: Vector3,
	corner_radius: float,
	floor_y: float
) -> Array[Transform3D]:
	var count: int = items.size()
	if count == 0:
		return []

	var long_z: bool = bag_kind == "spinner_suitcase"
	var bases: Array[Basis] = []
	var extents_list: Array[Vector3] = []
	var avail_list: Array[Vector2] = []
	var floor_offsets: Array[float] = []
	var alignments: Array[String] = []
	var pos_offsets: Array[Vector2] = []

	for data: FindItemData in items:
		var placement: BaggageItemPlacement = data.get_baggage_placement(bag_kind) if data != null else null
		var natural_basis: Basis = get_item_natural_basis(data, bag_kind, long_z)
		var jitter_deg: float = placement.yaw_jitter_deg if placement != null else 1.5
		var item_basis: Basis = (Basis(Vector3.UP, deg_to_rad(randf_range(-jitter_deg, jitter_deg))) * natural_basis).orthonormalized()
		bases.append(item_basis)
		extents_list.append(get_half_extents_in_basis(data, item_basis))
		var margin: Vector2 = placement.wall_margin if placement != null else DEFAULT_WALL_MARGIN
		avail_list.append(Vector2(maxf(0.01, compartment_size.x * 0.5 - margin.x), maxf(0.01, compartment_size.z * 0.5 - margin.y)))
		floor_offsets.append(placement.floor_offset_y if placement != null else 0.0)
		alignments.append(placement.wall_alignment if placement != null else "auto")
		pos_offsets.append(placement.position_offset_xz if placement != null else Vector2.ZERO)

	var centers: Array[Vector2] = []
	centers.resize(count)

	if count == 1:
		var ext0: Vector2 = Vector2(extents_list[0].x, extents_list[0].z)
		var pref0: Vector2 = get_preferred_anchor(alignments[0], ext0, avail_list[0].x, avail_list[0].y, long_z, 0) + pos_offsets[0]
		centers[0] = clamp_center_to_cavity(pref0, ext0, avail_list[0].x, avail_list[0].y, corner_radius)
	else:
		var order: Array[int] = []
		for i: int in range(count):
			order.append(i)
		order.sort_custom(func(a: int, b: int) -> bool:
			return (extents_list[a].x * extents_list[a].z) > (extents_list[b].x * extents_list[b].z)
		)

		var placed: Array[int] = []
		var long_wall_counter: int = 0
		for idx: int in order:
			var ext_xz: Vector2 = Vector2(extents_list[idx].x, extents_list[idx].z)
			var ax: float = avail_list[idx].x
			var az: float = avail_list[idx].y
			var align: String = alignments[idx]
			var pref: Vector2 = clamp_center_to_cavity(
				get_preferred_anchor(align, ext_xz, ax, az, long_z, long_wall_counter) + pos_offsets[idx],
				ext_xz, ax, az, corner_radius
			)
			if align == "along_long_wall":
				long_wall_counter += 1

			var candidates: Array[Vector2] = [pref]
			if align == "along_long_wall":
				var alt_pref: Vector2 = get_preferred_anchor(align, ext_xz, ax, az, long_z, long_wall_counter) + pos_offsets[idx]
				candidates.append(clamp_center_to_cavity(alt_pref, ext_xz, ax, az, corner_radius))

			var max_x: float = maxf(0.0, ax - ext_xz.x)
			var max_z: float = maxf(0.0, az - ext_xz.y)
			var steps_x: int = 7 if max_x > 0.012 else 1
			var steps_z: int = 7 if max_z > 0.012 else 1
			for sx: int in range(steps_x):
				var fx: float = 0.0 if steps_x == 1 else lerpf(-max_x, max_x, float(sx) / float(steps_x - 1))
				for sz: int in range(steps_z):
					var fz: float = 0.0 if steps_z == 1 else lerpf(-max_z, max_z, float(sz) / float(steps_z - 1))
					candidates.append(clamp_center_to_cavity(Vector2(fx, fz), ext_xz, ax, az, corner_radius))

			var best_pos: Vector2 = pref
			var best_score: float = INF
			for cand: Vector2 in candidates:
				var score: float = compute_overlap_score(cand, ext_xz, placed, centers, extents_list)
				if align != "auto":
					score += cand.distance_to(pref) * 1.4
				else:
					var min_neighbor_dist: float = 1.0
					for p_idx: int in placed:
						min_neighbor_dist = minf(min_neighbor_dist, cand.distance_to(centers[p_idx]))
					score -= min_neighbor_dist * 0.35
					score += cand.length() * 0.08
				if bag_kind == "spinner_suitcase" and cand.length() < 0.04:
					score += 0.04
				if score < best_score:
					best_score = score
					best_pos = cand

			if best_score > 0.5 and items[idx] != null:
				var alt_basis: Basis = (Basis(Vector3.UP, PI * 0.5) * bases[idx]).orthonormalized()
				var alt_ext3: Vector3 = get_half_extents_in_basis(items[idx], alt_basis)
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
							var cand: Vector2 = clamp_center_to_cavity(Vector2(fx, fz), alt_ext_xz, ax, az, corner_radius)
							var sc: float = compute_overlap_score(cand, alt_ext_xz, placed, centers, extents_list) + 0.05
							if sc < alt_best_score:
								alt_best_score = sc
								alt_best_pos = cand
					if alt_best_score + 0.2 < best_score:
						bases[idx] = alt_basis
						extents_list[idx] = alt_ext3
						best_pos = alt_best_pos

			centers[idx] = best_pos
			placed.append(idx)

		for _iter: int in range(32):
			var any_overlap: bool = false
			for i: int in range(count):
				for j: int in range(i + 1, count):
					var delta: Vector2 = centers[j] - centers[i]
					var overlap_x: float = (extents_list[i].x + extents_list[j].x + MIN_ITEM_GAP) - absf(delta.x)
					var overlap_z: float = (extents_list[i].z + extents_list[j].z + MIN_ITEM_GAP) - absf(delta.y)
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
						centers[i] = clamp_center_to_cavity(centers[i], Vector2(extents_list[i].x, extents_list[i].z), avail_list[i].x, avail_list[i].y, corner_radius)
						centers[j] = clamp_center_to_cavity(centers[j], Vector2(extents_list[j].x, extents_list[j].z), avail_list[j].x, avail_list[j].y, corner_radius)
			if not any_overlap:
				break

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
		result.append(Transform3D(b, geom_center - (b * local_center)))

	return result
