extends SceneTree

## Verifies the debug sandbox presets: hangar baggage, aircraft baggage, and parked aircraft.

const SANDBOX_SCENE: String = "res://_DevTest/_debug_sandbox.tscn"

var _failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await _test_short_pile()
	await _test_max_baggage_separate()
	await _test_parked_aircraft()
	await _test_economy_starting_money()
	print("DEBUG SANDBOX ", "PASS" if _failures == 0 else "FAIL", " (", _failures, " failures)")
	quit(1 if _failures > 0 else 0)


func _test_short_pile() -> void:
	var sandbox: Node3D = load(SANDBOX_SCENE).instantiate()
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
	_check(bags.size() == 3, "baggage module kept %d bags in hangar" % bags.size())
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


func _test_max_baggage_separate() -> void:
	# Test: hangar = 7, aircraft = 30
	var sandbox: Node3D = load(SANDBOX_SCENE).instantiate()
	sandbox.max_hangar_baggage = 7
	sandbox.max_aircraft_baggage = 30
	root.add_child(sandbox)
	current_scene = sandbox
	await _frames(2)

	var main: Node3D = sandbox.get_node("Main")
	var sequence: LandingSequence = main.get_node("LandingSequence")
	var aircraft: An225Mriya = main.get_node("Aircraft")
	var hangar_bags: Array[Node] = []
	for child: Node in main.get_node("Baggage").get_children():
		if child.is_in_group("luggage"):
			hangar_bags.append(child)
	var aircraft_bags: Array[Node] = aircraft.get_node("CargoHoldBags").get_children()

	_check(hangar_bags.size() == 7, "hangar has %d bags (expected 7)" % hangar_bags.size())
	_check(sequence._total_bags == 7, "sequence counted %d hangar bags" % sequence._total_bags)
	_check(aircraft_bags.size() == 30, "aircraft hold has %d bags (expected 30)" % aircraft_bags.size())

	var status_text: String = (sandbox.get_node("DebugUI/Margin/DebugStatus") as Label).text
	_check(status_text.contains("Hangar: 7 pcs"), "status missing hangar count: " + status_text)
	_check(status_text.contains("cargo 30 pcs"), "status missing aircraft count: " + status_text)
	_report("separate hangar and aircraft baggage counts")
	await _drop(sandbox)


func _test_parked_aircraft() -> void:
	var sandbox: Node3D = load(SANDBOX_SCENE).instantiate()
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


func _test_economy_starting_money() -> void:
	var sandbox: Node3D = load(SANDBOX_SCENE).instantiate()
	sandbox.apply_economy = true
	sandbox.starting_money = 2500
	root.add_child(sandbox)
	current_scene = sandbox
	await _frames(2)

	var directives: DirectiveEconomy = root.get_node_or_null("Directives") as DirectiveEconomy
	_check(directives != null, "Directives autoload is not in tree")
	if directives != null:
		_check(directives.balance == 2500, "Directives balance is %d (expected 2500)" % directives.balance)

	var status_text: String = (sandbox.get_node("DebugUI/Margin/DebugStatus") as Label).text
	_check(status_text.contains("Money: 2500 CR"), "status overlay missing money: " + status_text)

	await _drop(sandbox)

	# Test disabled economy keeps whatever balance was set
	if directives != null:
		directives.balance = 77
	var sandbox2: Node3D = load(SANDBOX_SCENE).instantiate()
	sandbox2.apply_economy = false
	root.add_child(sandbox2)
	current_scene = sandbox2
	await _frames(2)
	if directives != null:
		_check(directives.balance == 77, "Directives balance changed when apply_economy was false")
	var status_text2: String = (sandbox2.get_node("DebugUI/Margin/DebugStatus") as Label).text
	_check(status_text2.contains("Economy: unchanged"), "status overlay missing Economy: unchanged: " + status_text2)
	await _drop(sandbox2)
	_report("economy starting money")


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
