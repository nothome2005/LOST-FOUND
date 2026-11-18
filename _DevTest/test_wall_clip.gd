extends SceneTree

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

	# Pick up the bag
	bag.freeze = true
	bag.global_transform = Transform3D(Basis.IDENTITY, Vector3(3.2, 0.03, 5.0))
	player.position = Vector3(1.9, 0.05, 5.0)
	player.velocity = Vector3.ZERO
	camera.look_at(bag.global_position + Vector3(0, 0.15, 0))
	await _frames(5)
	interaction.call("interact")
	await _frames(2)

	print("Held item: ", interaction.get("held_item"))
	print("Initial carry_anchor local pos: ", carry_anchor.position)
	print("Initial carry_anchor global pos: ", carry_anchor.global_position)

	# Now move player close to wall at X = 3.8 (wall in hangar is at X approx 3.8)
	# Check where wall is:
	player.position = Vector3(3.51, 0.05, 5.0)
	camera.rotation = Vector3.ZERO
	await _frames(5)

	print("Near wall carry_anchor local pos: ", carry_anchor.position)
	print("Near wall carry_anchor global pos: ", carry_anchor.global_position)
	print("Player global pos: ", player.global_position)
	print("Camera global pos: ", camera.global_position)

	# Even closer to wall: player capsule radius is 0.28.
	# If wall is at X = 3.8, player can stand at X = 3.52.
	# Let's test walking player towards the wall with move_and_slide
	player.position = Vector3(3.0, 0.05, 5.0)
	camera.rotation = Vector3.ZERO # looking towards +X
	camera.look_at(Vector3(10.0, 1.62, 5.0)) # looking straight at +X
	for i in range(60):
		player.velocity = Vector3(2.0, 0.0, 0.0)
		player.move_and_slide()
		await physics_frame
		if i % 10 == 0 or i == 59:
			print("Frame %d: Player pos: %s, CarryAnchor local pos: %s, Z: %.3f" % [i, player.position, carry_anchor.position, carry_anchor.position.z])

	world.queue_free()
	await process_frame
	quit(0)
