extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var ok: bool = true
	for id: StringName in [&"toilet_paper", &"gold_bar", &"grass_block"]:
		if not FindItemRegistry.ALL_ITEM_IDS.has(id):
			push_error("Missing from ALL_ITEM_IDS: %s" % String(id))
			ok = false
		var data: FindItemData = FindItemRegistry.get_item_data(id)
		if data == null or data.model_path.is_empty():
			push_error("Invalid FindItemData for: %s" % String(id))
			ok = false
			continue
		var packed: PackedScene = load(data.model_path) as PackedScene
		if packed == null:
			push_error("Failed to load GLB: %s" % data.model_path)
			ok = false
			continue
		var inst: Node3D = packed.instantiate() as Node3D
		var aabb: AABB = _calc_aabb(inst)
		inst.queue_free()
		print("%s | display='%s' | value=%d | rarity=%d | tres_size=%s | glb_size=%s | tres_center=%s | glb_center=%s" % [
			String(id), data.display_name, data.base_value, data.rarity,
			str(data.collision_size), str(aabb.size),
			str(data.collision_center), str(aabb.get_center())
		])
	for bag_kind: String in ["duck_bag", "travel_duffel", "metal_case", "leather_trunk", "spinner_suitcase"]:
		var picked: Array[FindItemData] = FindItemRegistry.pick_items_for_bag(bag_kind, 4)
		if picked.size() != 4:
			push_error("pick_items_for_bag failed for %s" % bag_kind)
			ok = false
	quit(0 if ok else 1)

func _calc_aabb(node: Node3D, xform: Transform3D = Transform3D.IDENTITY) -> AABB:
	var result: AABB = AABB()
	var has_aabb: bool = false
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		var local_aabb: AABB = xform * (node as MeshInstance3D).mesh.get_aabb()
		result = local_aabb
		has_aabb = true
	for child: Node in node.get_children():
		if child is Node3D:
			var child_aabb: AABB = _calc_aabb(child as Node3D, xform * (child as Node3D).transform)
			if child_aabb.size != Vector3.ZERO:
				result = child_aabb if not has_aabb else result.merge(child_aabb)
				has_aabb = true
	return result
