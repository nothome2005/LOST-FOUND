extends SceneTree

## Verifies the debug sandbox presets: a short pile and a parked aircraft.

var _failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await _test_short_pile()
	await _test_parked_aircraft()
	print("DEBUG SANDBOX ", "PASS" if _failures == 0 else "FAIL", " (", _failures, " failures)")
	quit(1 if _failures > 0 else 0)


func _test_short_pile() -> void:
	var sandbox: Node3D = load("res://_DevTest/debug_sandbox.tscn").instantiate()
	sandbox.apply_sequence = true
	sandbox.get_node("Modules/Sequence").lock_duration = 0.3
	root.add_child(sandbox)
	current_scene = sandbox
	await _frames(2)

	var main: Node3D = sandbox.get_node("Main")
	var sequence: LandingSequence = main.get_node("LandingSequence")
	var aircraft: An225Mriya = main.get_node("Aircraft")
	var door: HangarDoor = main.get_node("Hangar/Architecture/Walls/RightFront")
	var bags: Array[Node] = []
	for child: Node in main.get_node("Baggage").get_children():
		if child.is_in_group("luggage"):
			bags.append(child)
	_check(bags.size() == 3, "baggage module kept %d bags" % bags.size())
	_check(main.get_node("Baggage").get_node_or_null("PileDecor") == null,
			"decorative pile still covers the floor")
	_check(sequence._total_bags == 3, "sequence counted %d bags" % sequence._total_bags)
	_check((sandbox.get_node("DebugUI/Margin/DebugStatus") as Label).text.begins_with("DEBUG SANDBOX"),
			"debug overlay is missing")

	sequence._on_item_picked_up(bags[0])
	_check(not aircraft.visible and not door.is_locked, "landing fired on the first bag")
	sequence._on_item_picked_up(bags[1])
	_check(aircraft.visible, "second bag did not reveal the aircraft")
	_check(door.is_locked and not door.is_open, "second bag did not seal the exit")
	await _wait(0.9)
	_check(not door.is_locked, "exit stayed locked after the timer")
	_check(aircraft.is_ramp_open, "ramp did not open after the unlock")
	_report("short pile")
	await _drop(sandbox)


func _test_parked_aircraft() -> void:
	var sandbox: Node3D = load("res://_DevTest/debug_sandbox.tscn").instantiate()
	sandbox.apply_aircraft = true
	sandbox.apply_sequence = true
	sandbox.apply_player = true
	var aircraft_module: Node = sandbox.get_node("Modules/Aircraft")
	aircraft_module.reveal = true
	aircraft_module.ramp_open = true
	aircraft_module.hold_bag_count = 5
	sandbox.get_node("Modules/Sequence").detach_pickup_trigger = true
	var player_module: Node = sandbox.get_node("Modules/Player")
	player_module.spawn_position = Vector3(20.0, 0.05, 10.5)
	player_module.yaw = -90.0
	root.add_child(sandbox)
	current_scene = sandbox
	await _frames(3)

	var main: Node3D = sandbox.get_node("Main")
	var aircraft: An225Mriya = main.get_node("Aircraft")
	var sequence: LandingSequence = main.get_node("LandingSequence")
	var player: CharacterBody3D = main.get_node("Player")
	var interaction: Node = main.get_node("Player/ShakePivot/Camera3D/Interaction")
	_check(aircraft.visible and aircraft.is_ramp_open, "parked aircraft is not open")
	_check(aircraft.global_position.is_equal_approx(Vector3(78, 0, 8)), "parked aircraft is not on the apron")
	_check(aircraft.get_node("CargoHoldBags").get_child_count() == 5, "hold bags were not trimmed")
	_check(not interaction.is_connected("item_picked_up", Callable(sequence, "_on_item_picked_up")),
			"pickup trigger is still attached")
	_check(absf(player.global_position.x - 20.0) < 0.6 and absf(player.global_position.z - 10.5) < 0.6,
			"player was not moved: %s" % player.global_position)
	_report("parked aircraft")
	await _drop(sandbox)


func _drop(sandbox: Node3D) -> void:
	root.remove_child(sandbox)
	sandbox.queue_free()
	await _frames(2)


func _frames(count: int) -> void:
	for _index: int in range(count):
		await process_frame


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _check(condition: bool, label: String) -> void:
	if condition:
		return
	_failures += 1
	push_error("FAIL: " + label)


func _report(step: String) -> void:
	print("CHECKED: ", step, " (", _failures, " failures)")
