@tool
extends EditorScenePostImport

## Automatically unwraps UV2 for LightmapGI baking, ensures Static GI mode,
## and splits window glazing surfaces so sunlight passes through during bakes.

const TEXEL_SIZE: float = 0.1
const FALLBACK_TEXEL_SIZE: float = 0.2


func _post_import(scene: Node) -> Object:
	_process_node(scene, scene)
	return scene


func _process_node(node: Node, root_scene: Node) -> void:
	var children: Array[Node] = node.get_children()
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node
		if mi.mesh is ArrayMesh:
			var am: ArrayMesh = _split_glazing_surfaces(mi, mi.mesh as ArrayMesh, root_scene)
			mi.mesh = am
			mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
			if _needs_uv2(am):
				var err: Error = am.lightmap_unwrap(Transform3D.IDENTITY, TEXEL_SIZE)
				if err != OK:
					push_warning("LightmapPostImport: UV2 unwrap at %.2f failed for %s (err %d), retrying at %.2f" % [TEXEL_SIZE, mi.name, err, FALLBACK_TEXEL_SIZE])
					err = am.lightmap_unwrap(Transform3D.IDENTITY, FALLBACK_TEXEL_SIZE)
					if err != OK:
						printerr("LightmapPostImport: Failed to unwrap UV2 for ", mi.name, ": ", err)
			# lightmap_unwrap() rebuilds vertex buffers after importer shadow_mesh generation;
			# clearing shadow_mesh prevents mismatched/corrupted shadow geometry at runtime.
			am.shadow_mesh = null
		else:
			mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
	for child: Node in children:
		_process_node(child, root_scene)


func _is_glazing_surface(am: ArrayMesh, surface_idx: int) -> bool:
	if am.surface_get_name(surface_idx) == "Sunlit glazing":
		return true
	var mat: Material = am.surface_get_material(surface_idx)
	if mat != null:
		if mat.resource_name == "Dusty sunlit glazing":
			return true
		if mat.resource_path.ends_with("hangar_glazing.tres"):
			return true
	return false


func _split_glazing_surfaces(mi: MeshInstance3D, am: ArrayMesh, root_scene: Node) -> ArrayMesh:
	var surface_count: int = am.get_surface_count()
	var glazing_indices: PackedInt32Array = PackedInt32Array()
	var opaque_indices: PackedInt32Array = PackedInt32Array()
	for s: int in range(surface_count):
		if _is_glazing_surface(am, s):
			glazing_indices.append(s)
		else:
			opaque_indices.append(s)
	if glazing_indices.is_empty():
		return am

	var glazing_mesh := ArrayMesh.new()
	for s: int in glazing_indices:
		_copy_surface(am, s, glazing_mesh)

	var parent: Node = mi.get_parent()
	if parent != null:
		var glazing_mi := MeshInstance3D.new()
		glazing_mi.name = mi.name + "Glazing"
		glazing_mi.mesh = glazing_mesh
		glazing_mi.transform = mi.transform
		glazing_mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		glazing_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(glazing_mi)
		glazing_mi.owner = root_scene

	var opaque_mesh := ArrayMesh.new()
	for s: int in opaque_indices:
		_copy_surface(am, s, opaque_mesh)
	return opaque_mesh


func _copy_surface(src: ArrayMesh, surface_idx: int, dst: ArrayMesh) -> void:
	var prim: Mesh.PrimitiveType = src.surface_get_primitive_type(surface_idx)
	var arrays: Array = src.surface_get_arrays(surface_idx)
	var new_idx: int = dst.get_surface_count()
	dst.add_surface_from_arrays(prim, arrays)
	dst.surface_set_material(new_idx, src.surface_get_material(surface_idx))
	dst.surface_set_name(new_idx, src.surface_get_name(surface_idx))


func _needs_uv2(am: ArrayMesh) -> bool:
	var count: int = am.get_surface_count()
	if count == 0:
		return false
	for s: int in range(count):
		var arr: Array = am.surface_get_arrays(s)
		if arr.size() <= Mesh.ARRAY_TEX_UV2 or arr[Mesh.ARRAY_TEX_UV2] == null:
			return true
	return false
