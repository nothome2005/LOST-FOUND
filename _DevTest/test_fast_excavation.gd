extends SceneTree

const SANDBOX_SCENE: String = "res://_DevTest/_debug_sandbox.tscn"

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	print("==================================================")
	print("BENCHMARK: Diagnosing Pickup Freeze Causes")
	print("==================================================")

	var sandbox: Node3D = load(SANDBOX_SCENE).instantiate()
	sandbox.apply_aircraft = true
	var aircraft_module: Node = sandbox.get_node("Modules/Aircraft")
	aircraft_module.reveal = true
	aircraft_module.ramp_open = true
	aircraft_module.max_aircraft_baggage = 5000

	root.add_child(sandbox)
	current_scene = sandbox

	# Let scene settle
	for i in range(10):
		await process_frame

	var main: Node3D = sandbox.get_node("Main")
	var aircraft: An225Mriya = main.get_node("Aircraft")
	var hold: Node3D = aircraft.get_node("CargoHoldBags")
	var vol: CargoVolume = hold.get_node("CargoVolume") as CargoVolume

	print("CargoVolume dimensions: ", vol.dimensions, " (Total: %d slots)" % vol.get_total_slot_count())
	print("Manifested active nodes: ", vol.get_manifested_node_count())

	# Measure 1: The old rebuild_shell() cost
	var t0: int = Time.get_ticks_usec()
	vol.rebuild_shell()
	var t1: int = Time.get_ticks_usec()
	var full_rebuild_ms: float = float(t1 - t0) / 1000.0
	print("\n[CAUSE 1] Global rebuild_shell() execution time:")
	print("  Cost: %.2f ms (traversing all %d slots via Dictionary BFS)" % [full_rebuild_ms, vol.get_total_slot_count()])

	# Measure 2: Active physics simulation cost
	var physics_times: Array[float] = []
	for f in range(10):
		var tf0: int = Time.get_ticks_usec()
		await physics_frame
		var tf1: int = Time.get_ticks_usec()
		physics_times.append(float(tf1 - tf0) / 1000.0)

	var avg_physics_ms: float = 0.0
	for pt in physics_times: avg_physics_ms += pt
	avg_physics_ms /= float(physics_times.size())
	print("\n[CAUSE 2] Physics frame time with 84 un-frozen/loose front bodies:")
	print("  Cost: %.2f ms / physics frame (Jolt contact solver under gravity)" % avg_physics_ms)

	# Measure 3: Excavation call
	t0 = Time.get_ticks_usec()
	vol.excavate_slot(Vector3i(3, 5, 0))
	t1 = Time.get_ticks_usec()
	print("\n[CAUSE 3] Total excavate_slot() freeze on pickup:")
	print("  Cost: %.2f ms" % (float(t1 - t0) / 1000.0))

	sandbox.queue_free()
	quit(0)
