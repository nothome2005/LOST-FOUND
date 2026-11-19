extends SceneTree

## Lifting a supporting bag must wake the sleeping pile and release the frozen decor.

var _failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _frames(count: int) -> void:
	for index: int in range(count):
		await physics_frame


func _check(condition: bool, label: String) -> void:
	if condition:
		print("PASS: " + label)
	else:
		_failures += 1
		printerr("FAIL: " + label)


func _run() -> void:
	var packed: PackedScene = load("res://scenes/world/main.tscn")
	var main: Node3D = packed.instantiate()
	root.add_child(main)
	current_scene = main
	await _frames(180)

	var baggage: Node3D = main.get_node("Baggage")
	var middle: RigidBody3D = baggage.get_node("MoundSpinnerD")
	var above: RigidBody3D = baggage.get_node("MoundMetalD")
	var below: RigidBody3D = baggage.get_node("MoundSpinnerB")
	var decor: RigidBody3D = baggage.get_node("PileDecor/DecorDuckTop")
	var far_decor: RigidBody3D = baggage.get_node("PileDecor/DecorSpinnerTop2")
	var above_before: Vector3 = above.global_position
	var decor_before: Vector3 = decor.global_position
	_check(above.sleeping and below.sleeping, "the pile settles asleep before the disturbance")
	_check(decor.freeze and far_decor.freeze, "the decor pile starts frozen")

	var anchor: Marker3D = main.get_node("Player").get_node("%CarryAnchor")
	middle.call("pick_up", anchor)
	await _frames(2)
	_check(not above.sleeping and not below.sleeping, "lifting a support wakes the stacked bags")
	_check(not decor.freeze, "decor above the lifted bag leaves the frozen state")
	_check(far_decor.freeze, "decor outside the disturbance radius stays frozen")

	await _frames(240)
	# The released decor may fall, slide or perch on the collapsing pile; the bug
	# this guards is decor that stays hanging at its frozen perch or falls out of
	# the world. Both are caught by requiring it to move and stay above the floor.
	var decor_moved: float = decor.global_position.distance_to(decor_before)
	_check(decor_moved > 0.1 and decor.global_position.y > -0.2,
			"released decor settles into the pile instead of hanging in place (moved %.3f, y=%.3f)"
			% [decor_moved, decor.global_position.y])
	_check(above.global_position.distance_to(above_before) > 0.02 or above.global_position.y < above_before.y - 0.05,
			"the bag stacked above the lifted one no longer stays put")

	print("PILE COLLAPSE: %s" % ("PASS" if _failures == 0 else "FAIL"))
	quit(0 if _failures == 0 else 1)
