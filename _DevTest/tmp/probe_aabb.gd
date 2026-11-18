extends SceneTree

func _dump(path: String) -> void:
	var node: Node3D = load(path).instantiate()
	root.add_child(node)
	await process_frame
	for child in node.find_children("*", "MeshInstance3D", true, false):
		var mesh_instance: MeshInstance3D = child
		var aabb: AABB = mesh_instance.get_aabb()
		print(path.get_file(), " | ", node.get_path_to(mesh_instance), " | pos=", mesh_instance.position, " aabb=", aabb)
	node.queue_free()

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	await _dump("res://assets/3d/environment/hangar_wall/hangar_wall.glb")
	await _dump("res://assets/3d/environment/hangar_door/hangar_door.glb")
	await _dump("res://assets/3d/environment/hangar_gable/hangar_gable.glb")
	await _dump("res://assets/3d/environment/hangar_roof/hangar_roof.glb")
	quit()
