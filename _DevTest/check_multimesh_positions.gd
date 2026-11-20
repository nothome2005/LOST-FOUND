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

	# Front slot (3, 6, 0)
	var slot_0: CargoVolume.SlotData = vol.get_slot(Vector3i(3, 6, 0))
	var bag_0: RigidBody3D = slot_0.active_node
	print("Front slot (3, 6, 0) state: ", slot_0.state)
	print("Front slot (3, 6, 0) local origin: ", slot_0.local_transform.origin)
	if bag_0 != null:
		print("Front bag (3, 6, 0) global_pos: ", bag_0.global_position)

	# Slot directly behind it (3, 6, 1)
	var slot_1: CargoVolume.SlotData = vol.get_slot(Vector3i(3, 6, 1))
	print("Behind slot (3, 6, 1) state: ", slot_1.state)
	print("Behind slot (3, 6, 1) local origin: ", slot_1.local_transform.origin)
	var global_1: Vector3 = vol.global_transform * slot_1.local_transform.origin
	print("Behind slot (3, 6, 1) global origin: ", global_1)

	# Check MultiMesh
	var mmis: Array[MultiMeshInstance3D] = vol.get_multimesh_instances()
	print("MMI count: ", mmis.size())
	for i in range(mmis.size()):
		var mmi: MultiMeshInstance3D = mmis[i]
		print("MMI[%d] visible: %s, count: %d, parent: %s" % [
			i, mmi.visible, mmi.multimesh.instance_count, mmi.get_parent().name
		])

	sandbox.queue_free()
	quit(0)
