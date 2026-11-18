@tool
extends EditorScenePostImport

## Automatically unwraps UV2 for LightmapGI baking and ensures Static GI mode.

func _post_import(scene: Node) -> Object:
	_process_node(scene)
	return scene

func _process_node(node: Node) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node
		mi.gi_mode = GeometryInstance3D.GI_MODE_STATIC
		if mi.mesh is ArrayMesh:
			var am: ArrayMesh = mi.mesh
			var needs_uv2: bool = true
			if am.get_surface_count() > 0:
				var arr = am.surface_get_arrays(0)
				if arr.size() > Mesh.ARRAY_TEX_UV2 and arr[Mesh.ARRAY_TEX_UV2] != null:
					needs_uv2 = false
			if needs_uv2:
				var err = am.lightmap_unwrap(Transform3D.IDENTITY, 0.2)
				if err != OK:
					printerr("LightmapPostImport: Failed to unwrap UV2 for ", mi.name, ": ", err)
	for child in node.get_children():
		_process_node(child)
