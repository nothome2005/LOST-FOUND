extends SceneTree

func _initialize() -> void:
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = 5

	var t1: Transform3D = Transform3D(Basis.IDENTITY, Vector3(1, 2, 3))
	mm.set_instance_transform(0, t1)
	print("Instance 0 before resize: ", mm.get_instance_transform(0))

	# Now change instance_count
	mm.instance_count = 4
	print("Instance 0 after decrement: ", mm.get_instance_transform(0))

	# Now change instance_count back up
	mm.instance_count = 5
	print("Instance 0 after increment: ", mm.get_instance_transform(0))

	quit(0)
