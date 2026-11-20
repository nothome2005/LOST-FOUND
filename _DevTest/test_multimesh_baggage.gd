extends SceneTree

const SPINNER_MESH: String = "res://resources/meshes/pile/spinner_suitcase_pile.res"

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var mesh: Mesh = load(SPINNER_MESH) as Mesh
	assert(mesh != null, "Mesh should load")

	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = 100

	for i: int in range(100):
		mm.set_instance_transform(i, Transform3D(Basis(), Vector3(0, float(i) * 0.3, 0)))
		mm.set_instance_custom_data(i, Color(0.9, 0.2, 0.3, 1.0))

	print("Direct test get_instance_transform(1): ", mm.get_instance_transform(1))
	print("Direct test get_instance_custom_data(1): ", mm.get_instance_custom_data(1))
	print("Direct test buffer size: ", mm.buffer.size())
	if mm.buffer.size() > 0:
		print("Direct test buffer[0..15]: ", mm.buffer.slice(0, 16))

	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	mmi.multimesh = mm
	root.add_child(mmi)

	print("MultiMesh created and populated with 100 instances successfully!")
	mmi.queue_free()
	quit(0)
