extends SceneTree

func _initialize() -> void:
	var glb: PackedScene = load("res://assets/3d/baggage/spinner_suitcase/spinner_suitcase.glb")
	var node: Node = glb.instantiate()
	for child in node.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = child as MeshInstance3D
		print("Mesh: ", mi.name)
		for s in range(mi.mesh.get_surface_count()):
			var mat: Material = mi.get_active_material(s)
			if mat is BaseMaterial3D:
				var bm: BaseMaterial3D = mat as BaseMaterial3D
				print("  surface %d: %s | albedo=%s | tex=%s | rough=%f | metal=%f | norm=%s" % [
					s, mat.resource_name, bm.albedo_color,
					bm.albedo_texture.resource_path.get_file() if bm.albedo_texture else "none",
					bm.roughness, bm.metallic,
					bm.normal_texture.resource_path.get_file() if bm.normal_texture else "none"
				])
			else:
				print("  surface %d: %s (class: %s)" % [s, mat.resource_name if mat != null else "null", mat.get_class() if mat != null else "null"])
	node.queue_free()
	quit(0)
