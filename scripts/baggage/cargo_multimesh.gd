class_name CargoMultiMeshRenderer
extends Node3D

## Manages GPU instanced MultiMesh rendering for virtual slots in the CargoVolume core.

var pile_meshes: Array[Mesh] = []

var _multimesh_container: Node3D
var _multimesh_instances: Array[MultiMeshInstance3D] = []
var _virtual_slots_by_mesh: Array[Array] = []


func setup(meshes: Array[Mesh]) -> void:
	pile_meshes = meshes
	if _multimesh_container == null:
		_multimesh_container = Node3D.new()
		_multimesh_container.name = "VirtualMultiMeshes"
		add_child(_multimesh_container)

	if _multimesh_instances.is_empty():
		for i: int in range(pile_meshes.size()):
			var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
			mmi.name = "MultiMesh_%d" % i
			var mm: MultiMesh = MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_custom_data = true
			mm.mesh = pile_meshes[i]
			mmi.multimesh = mm
			_multimesh_container.add_child(mmi)
			VisualStyleApplier.register_luggage_visual(mmi)
			_multimesh_instances.append(mmi)


func update_virtual_multimeshes(grid: CargoGrid, dimensions: Vector3i, slot_spacing: Vector3, origin_offset: Vector3) -> void:
	if _multimesh_instances.is_empty():
		return

	var half_w: float = dimensions.x * slot_spacing.x * 0.5 + 1.0
	var h: float = dimensions.y * slot_spacing.y + 1.0
	var d: float = dimensions.z * slot_spacing.z + 1.0
	var vol_aabb: AABB = AABB(
		origin_offset + Vector3(-half_w, -0.5, -0.5),
		Vector3(half_w * 2.0, h + 1.0, d + 1.0)
	)

	_virtual_slots_by_mesh.clear()
	for i: int in range(pile_meshes.size()):
		var arr: Array[CargoGrid.SlotData] = []
		_virtual_slots_by_mesh.append(arr)

	for x: int in range(dimensions.x):
		for y: int in range(dimensions.y):
			for z: int in range(dimensions.z):
				var slot: CargoGrid.SlotData = grid.slots[x][y][z]
				if slot.state == CargoGrid.SlotState.VIRTUAL:
					if slot.scene_index >= 0 and slot.scene_index < _virtual_slots_by_mesh.size():
						_virtual_slots_by_mesh[slot.scene_index].append(slot)

	for scene_idx: int in range(mini(pile_meshes.size(), _multimesh_instances.size())):
		var slots: Array = _virtual_slots_by_mesh[scene_idx]
		var mmi: MultiMeshInstance3D = _multimesh_instances[scene_idx]
		mmi.custom_aabb = vol_aabb
		mmi.extra_cull_margin = 4.0
		var mm: MultiMesh = mmi.multimesh
		if mm == null:
			continue

		mm.instance_count = slots.size()
		mm.visible_instance_count = slots.size()
		for i: int in range(slots.size()):
			var slot: CargoGrid.SlotData = slots[i]
			slot.multimesh_idx = i
			mm.set_instance_transform(i, slot.local_transform)
			mm.set_instance_custom_data(i, slot.color)


func remove_slot_from_multimesh(slot: CargoGrid.SlotData) -> void:
	var scene_idx: int = slot.scene_index
	if scene_idx < 0 or scene_idx >= _virtual_slots_by_mesh.size():
		return
	var slots: Array = _virtual_slots_by_mesh[scene_idx]
	var idx: int = slot.multimesh_idx
	if idx < 0 or idx >= slots.size():
		return

	var mmi: MultiMeshInstance3D = _multimesh_instances[scene_idx]
	var mm: MultiMesh = mmi.multimesh
	var last_idx: int = slots.size() - 1

	if idx < last_idx:
		var last_slot: CargoGrid.SlotData = slots[last_idx]
		slots[idx] = last_slot
		last_slot.multimesh_idx = idx
		mm.set_instance_transform(idx, last_slot.local_transform)
		mm.set_instance_custom_data(idx, last_slot.color)

	slots.pop_back()
	mm.visible_instance_count = slots.size()
	slot.multimesh_idx = -1


func get_virtual_slot_count() -> int:
	var total: int = 0
	for mmi: MultiMeshInstance3D in _multimesh_instances:
		if is_instance_valid(mmi) and mmi.multimesh != null:
			var vic: int = mmi.multimesh.visible_instance_count
			total += vic if vic >= 0 else mmi.multimesh.instance_count
	return total


func get_multimesh_instances() -> Array[MultiMeshInstance3D]:
	return _multimesh_instances


func cleanup() -> void:
	for mmi: MultiMeshInstance3D in _multimesh_instances:
		if is_instance_valid(mmi) and mmi.multimesh != null:
			mmi.multimesh.instance_count = 0
	_virtual_slots_by_mesh.clear()
