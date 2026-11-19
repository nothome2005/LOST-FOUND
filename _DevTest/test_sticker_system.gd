extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	print("==================================================")
	print("TEST: Baggage Sticker GPU-Instanced System")
	print("==================================================")
	var failures: int = 0

	var mat: Material = load("res://resources/materials/baggage/baggage_sticker.tres") as Material
	if mat == null:
		printerr("FAIL: Could not load baggage_sticker.tres")
		failures += 1
		quit(1)
		return
	print("PASS: Loaded baggage_sticker.tres")

	# Test QuadMesh with sticker material
	var quad := QuadMesh.new()
	quad.material = mat
	quad.size = Vector2(0.11, 0.11)
	quad.orientation = PlaneMesh.FACE_Y

	# Spawn 6 instances with different stickers
	var instances: Array[MeshInstance3D] = []
	for i in range(8):
		var mi := MeshInstance3D.new()
		mi.mesh = quad
		mi.set_instance_shader_parameter("sticker_index", i)
		mi.set_instance_shader_parameter("sticker_visible", 1.0)
		root.add_child(mi)
		instances.append(mi)

		var read_idx = mi.get_instance_shader_parameter("sticker_index")
		var read_vis = mi.get_instance_shader_parameter("sticker_visible")
		if read_idx != i or read_vis != 1.0:
			printerr("FAIL: Instance %d parameter mismatch (idx=%s, vis=%s)" % [i, read_idx, read_vis])
			failures += 1
		else:
			print("PASS: Sticker %d instance uniform verified" % i)

	for mi: MeshInstance3D in instances:
		mi.queue_free()

	print("\n==================================================")
	if failures == 0:
		print("ALL STICKER TESTS PASSED!")
	else:
		printerr("FAILED WITH %d ERRORS!" % failures)
	print("==================================================")
	quit(0 if failures == 0 else 1)
