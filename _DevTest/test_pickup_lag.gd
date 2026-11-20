extends SceneTree

const SANDBOX_SCENE: String = "res://_DevTest/_debug_sandbox.tscn"

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	print("--- Running Pickup Lag Benchmark ---")
	var sandbox: Node3D = load(SANDBOX_SCENE).instantiate()
	sandbox.apply_aircraft = true
	var aircraft_module: Node = sandbox.get_node("Modules/Aircraft")
	aircraft_module.reveal = true
	aircraft_module.ramp_open = true
	aircraft_module.max_aircraft_baggage = 5000

	root.add_child(sandbox)
	current_scene = sandbox

	# Wait 5 frames for everything to settle
	for i in range(5):
		await process_frame

	var main: Node3D = sandbox.get_node("Main")
	var aircraft: An225Mriya = main.get_node("Aircraft")
	var hold: Node3D = aircraft.get_node("CargoHoldBags")
	var vol: CargoVolume = hold.get_node("CargoVolume") as CargoVolume

	# Find an active bag to pick up
	var active_slot: CargoVolume.SlotData = vol.get_slot(Vector3i(3, 4, 0))
	var bag: RigidBody3D = active_slot.active_node
	print("Found active bag at (3,4,0): ", bag.name if bag != null else "NULL")

	var t0: int = Time.get_ticks_msec()
	# Simulate picking it up
	vol.excavate_slot(Vector3i(3, 4, 0))
	var t1: int = Time.get_ticks_msec()
	print("Time for excavate_slot() call: %d ms" % (t1 - t0))

	# Now step physics frames and see if displacement check triggers cascading rebuilds
	for f in range(20):
		var tf0: int = Time.get_ticks_usec()
		await physics_frame
		var tf1: int = Time.get_ticks_usec()
		var frame_ms: float = float(tf1 - tf0) / 1000.0
		if frame_ms > 5.0 or f < 5:
			print("Physics frame %d: %.2f ms (manifested: %d)" % [f, frame_ms, vol.get_manifested_node_count()])

	sandbox.queue_free()
	quit(0)
