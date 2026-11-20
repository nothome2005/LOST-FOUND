extends SceneTree

const SANDBOX_SCENE: String = "res://_DevTest/_debug_sandbox.tscn"

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	# Load sandbox EXACTLY as F6 does (no script properties modified!)
	var sandbox: Node3D = load(SANDBOX_SCENE).instantiate()
	root.add_child(sandbox)
	current_scene = sandbox

	# Wait for ready and frames
	for i in range(15):
		await process_frame

	var main: Node3D = sandbox.get_node("Main")
	var aircraft: An225Mriya = main.get_node("Aircraft")
	var hold: Node3D = aircraft.get_node("CargoHoldBags")

	print("Hold child count: ", hold.get_child_count())
	for c in hold.get_children():
		print("  Hold child: ", c.name, " (class: %s)" % c.get_class())
		if c is CargoVolume:
			var cv: CargoVolume = c as CargoVolume
			print("    CargoVolume dimensions: ", cv.dimensions)
			print("    CargoVolume total slots: ", cv.get_total_slot_count())
			print("    CargoVolume manifested: ", cv.get_manifested_node_count())
			print("    CargoVolume virtual: ", cv.get_virtual_slot_count())
			var mm_cont: Node3D = cv.get_node_or_null("VirtualMultiMeshes")
			if mm_cont != null:
				print("    VirtualMultiMeshes visible: ", mm_cont.visible)
				for mmi in mm_cont.get_children():
					if mmi is MultiMeshInstance3D:
						print("      %s: count=%d, visible=%s, aabb=%s" % [
							mmi.name, mmi.multimesh.instance_count, mmi.visible, str(mmi.get_aabb())
						])

	sandbox.queue_free()
	quit(0)
