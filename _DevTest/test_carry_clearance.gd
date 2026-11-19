extends SceneTree

## Carried luggage acts as a bumper: it never hugs the camera and never sinks into walls.

func _initialize() -> void:
	_run.call_deferred()

func _frames(count: int) -> void:
	for index: int in range(count):
		await physics_frame

func _run() -> void:
	var packed: PackedScene = load("res://scenes/world/main.tscn")
	var world: Node3D = packed.instantiate()
	root.add_child(world)
	current_scene = world
	await _frames(20)
	var player: CharacterBody3D = world.get_node("Player")
	var camera: Camera3D = player.get_node("%Camera3D")
	var interaction: RayCast3D = player.get_node("%Interaction")
	var carry_anchor: Marker3D = player.get_node("%CarryAnchor")
	var bag: RigidBody3D = world.get_node("Baggage/PileTrunkA")
	bag.freeze = true
	bag.global_transform = Transform3D(Basis.IDENTITY, Vector3(3.2, 0.03, 5.0))
	player.position = Vector3(1.9, 0.05, 5.0)
	player.velocity = Vector3.ZERO
	camera.look_at(bag.global_position + Vector3(0, 0.15, 0))
	await _frames(5)
	interaction.call("interact")
	await _frames(1)
	if interaction.get("held_item") != bag:
		printerr("FAIL: setup must pick up the real trunk")
		quit(1)
		return

	player.position = Vector3(1.5, 0.05, 3.2)
	player.rotation = Vector3(0, -PI / 2.0, 0)
	camera.rotation = Vector3.ZERO
	await _frames(5)
	Input.action_press("move_forward")
	await _frames(120)
	Input.action_release("move_forward")
	await _frames(10)
	player.set_physics_process(false)

	var collision: CollisionShape3D = bag.get_node("%CollisionShape3D")
	var problems: int = 0
	for look: Vector3 in [Vector3.ZERO, Vector3(-0.7, 0, 0), Vector3(0, 0.4, 0), Vector3(0, -0.4, 0)]:
		camera.rotation = look
		await _frames(5)
		if carry_anchor.position.z > -0.59:
			problems += 1
			printerr("FAIL: carried trunk reached the camera at look " + str(look)
					+ " z=" + str(carry_anchor.position.z))
		var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
		query.shape = collision.shape
		query.transform = collision.global_transform
		query.collision_mask = 1
		if not bag.get_world_3d().direct_space_state.intersect_shape(query).is_empty():
			problems += 1
			printerr("FAIL: carried trunk penetrates wall at look " + str(look))

	world.queue_free()
	await process_frame
	print("CARRY CLEARANCE: %s" % ("PASS" if problems == 0 else "FAIL"))
	quit(0 if problems == 0 else 1)
