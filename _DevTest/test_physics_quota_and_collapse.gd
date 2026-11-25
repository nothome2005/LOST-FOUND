extends SceneTree

const SANDBOX_SCENE: String = "res://_DevTest/_debug_sandbox.tscn"

var _failures: int = 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	print("==================================================")
	print("TEST: Physics Quota & Dynamic Proximity Collapse")
	print("==================================================")

	var sandbox: Node3D = load(SANDBOX_SCENE).instantiate()
	sandbox.apply_aircraft = true
	var aircraft_module: Node = sandbox.get_node("Modules/Aircraft")
	aircraft_module.reveal = true
	aircraft_module.ramp_open = true
	aircraft_module.max_aircraft_baggage = 5000

	root.add_child(sandbox)
	current_scene = sandbox

	var main: Node3D = sandbox.get_node("Main")
	var sorting_op: Node = main.get_node_or_null("SortingOperation")
	if sorting_op != null:
		sorting_op.process_mode = Node.PROCESS_MODE_DISABLED

	# Let scene settle
	for i in range(10):
		await process_frame
	var aircraft: An225Mriya = main.get_node("Aircraft")
	var hold: Node3D = aircraft.get_node("CargoHoldBags")
	var vol: CargoVolume = hold.get_node("CargoVolume") as CargoVolume

	_check(vol != null, "CargoVolume not found!")
	_check(vol.enable_dynamic_collapse, "enable_dynamic_collapse is not true by default!")
	_check(vol.max_dynamic_bodies == 8, "max_dynamic_bodies is %d (expected 8)" % vol.max_dynamic_bodies)

	# Initially all 84 front bags should be frozen static
	_check(vol.get_dynamic_body_count() == 0, "Initial dynamic body count is %d (expected 0)" % vol.get_dynamic_body_count())

	# 1. Excavate slot (3, 2, 0) (middle bottom)
	print("\n--- Test 1: Excavate (3, 2, 0) and check wake-up above ---")
	var target_slot: CargoVolume.SlotData = vol.get_slot(Vector3i(3, 2, 0))
	var above_slot: CargoVolume.SlotData = vol.get_slot(Vector3i(3, 3, 0))

	_check(target_slot.state == CargoVolume.SlotState.ACTIVE_FRONT, "Target slot is not ACTIVE_FRONT")
	_check(above_slot.state == CargoVolume.SlotState.ACTIVE_FRONT, "Above slot is not ACTIVE_FRONT")
	_check(above_slot.active_node != null, "Above slot active_node is null")
	_check(above_slot.active_node.freeze == true, "Above slot is not initially frozen")

	vol.excavate_slot(Vector3i(3, 2, 0))

	# Wait 1 physics frame
	await physics_frame

	var dynamic_count_1: int = vol.get_dynamic_body_count()
	print("Dynamic body count after excavating 1 bag: %d" % dynamic_count_1)
	_check(dynamic_count_1 > 0, "No dynamic bodies woke up after excavation!")
	_check(above_slot.active_node.freeze == false, "Bag above cavity was not unfrozen!")
	print("PASS: Bag above cavity successfully woke up (freeze = false) under gravity!")

	# 2. Test Physics Quota: Excavate multiple bags rapidly
	print("\n--- Test 2: Rapid Excavation and Strict Physics Quota Enforcement ---")
	for y in range(4, 9):
		for x in range(2, 5):
			vol.excavate_slot(Vector3i(x, y, 0))

	await physics_frame
	var dynamic_count_quota: int = vol.get_dynamic_body_count()
	print("Dynamic body count under mass excavation: %d (quota max = %d)" % [dynamic_count_quota, vol.max_dynamic_bodies])
	_check(dynamic_count_quota <= vol.max_dynamic_bodies, "Quota exceeded! %d > %d" % [dynamic_count_quota, vol.max_dynamic_bodies])
	print("PASS: Physics quota strictly respected (%d <= %d)!" % [dynamic_count_quota, vol.max_dynamic_bodies])

	# 3. Test Auto-Freeze & Settling: Wait for bodies to settle
	print("\n--- Test 3: Settle & Auto-Freeze ---")
	# auto_freeze_timeout is 1.2s; wait 1.5s (90 physics frames at 60 Hz)
	for f in range(90):
		await physics_frame

	var dynamic_count_settled: int = vol.get_dynamic_body_count()
	print("Dynamic body count after 1.5s settling: %d" % dynamic_count_settled)
	_check(dynamic_count_settled == 0, "Dynamic bodies did not settle and auto-freeze! Count = %d" % dynamic_count_settled)
	print("PASS: All tumbling bodies successfully settled and auto-frozen back into static geometry!")

	print("\n==================================================")
	print("TEST RESULT: ", "ALL PASS" if _failures == 0 else "FAIL (%d errors)" % _failures)
	print("==================================================")

	sandbox.queue_free()
	quit(1 if _failures > 0 else 0)

func _check(condition: bool, msg: String) -> void:
	if not condition:
		printerr("FAIL: ", msg)
		_failures += 1
