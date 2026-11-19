extends SceneTree
## Lists per-mesh world AABBs of the baggage tug to locate stray geometry.


func _initialize() -> void:
	var packed: PackedScene = load("res://assets/3d/props/baggage_tug/baggage_tug.glb")
	var instance: Node3D = packed.instantiate()
	root.add_child(instance)
	var stack: Array[Node] = [instance]
	while stack.size() > 0:
		var node: Node = stack.pop_back()
		if node is Node3D:
			var node3d: Node3D = node
			print("NODE ", node3d.name, " t=", node3d.transform)
		if node is MeshInstance3D:
			var mesh_instance: MeshInstance3D = node
			var box: AABB = mesh_instance.global_transform * mesh_instance.get_aabb()
			print(mesh_instance.name, " pos=", box.position, " size=", box.size)
		stack.append_array(node.get_children())
	root.remove_child(instance)
	instance.free()
	quit()