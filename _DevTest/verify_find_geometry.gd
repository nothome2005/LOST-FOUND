extends SceneTree

## Check imported geometry in model space before any suitcase placement is applied.
func _initialize() -> void:
	_audit.call_deferred()


## Compare every imported find with its resource, including the aliases.
func _audit() -> void:
	var failures: int = 0
	var ids: Array[StringName] = FindItemRegistry.get_all_item_ids()
	ids.append_array(FindItemRegistry.SECRET_ITEM_IDS)
	ids.append_array([&"prototype_compass", &"sealed_dispatch"])
	for id: StringName in ids:
		var data: FindItemData = FindItemRegistry.get_item_data(id)
		if not data or not ResourceLoader.exists(data.model_path):
			printerr("Missing model for ", id)
			failures += 1
			continue
		var model: Node3D = (load(data.model_path) as PackedScene).instantiate()
		root.add_child(model)
		var low: Vector3 = Vector3.INF
		var high: Vector3 = -Vector3.INF
		var tris: int = 0
		var invalid: bool = false
		for node: Node in model.find_children("*", "MeshInstance3D", true, false):
			var instance: MeshInstance3D = node as MeshInstance3D
			var mesh: Mesh = instance.mesh
			for surface: int in mesh.get_surface_count():
				var arrays: Array = mesh.surface_get_arrays(surface)
				var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
				var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
				tris += indices.size() / 3
				if arrays[Mesh.ARRAY_TEX_UV] == null or not instance.get_active_material(surface):
					invalid = true
				for vertex: Vector3 in vertices:
					var point: Vector3 = instance.global_transform * vertex
					low = low.min(point)
					high = high.max(point)
					if not point.is_finite():
						invalid = true
		var extent: Vector3 = data.collision_size * 0.5
		var error: Vector3 = (low - data.collision_center + extent).abs().max(
			(high - data.collision_center - extent).abs())
		var mm: float = error[error.max_axis_index()] * 1000.0
		if data.liquid_material and (not model.find_child("BottleGlass") or not model.find_child("BottleLiquid")):
			invalid = true
		if invalid or mm > 0.25 or tris < 1 or tris > 6500:
			failures += 1
			printerr("FAIL ", id, " size=", high-low, " center=", (low+high)*0.5, " invalid=", invalid)
		print("%s tris=%d error_mm=%.3f" % [id, tris, mm])
		model.free()
	print("FIND_AUDIT records=%d failures=%d" % [ids.size(), failures])
	quit(1 if failures else 0)
