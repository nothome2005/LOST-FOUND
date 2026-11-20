extends SceneTree

const SANDBOX_SCENE: String = "res://_DevTest/_debug_sandbox.tscn"

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var sandbox: Node3D = load(SANDBOX_SCENE).instantiate()
	sandbox.apply_aircraft = true
	var aircraft_module: Node = sandbox.get_node("Modules/Aircraft")
	aircraft_module.reveal = true
	aircraft_module.ramp_open = true
	aircraft_module.max_aircraft_baggage = 5000

	root.add_child(sandbox)
	current_scene = sandbox

	for i in range(5):
		await process_frame

	var main: Node3D = sandbox.get_node("Main")
	var aircraft: An225Mriya = main.get_node("Aircraft")
	var hold: Node3D = aircraft.get_node("CargoHoldBags")
	var vol: CargoVolume = hold.get_node("CargoVolume") as CargoVolume

	print("CargoVolume global_position: ", vol.global_position)
	print("Manifested nodes: ", vol.get_manifested_node_count())
	print("Virtual slots: ", vol.get_virtual_slot_count())

	var mmis: Array[MultiMeshInstance3D] = vol.get_multimesh_instances()
	print("MultiMeshInstance3D count: ", mmis.size())
	for i in range(mmis.size()):
		var mmi: MultiMeshInstance3D = mmis[i]
		var mm: MultiMesh = mmi.multimesh
		print("  MMI[%d]: visible=%s, in_tree=%s, count=%d, mesh=%s" % [
			i, mmi.visible, mmi.is_inside_tree(), mm.instance_count, mm.mesh.resource_path
		])
		print("    MMI global_pos: ", mmi.global_position)
		if mm.instance_count > 0:
			var t0: Transform3D = mm.get_instance_transform(0)
			print("    Instance 0 local tr: ", t0)
			var surface_mat: Material = mm.mesh.surface_get_material(0)
			print("    Mesh surface 0 material: ", surface_mat)
			print("    MMI material override: ", mmi.material_override)

	sandbox.queue_free()
	quit(0)
