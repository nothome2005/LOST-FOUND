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

	var mmis: Array[MultiMeshInstance3D] = vol.get_multimesh_instances()
	for i in range(mmis.size()):
		var mmi: MultiMeshInstance3D = mmis[i]
		print("MMI[%d] get_aabb(): %s, custom_aabb: %s" % [i, str(mmi.get_aabb()), str(mmi.custom_aabb)])

	sandbox.queue_free()
	quit(0)
