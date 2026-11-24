extends SceneTree

## Verifies that aircraft cargo hold baggage is fully interactive, solid, and leaves a walkable aisle.

const SANDBOX_SCENE: String = "res://_DevTest/_debug_sandbox.tscn"

var _failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var sandbox: Node3D = load(SANDBOX_SCENE).instantiate()
	sandbox.apply_aircraft = true
	sandbox.apply_player = true
	sandbox.apply_upgrades = false
	var aircraft_module: Node = sandbox.get_node("Modules/Aircraft")
	aircraft_module.reveal = true
	aircraft_module.ramp_open = true
	aircraft_module.max_aircraft_baggage = 60
	aircraft_module.use_cargo_shell = false

	root.add_child(sandbox)
	current_scene = sandbox
	await _frames(3)

	var main: Node3D = sandbox.get_node("Main")
	var aircraft: An225Mriya = main.get_node("Aircraft")
	var hold: Node3D = aircraft.get_node("CargoHoldBags")
	var bags: Array[Node] = hold.get_children()

	_check(bags.size() == 60, "hold has %d bags (expected 60)" % bags.size())

	# 1. Check all bags are solid, on Luggage collision layer, and can be picked up
	for i: int in range(bags.size()):
		var bag: RigidBody3D = bags[i] as RigidBody3D
		_check(bag != null, "bag %d is not a RigidBody3D" % i)
		if bag == null:
			continue
		_check(bag.collision_layer == 2, "bag %d collision_layer is %d (expected 2)" % [i, bag.collision_layer])
		_check(bag.collision_mask == 7, "bag %d collision_mask is %d (expected 7)" % [i, bag.collision_mask])
		_check(bag.freeze, "bag %d is not frozen" % i)
		_check(bag.has_method("can_pick_up") and bag.call("can_pick_up"), "bag %d cannot be picked up" % i)

	# 2. Check central aisle clearance (x = 0, from z = -5.5 to z = -22.0)
	var blocked_in_aisle: int = 0
	for bag_node: Node in bags:
		var bag: Node3D = bag_node as Node3D
		if absf(bag.position.x) < 0.45 and bag.position.z > -22.0 and bag.position.z < -5.5:
			blocked_in_aisle += 1
	_check(blocked_in_aisle == 0, "%d bags are blocking the central aisle" % blocked_in_aisle)

	# 3. Simulate picking up a cloned bag
	var test_bag: PileBag = bags[25] as PileBag
	_check(test_bag != null, "bag 25 is not a PileBag")
	if test_bag != null:
		var anchor: Marker3D = Marker3D.new()
		root.add_child(anchor)
		test_bag.pick_up(anchor)
		_check(test_bag.get_parent() == anchor, "bag was not attached to carry anchor")

		var live: RigidBody3D = test_bag.prepare_live()
		_check(live != null, "prepare_live() failed to create live suitcase")
		if live != null:
			_check(live.display_name == test_bag.display_name, "display name mismatch")
			live.queue_free()
		anchor.queue_free()

	print("AIRCRAFT LUGGAGE TEST ", "PASS" if _failures == 0 else "FAIL", " (", _failures, " failures)")
	root.remove_child(sandbox)
	sandbox.queue_free()
	quit(1 if _failures > 0 else 0)


func _frames(count: int) -> void:
	for _index: int in range(count):
		await process_frame


func _check(condition: bool, label: String) -> void:
	if condition:
		return
	_failures += 1
	push_error("FAIL: " + label)
