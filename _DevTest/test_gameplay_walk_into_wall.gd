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

	bag.freeze = true
	bag.global_transform = Transform3D(Basis.IDENTITY, Vector3(3.2, 0.03, 5.0))
	player.position = Vector3(1.9, 0.05, 5.0)
	player.velocity = Vector3.ZERO
	camera.look_at(bag.global_position + Vector3(0, 0.15, 0))
	await _frames(5)
	interaction.call("interact")
	await _frames(20)

	# Stand in the open room facing the wall at X = 3.8, at Z = 3.2 (no baggage on floor behind)
	player.position = Vector3(1.5, 0.05, 3.2)
	player.rotation = Vector3(0, -PI / 2.0, 0) # facing +X
	camera.rotation = Vector3.ZERO
	await _frames(5)

	print("Initial player position facing +X wall: ", player.position)

	# Walk forward into the wall using move_forward
	Input.action_press("move_forward")
	var behind_player_frames: int = 0
	var max_x: float = 0.0

	for i in range(80):
		await physics_frame
		max_x = maxf(max_x, player.position.x)
		if carry_anchor.position.z > 0.0:
			behind_player_frames += 1
		if i % 20 == 0 or i == 79:
			print("Frame %d: Player pos: %s, Anchor local: %s, Z: %.3f" % [i, player.position, carry_anchor.position, carry_anchor.position.z])

	Input.action_release("move_forward")
	await _frames(5)

	# Now walk backward away from the wall
	Input.action_press("move_backward")
	for i in range(60):
		await physics_frame

	Input.action_release("move_backward")
	await _frames(5)

	print("After walking backward, Player pos: %s, Anchor local: %s, Z: %.3f" % [player.position, carry_anchor.position, carry_anchor.position.z])
	var backed_away: bool = player.position.x < 1.8 and is_equal_approx(carry_anchor.position.z, -0.95)
	print("Backed away check: ", backed_away)

	print("Max X reached: %.3f (Wall is at 3.81, Player capsule radius 0.28)" % max_x)
	print("Behind player frames: ", behind_player_frames)

	var success: bool = behind_player_frames == 0 and carry_anchor.position.z <= 0.0 and backed_away
	print("WALL WALK TEST: %s" % ("PASS" if success else "FAIL"))

	world.queue_free()
	await process_frame
	quit(0 if success else 1)
