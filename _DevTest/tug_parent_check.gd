extends SceneTree
func _init() -> void:
	var packed: PackedScene = load("res://assets/3d/props/baggage_tug/baggage_tug.glb")
	var instance: Node3D = packed.instantiate()
	root.add_child(instance)
	for name in ["TubShell", "HoodShell", "SteeringWheelMesh"]:
		var n: Node3D = instance.find_child(name, true, false)
		print(name, " parent=", n.get_parent().name, " global_o=", n.global_transform.origin, " local_o=", n.transform.origin)
	root.remove_child(instance)
	instance.free()
	quit()
