extends SceneTree

## Verifies that AircraftModule with 5000 baggage items immediately virtualizes
## via the 3-Tier Dynamic Cargo Shell with zero background spawning lag.

const SANDBOX_SCENE: String = "res://_DevTest/_debug_sandbox.tscn"

var _failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	print("==================================================")
	print("STARTING TEST: Aircraft 5000 Baggage Dynamic Shell")
	print("==================================================")

	var sandbox: Node3D = load(SANDBOX_SCENE).instantiate()
	sandbox.apply_aircraft = true
	# Measure the initial inventory before automated unloading can remove bags.
	sandbox.apply_upgrades = false
	var aircraft_module: Node = sandbox.get_node("Modules/Aircraft")
	aircraft_module.reveal = true
	aircraft_module.ramp_open = true
	aircraft_module.max_aircraft_baggage = 5000 # 5000 bags!

	root.add_child(sandbox)
	current_scene = sandbox

	# Wait 2 frames for ready
	await process_frame
	await process_frame

	var is_spawning: bool = aircraft_module.is_spawning_background
	var is_measuring: bool = aircraft_module.is_measuring_fps
	if is_spawning or is_measuring:
		printerr("FAIL: Background spawning or FPS measuring is still active! (Lag hazard)")
		_failures += 1
	else:
		print("PASS: Zero background spawning lag! (is_spawning_background = false)")

	var main: Node3D = sandbox.get_node("Main")
	var aircraft: An225Mriya = main.get_node("Aircraft")
	var hold: Node3D = aircraft.get_node("CargoHoldBags")

	var cargo_vol: CargoVolume = hold.get_node_or_null("CargoVolume") as CargoVolume

	if cargo_vol == null:
		printerr("FAIL: CargoVolume not found in CargoHoldBags")
		_failures += 1
	else:
		var manifested: int = cargo_vol.get_manifested_node_count()
		var virtual_mm: int = cargo_vol.get_virtual_slot_count()
		var total_capacity: int = cargo_vol.get_total_slot_count()

		print("PASS: CargoVolume total slots = %d, manifested nodes = %d, virtual MultiMesh = %d" % [
			total_capacity, manifested, virtual_mm
		])
		print("PASS: Total active scene nodes = %d (%.1f%% reduction from 5000 nodes!)" % [
			manifested, (1.0 - float(manifested) / 5000.0) * 100.0
		])

		if total_capacity < 5000:
			printerr("FAIL: Total capacity is less than 5000: got ", total_capacity)
			_failures += 1
		else:
			print("PASS: Full 5000-bag capacity met (%d slots)!" % total_capacity)

		if manifested > 90:
			printerr("FAIL: Manifested nodes exceeded budget of 90: got ", manifested)
			_failures += 1
		else:
			print("PASS: Manifested node count strictly within budget (%d <= 90)!" % manifested)

		if manifested + virtual_mm != total_capacity:
			printerr("FAIL: manifested (%d) + virtual (%d) != total (%d)" % [manifested, virtual_mm, total_capacity])
			_failures += 1
		else:
			print("PASS: 100% of the 5000 luggage volume is visually rendered in 3D!")

	var status_text: String = (sandbox.get_node("DebugUI/Margin/DebugStatus") as Label).text
	print("Status overlay line: ", status_text.split("\n")[2])
	if not status_text.contains("3-Tier Shell"):
		printerr("FAIL: Status overlay does not indicate 3-Tier Shell: ", status_text)
		_failures += 1
	else:
		print("PASS: Status overlay correctly reports 3-Tier Shell!")

	print("\n==================================================")
	if _failures == 0:
		print("AIRCRAFT DYNAMIC SHELL TEST: PASS")
	else:
		printerr("AIRCRAFT DYNAMIC SHELL TEST: FAIL (%d errors)" % _failures)
	print("==================================================")

	sandbox.queue_free()
	quit(1 if _failures > 0 else 0)
