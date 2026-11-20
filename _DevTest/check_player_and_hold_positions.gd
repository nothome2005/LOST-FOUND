extends SceneTree

const SANDBOX_SCENE: String = "res://_DevTest/_debug_sandbox.tscn"

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var sandbox: Node3D = load(SANDBOX_SCENE).instantiate()
	sandbox.apply_aircraft = true
	sandbox.apply_player = true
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
	var player: Node3D = main.get_node("Player")

	print("Player global_position: ", player.global_position)
	print("Aircraft global_position: ", aircraft.global_position)
	print("Hold global_position: ", hold.global_position)
	print("CargoVolume global_position: ", vol.global_position)

	# Active front bags (Z = 0)
	var slot_0_0_0: CargoVolume.SlotData = vol.get_slot(Vector3i(3, 6, 0))
	if slot_0_0_0.active_node != null:
		print("Front bag (Z = 0) global_position: ", slot_0_0_0.active_node.global_position)

	# Back bags (Z = 59)
	var slot_0_0_59: CargoVolume.SlotData = vol.get_slot(Vector3i(3, 6, 59))
	print("Back bag (Z = 59) local origin: ", slot_0_0_59.local_transform.origin)
	var global_59: Vector3 = vol.global_transform * slot_0_0_59.local_transform.origin
	print("Back bag (Z = 59) global origin: ", global_59)

	sandbox.queue_free()
	quit(0)
