class_name CargoGrid
extends RefCounted

## Manages 3D voxel grid data, SlotData definitions, and BFS air-distance calculation for CargoVolume.

enum SlotState {
	VIRTUAL = 0,         ## Pure data in memory; no node exists in the scene tree.
	FROZEN_SUPPORT = 1,  ## Manifested proxy in freeze mode (supporting layer & visual block).
	ACTIVE_FRONT = 2,    ## Manifested proxy in active dynamic mode (Luggage layer, full physics).
	EXCAVATED = 3,       ## Vacated by player / removed from volume; air cell.
}

## Internal lightweight data container for each slot in the 3D volume.
class SlotData extends RefCounted:
	var coord: Vector3i
	var local_transform: Transform3D
	var scene_index: int = 0
	var color: Color = Color.WHITE
	var sticker_index: int = -1
	var tag_index: int = -1
	var tag_mount: int = 0
	var shipment_seed: int = 0
	var state: SlotState = SlotState.VIRTUAL
	var active_node: RigidBody3D = null
	var dist_from_air: int = 999
	var multimesh_idx: int = -1

var dimensions: Vector3i = Vector3i.ZERO
var slots: Array = []  # 3D: [x][y][z] -> SlotData


func is_valid_coord(coord: Vector3i) -> bool:
	return coord.x >= 0 and coord.x < dimensions.x and \
		   coord.y >= 0 and coord.y < dimensions.y and \
		   coord.z >= 0 and coord.z < dimensions.z


func get_slot(coord: Vector3i) -> SlotData:
	if not is_valid_coord(coord):
		return null
	return slots[coord.x][coord.y][coord.z]


func generate(dims: Vector3i, spacing: Vector3, offset: Vector3, jitter: Vector3, yaw_deg: float, tilt_deg: float, gen_seed: int, scene_count: int) -> void:
	dimensions = dims
	slots.clear()
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	if gen_seed != 0:
		rng.seed = gen_seed
	else:
		rng.randomize()

	for x: int in range(dimensions.x):
		var x_slice: Array = []
		for y: int in range(dimensions.y):
			var y_slice: Array = []
			for z: int in range(dimensions.z):
				var slot: SlotData = SlotData.new()
				slot.coord = Vector3i(x, y, z)
				slot.state = SlotState.VIRTUAL

				var base_pos: Vector3 = offset + Vector3(
					(x - (dimensions.x - 1) * 0.5) * spacing.x,
					y * spacing.y + spacing.y * 0.5,
					z * spacing.z + spacing.z * 0.5
				)

				var j: Vector3 = Vector3(
					rng.randf_range(-jitter.x, jitter.x),
					rng.randf_range(-jitter.y, jitter.y),
					rng.randf_range(-jitter.z, jitter.z)
				)
				var yaw: float = deg_to_rad(rng.randf_range(-yaw_deg, yaw_deg))
				var pitch: float = deg_to_rad(rng.randf_range(-tilt_deg, tilt_deg))
				var roll: float = deg_to_rad(rng.randf_range(-tilt_deg, tilt_deg))

				var basis: Basis = Basis.from_euler(Vector3(pitch, yaw, roll))
				slot.local_transform = Transform3D(basis, base_pos + j)

				slot.scene_index = rng.randi() % scene_count
				slot.color = pick_color(slot.scene_index, rng)
				slot.sticker_index = rng.randi() % 8 if rng.randf() < 0.35 else -1
				slot.tag_index = rng.randi() % 6 if rng.randf() < 0.55 else -1
				slot.tag_mount = rng.randi() % 2
				slot.shipment_seed = rng.randi_range(1, 0x7fffffff)

				y_slice.append(slot)
			x_slice.append(y_slice)
		slots.append(x_slice)


func compute_bfs_distances() -> void:
	var queue: Array[Vector3i] = []
	var visited: Dictionary = {}

	for x: int in range(dimensions.x):
		for y: int in range(dimensions.y):
			for z: int in range(dimensions.z):
				var slot: SlotData = slots[x][y][z]
				if slot.state == SlotState.EXCAVATED:
					slot.dist_from_air = 0
					queue.append(slot.coord)
					visited[slot.coord] = 0
				else:
					slot.dist_from_air = 999

	for x: int in range(dimensions.x):
		for y: int in range(dimensions.y):
			var slot_0: SlotData = slots[x][y][0]
			if slot_0.state != SlotState.EXCAVATED:
				slot_0.dist_from_air = 1
				queue.append(Vector3i(x, y, 0))
				visited[Vector3i(x, y, 0)] = 1

	var directions: Array[Vector3i] = [
		Vector3i(1, 0, 0), Vector3i(-1, 0, 0),
		Vector3i(0, 1, 0), Vector3i(0, -1, 0),
		Vector3i(0, 0, 1), Vector3i(0, 0, -1)
	]

	var head: int = 0
	while head < queue.size():
		var current_coord: Vector3i = queue[head]
		head += 1
		var current_dist: int = visited[current_coord]

		for dir: Vector3i in directions:
			var next_coord: Vector3i = current_coord + dir
			if not is_valid_coord(next_coord):
				continue
			var next_slot: SlotData = slots[next_coord.x][next_coord.y][next_coord.z]
			if next_slot.state == SlotState.EXCAVATED:
				continue
			var new_dist: int = current_dist + 1
			if not visited.has(next_coord) or new_dist < visited[next_coord]:
				visited[next_coord] = new_dist
				next_slot.dist_from_air = new_dist
				queue.append(next_coord)


func clear() -> void:
	slots.clear()


static func pick_color(scene_index: int, rng: RandomNumberGenerator) -> Color:
	var category: BaggagePalette.Category = BaggagePalette.Category.POLYMER
	match scene_index:
		0: category = BaggagePalette.Category.POLYMER
		1: category = BaggagePalette.Category.FABRIC
		2: category = BaggagePalette.Category.FABRIC
		3: category = BaggagePalette.Category.LEATHER
		4: category = BaggagePalette.Category.METAL

	var palette: Array[Color]
	match category:
		BaggagePalette.Category.FABRIC: palette = BaggagePalette.PALETTE_FABRIC
		BaggagePalette.Category.LEATHER: palette = BaggagePalette.PALETTE_LEATHER
		BaggagePalette.Category.POLYMER: palette = BaggagePalette.PALETTE_POLYMER
		BaggagePalette.Category.METAL: palette = BaggagePalette.PALETTE_LEATHER

	if palette.is_empty():
		return Color.WHITE
	return palette[rng.randi() % palette.size()]
