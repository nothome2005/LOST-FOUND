extends SceneTree


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for path: String in [
		"res://assets/3d/environment/hangar_roof/hangar_roof.glb",
		"res://assets/3d/environment/hangar_wall/hangar_wall.glb",
		"res://assets/3d/environment/chainlink_fence/chainlink_fence.glb",
		"res://assets/3d/environment/background_hangar/background_hangar.glb",
	]:
		var packed: PackedScene = load(path)
		var root: Node = packed.instantiate()
		print("== " + path)
		for node: Node in root.find_children("*", "MeshInstance3D", true, false):
			var mesh_instance: MeshInstance3D = node
			var names: Array[String] = []
			for surface: int in range(mesh_instance.mesh.get_surface_count()):
				var material: Material = mesh_instance.mesh.surface_get_material(surface)
				names.append(material.resource_name if material != null else "<null>")
			print(node.get_path(), " | ", mesh_instance.mesh.get_surface_count(), " | ", ", ".join(names))
		root.free()
	quit()
