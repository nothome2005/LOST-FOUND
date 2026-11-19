extends SceneTree
## Bakes the grass tuft ArrayMesh out of the imported .glb so a MultiMesh can use it.


func _init() -> void:
	var packed: PackedScene = load("res://assets/3d/environment/grass_tuft/grass_tuft.glb")
	var instance: Node = packed.instantiate()
	var mesh_instance: MeshInstance3D = null
	var stack: Array[Node] = [instance]
	while stack.size() > 0 and mesh_instance == null:
		var node: Node = stack.pop_back()
		if node is MeshInstance3D:
			mesh_instance = node
		else:
			stack.append_array(node.get_children())
	if mesh_instance == null:
		print("NO_MESH_FOUND")
	else:
		var mesh: Mesh = mesh_instance.mesh
		print("surfaces=", mesh.get_surface_count())
		print("aabb=", mesh.get_aabb())
		var err: int = ResourceSaver.save(mesh, "res://assets/3d/environment/grass_tuft/grass_tuft_mesh.res")
		print("save_err=", err)
	instance.free()
	quit()