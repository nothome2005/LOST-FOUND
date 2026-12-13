extends SceneTree

## Verifies the penultimate-bag landing beat, door lock, ramp pose and hold collisions.

var _failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var packed: PackedScene = load("res://scenes/world/main.tscn")
	var main: Node3D = packed.instantiate()
	root.add_child(main)
	current_scene = main
	await process_frame
	await physics_frame

	var baggage: Node3D = main.get_node("Baggage")
	var aircraft: An225Mriya = main.get_node("Aircraft")
	var sequence: LandingSequence = main.get_node("LandingSequence")
	var door: HangarDoor = main.get_node("Hangar/Architecture/Walls/RightFront")
	var player: CharacterBody3D = main.get_node("Player")
	await physics_frame

	var bags: Array[Node] = []
	for child: Node in baggage.get_children():
		if child.is_in_group("luggage"):
			bags.append(child)
	_check(bags.size() == 33, "expected 33 pocket bags, got %d" % bags.size())
	_check(sequence._total_bags == 33, "sequence counted %d bags" % sequence._total_bags)
	_check(not aircraft.visible, "aircraft must stay hidden before the beat")
	_check(aircraft.global_position.x > 200.0, "aircraft must wait offstage before the beat")
	_check(player.get_node_or_null("ShakePivot/Camera3D") is Camera3D, "camera shake pivot is missing")
	_check(player.get_node("ShakePivot/Camera3D/Interaction").is_connected(
			"item_picked_up", Callable(sequence, "_on_item_picked_up")),
			"pickup signal is not wired to the landing sequence")
	_report("scene structure")

	var hold_bags: Node3D = aircraft.get_node("CargoHoldBags")
	_check(hold_bags.get_child_count() == 15, "expected 15 hold bags, got %d" % hold_bags.get_child_count())
	aircraft.reveal()
	await physics_frame
	_check(aircraft.global_position.is_equal_approx(Vector3(78, 0, 8)), "aircraft did not move to the landing spot")
	aircraft.open_ramp()
	var ramp_animation: AnimationPlayer = aircraft.get_node("%AnimationPlayer")
	_check(ramp_animation.current_animation == "open_ramp", "ramp animation did not start")
	ramp_animation.seek(ramp_animation.current_animation_length, true)
	await physics_frame
	await physics_frame

	var hinge: Node3D = aircraft.get_node("Model/AN225_Mriya/RearCargoRampHinge")
	var ramp_body: AnimatableBody3D = aircraft.get_node("RampCollision")
	_check(absf(hinge.rotation.x - deg_to_rad(-25.5)) < 0.02, "hinge angle %f" % hinge.rotation.x)
	_check(absf(ramp_body.rotation.x - hinge.rotation.x) < 0.001, "ramp collision does not follow the mesh")
	var tip: Vector3 = ramp_body.global_transform * Vector3(0, 0, -11.0)
	_check(tip.y < 0.6 and tip.y > -0.2, "ramp tip height %f" % tip.y)
	_check(absf(tip.x - 43.1) < 0.8, "ramp tip x %f" % tip.x)

	var space: PhysicsDirectSpaceState3D = aircraft.get_world_3d().direct_space_state
	var deck_hit: Dictionary = _shoot(space, Vector3(48.0, 8.0, 8.0), Vector3(48.0, 0.0, 8.0))
	_check(not deck_hit.is_empty(), "ramp deck has no collision")
	if not deck_hit.is_empty():
		_check(absf((deck_hit.position as Vector3).y - 2.7) < 0.45, "deck hit y %f" % (deck_hit.position as Vector3).y)
	var ground_hit: Dictionary = _shoot(space, Vector3(42.0, 8.0, 8.0), Vector3(42.0, 0.0, 8.0))
	_check(not ground_hit.is_empty() and absf((ground_hit.position as Vector3).y) < 0.1, "apron missing under the tip")
	var hold_hit: Dictionary = _shoot(space, Vector3(60.0, 8.0, 8.0), Vector3(60.0, 0.0, 8.0))
	_check(not hold_hit.is_empty(), "hold floor has no collision")
	if not hold_hit.is_empty():
		_check(absf((hold_hit.position as Vector3).y - 5.0) < 0.3, "hold floor y %f" % (hold_hit.position as Vector3).y)
	_report("ramp and hold geometry")

	var gear_hit: Dictionary = _shoot(space, Vector3(78.0, 8.0, 4.8), Vector3(78.0, 0.0, 4.8))
	_check(not gear_hit.is_empty() and (gear_hit.position as Vector3).y > 3.0, "main gear block missing")
	_report("aircraft gear collision")

	# Keep the arrival signal for the actual landing beat below.
	ramp_animation.stop(true)
	aircraft.close_ramp()
	_check(not aircraft.cargo_accessible, "cargo still accessible during retraction")
	_check(ramp_animation.current_animation == &"close_ramp", "ramp did not retract")
	for fraction: float in [0.25, 0.5, 0.75, 1.0]:
		ramp_animation.seek(ramp_animation.current_animation_length * fraction, true)
		_check(hinge.global_transform.is_equal_approx(ramp_body.global_transform), "ramp collision drift")
	ramp_animation.advance(0.1)
	_check(absf(hinge.rotation.x - deg_to_rad(15.0)) < 0.001, "ramp did not seal")
	aircraft.hide()

	door.toggle_door()
	await _wait(1.4)
	_check(door.is_open, "door did not open for the test")
	sequence.lock_duration = 2.0
	for index: int in range(31):
		sequence._on_item_picked_up(bags[index])
	_check(not aircraft.visible and not door.is_locked, "sequence fired too early")
	sequence._on_item_picked_up(bags[31])
	_check(aircraft.visible, "aircraft was not revealed")
	_check(door.is_locked and not door.is_open, "door did not slam shut and lock")
	_check(door.get_door_prompt() == "Locked", "locked prompt is wrong: " + door.get_door_prompt())
	_check(sequence._started, "sequence did not start")
	sequence._on_item_picked_up(bags[32])
	_check(sequence._picked_ids.size() == 32, "last bag must not retrigger the beat")
	await _wait(sequence.lock_duration + 0.4)
	_check(not door.is_locked, "door stayed locked after the timer")
	_check(aircraft.is_ramp_open, "ramp did not open after the unlock")
	ramp_animation.advance(ramp_animation.current_animation_length)
	_check(aircraft.cargo_accessible, "cargo not released after lowering")
	_report("landing sequence")

	print("LANDING PIPELINE ", "PASS" if _failures == 0 else "FAIL", " (", _failures, " failures)")
	quit(1 if _failures > 0 else 0)


func _shoot(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> Dictionary:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to, 1)
	return space.intersect_ray(query)


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _check(condition: bool, label: String) -> void:
	if condition:
		return
	_failures += 1
	push_error("FAIL: " + label)


func _report(step: String) -> void:
	print("CHECKED: ", step, " (", _failures, " failures)")
