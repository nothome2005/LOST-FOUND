extends SceneTree

const SANDBOX_SCENE: String = "res://_DevTest/_debug_sandbox.tscn"

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	print("--- Profiling Lag Components ---")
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

	# Benchmark 1: Full rebuild_shell() execution time
	var t0: int = Time.get_ticks_usec()
	vol.rebuild_shell()
	var t1: int = Time.get_ticks_usec()
	print("Benchmark 1: rebuild_shell() took: %.2f ms" % (float(t1 - t0) / 1000.0))

	# Benchmark 2: Just _update_virtual_multimeshes() time
	t0 = Time.get_ticks_usec()
	vol.call("_update_virtual_multimeshes")
	t1 = Time.get_ticks_usec()
	print("Benchmark 2: _update_virtual_multimeshes() took: %.2f ms" % (float(t1 - t0) / 1000.0))

	# Benchmark 3: Live scene instantiation
	var pile_scene = load("res://scenes/items/spinner_suitcase_pile.tscn").instantiate()
	t0 = Time.get_ticks_usec()
	var live = pile_scene.prepare_live()
	t1 = Time.get_ticks_usec()
	print("Benchmark 3: prepare_live() took: %.2f ms" % (float(t1 - t0) / 1000.0))
	if live != null: live.queue_free()
	pile_scene.queue_free()

	sandbox.queue_free()
	quit(0)
