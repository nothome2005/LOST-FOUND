extends SceneTree

var failures: int = 0

func _initialize() -> void:
	_run.call_deferred()

func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: " + message)
	else:
		failures += 1
		printerr("FAIL: " + message)

func _run() -> void:
	var player_scene: PackedScene = load("res://scenes/player/player.tscn")
	var player: CharacterBody3D = player_scene.instantiate()
	root.add_child(player)
	player.position = Vector3(10, 0, 0)
	player.set_physics_process(false)
	var anchor: Marker3D = player.get_node("%CarryAnchor")
	for kind: String in ["spinner_suitcase", "duck_bag", "leather_trunk", "metal_case", "travel_duffel"]:
		var packed: PackedScene = load("res://scenes/items/" + kind + ".tscn")
		var bag: RigidBody3D = packed.instantiate()
		var obstacle: RigidBody3D = packed.instantiate()
		root.add_child(bag)
		root.add_child(obstacle)
		bag.position = Vector3(0, 2, 0)
		obstacle.position = Vector3(2, 2, 0)
		bag.freeze = true
		obstacle.freeze = true
		await physics_frame
		bag.call("pick_up", anchor)
		await physics_frame
		_check(not bag.call("can_place", Transform3D(Basis.IDENTITY, Vector3(2, 2, 0))), kind + " rejects occupied space")
		_check(bag.call("can_place", Transform3D(Basis.IDENTITY, Vector3(0, 2, 0))), kind + " accepts clear space")
		bag.call("place", Transform3D(Basis.IDENTITY, Vector3(0, 2, 0)))
		await physics_frame
		_check(bag.get_parent() == root and not bag.freeze, kind + " survives release during pickup animation")
		_check(bag.position.distance_to(Vector3(0, 2, 0)) < 0.1, kind + " does not snap back to the hand after release")
		bag.queue_free()
		obstacle.queue_free()
		await process_frame
	player.queue_free()
	await process_frame
	print("LUGGAGE TESTS: %s" % ("PASS" if failures == 0 else "FAIL"))
	quit(0 if failures == 0 else 1)
