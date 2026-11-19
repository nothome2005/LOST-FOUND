extends SceneTree

## Right-click releases the held bag with forward momentum instead of placing it.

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
	var events: Array[InputEvent] = InputMap.action_get_events("throw_item")
	var bound: bool = events.size() == 1 and events[0] is InputEventMouseButton \
			and (events[0] as InputEventMouseButton).button_index == MOUSE_BUTTON_RIGHT
	_check(bound, "throw_item is bound to the right mouse button")

	var packed: PackedScene = load("res://scenes/world/main.tscn")
	var world: Node3D = packed.instantiate()
	root.add_child(world)
	current_scene = world
	await _frames(20)
	var player: CharacterBody3D = world.get_node("Player")
	var camera: Camera3D = player.get_node("%Camera3D")
	var interaction: RayCast3D = player.get_node("%Interaction")
	var bag: RigidBody3D = world.get_node("Baggage/PileTrunkA")
	bag.freeze = true
	bag.global_transform = Transform3D(Basis.IDENTITY, Vector3(0, 0.03, -1.0))
	player.position = Vector3(0, 0.05, 0.2)
	player.velocity = Vector3.ZERO
	camera.look_at(bag.global_position + Vector3(0, 0.15, 0))
	await _frames(5)
	interaction.call("interact")
	await _frames(20)
	_check(interaction.get("held_item") == bag, "setup picks up the real trunk")

	player.rotation = Vector3.ZERO
	camera.rotation = Vector3.ZERO
	await _frames(5)
	var launch: Vector3 = bag.global_position
	interaction.call("throw_item")
	await _frames(2)
	_check(interaction.get("held_item") == null, "the throw empties the hands")
	_check(bag.get_parent() == world.get_node("Baggage"), "the thrown bag returns to the pile root")
	_check(not bag.freeze and bag.collision_layer == 2, "the thrown bag regains physics")
	_check(bag.linear_velocity.length() > 3.0, "the throw launches the bag forward")

	await _frames(60)
	_check(bag.global_position.distance_to(launch) > 2.0, "the thrown bag flies across the hangar")
	await _frames(150)
	_check(bag.global_position.y > -0.2 and bag.global_position.y < 0.6,
			"the thrown bag lands on the floor (y=%f)" % bag.global_position.y)

	print("THROW: %s" % ("PASS" if _failures == 0 else "FAIL"))
	quit(0 if _failures == 0 else 1)
