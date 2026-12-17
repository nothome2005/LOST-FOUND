extends SceneTree

## Headless verification for both game endings, CargoVolume depletion, CockpitDoor 5-min window, and economy reset.

var _failures: Array[String] = []


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_failures.append(msg)
		printerr("[FAIL] ", msg)
	else:
		print("[PASS] ", msg)


func _init() -> void:
	call_deferred(&"_run")


func _run() -> void:
	await _test_cargo_volume_empty_signal()
	await _test_aircraft_cockpit_door_window()
	await _test_economy_and_achievements()
	await _test_scenes_instantiate_cleanly()

	if _failures.is_empty():
		print("=== ALL ENDINGS TESTS PASSED ===")
		quit(0)
	else:
		printerr("=== FAILED %d TEST(S) ===" % _failures.size())
		quit(1)


func _test_cargo_volume_empty_signal() -> void:
	var vol: CargoVolume = CargoVolume.new()
	vol.dimensions = Vector3i(2, 1, 2)
	vol.frozen_support_depth = 0
	var emptied_count: Array[int] = [0]
	vol.volume_emptied.connect(func() -> void: emptied_count[0] += 1)
	root.add_child(vol)
	await process_frame

	_check(vol.get_total_slot_count() == 4, "CargoVolume total slot count is 4")
	_check(vol.get_remaining_slot_count() == 4, "CargoVolume initial remaining slots is 4")
	_check(not vol.is_empty(), "CargoVolume is not empty initially")

	vol.excavate_slot(Vector3i(0, 0, 0))
	vol.excavate_slot(Vector3i(1, 0, 0))
	vol.excavate_slot(Vector3i(0, 0, 1))
	_check(vol.get_remaining_slot_count() == 1, "CargoVolume remaining slots is 1 after 3 excavations")
	_check(emptied_count[0] == 0, "volume_emptied not emitted prematurely")

	vol.excavate_slot(Vector3i(1, 0, 1))
	_check(vol.get_remaining_slot_count() == 0, "CargoVolume remaining slots reaches 0")
	_check(vol.is_empty(), "CargoVolume reports is_empty() == true")
	_check(emptied_count[0] == 1, "volume_emptied emitted exactly once")

	vol.excavate_slot(Vector3i(1, 0, 1))
	_check(emptied_count[0] == 1, "volume_emptied does not re-emit on duplicate excavate")

	vol.queue_free()
	await process_frame


func _test_aircraft_cockpit_door_window() -> void:
	var plane_scene: PackedScene = load("res://scenes/world/an225_mriya.tscn") as PackedScene
	_check(plane_scene != null, "an225_mriya.tscn loads cleanly")
	var plane: An225Mriya = plane_scene.instantiate() as An225Mriya
	plane.max_aircraft_baggage = 0
	plane.cockpit_escape_window = 0.25
	var escape_count: Array[int] = [0]
	plane.cockpit_escape_triggered.connect(func() -> void: escape_count[0] += 1)
	root.add_child(plane)
	await process_frame

	var door: CockpitDoor = plane.get_node_or_null("%CockpitDoor") as CockpitDoor
	_check(door != null, "An225Mriya contains %CockpitDoor")
	_check(not plane.is_cockpit_escape_available(), "Cockpit escape is locked before arrival")
	_check(door.get_door_prompt().contains("Sealed"), "CockpitDoor shows sealed prompt before arrival")

	plane.start_cockpit_escape_window()
	_check(plane.is_cockpit_escape_available(), "Cockpit escape opens after arrival")
	_check(door.get_door_prompt().contains("Board"), "CockpitDoor shows boarding prompt during window")

	# Wait for the 0.25s test window to expire
	await create_timer(0.35).timeout
	_check(not plane.is_cockpit_escape_available(), "Cockpit escape closes after timer expires")

	# Re-open window and trigger escape
	plane.start_cockpit_escape_window()
	door.toggle_door()
	_check(escape_count[0] == 1, "CockpitDoor.toggle_door() emits cockpit_escape_triggered during window")

	# Second press should not double-emit
	door.toggle_door()
	_check(escape_count[0] == 1, "CockpitDoor does not double-trigger escape")

	plane.queue_free()
	await process_frame


func _test_economy_and_achievements() -> void:
	var economy: DirectiveEconomy = root.get_node_or_null("Directives") as DirectiveEconomy
	_check(economy != null, "Directives autoload present")
	if economy == null:
		return

	economy.balance = 777
	economy.archived_luggage = 5000
	economy.record_ending_reached(&"manifest_cleared")
	economy.record_ending_reached(&"stowaway_flight")
	_check(economy.unlocked_achievements.get(&"ending_cleared", false), "ending_cleared achievement unlocked")
	_check(economy.unlocked_achievements.get(&"ending_stowaway", false), "ending_stowaway achievement unlocked")

	economy.reset_shift()
	_check(economy.balance == 40, "reset_shift restores balance to 40")
	_check(economy.archived_luggage == 0, "reset_shift resets archived_luggage to 0")
	_check(economy.owned_equipment.is_empty(), "reset_shift clears owned_equipment")


func _test_scenes_instantiate_cleanly() -> void:
	for path: String in [
		"res://scenes/ui/manifest_cleared_overlay.tscn",
		"res://scenes/endings/manifest_cleared_ending.tscn",
		"res://scenes/endings/stowaway_flight_ending.tscn",
	]:
		var packed: PackedScene = load(path) as PackedScene
		_check(packed != null, "Loaded scene: " + path)
		if packed != null:
			var inst: Node = packed.instantiate()
			root.add_child(inst)
			await process_frame
			if path.ends_with("stowaway_flight_ending.tscn"):
				var rotors: Array[Node] = inst.find_children("FanRotor_*", "Node3D", true, false)
				_check(rotors.size() == 6, "StowawayFlightEnding has all 6 spinning FanRotor meshes")
				if rotors.size() == 6:
					var before_z: float = (rotors[0] as Node3D).rotation.z
					await create_timer(0.1).timeout
					var after_z: float = (rotors[0] as Node3D).rotation.z
					_check(not is_equal_approx(before_z, after_z), "Turbine fan blades actively spin in flight")
			inst.queue_free()
			await process_frame
