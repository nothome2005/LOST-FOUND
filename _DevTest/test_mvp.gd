extends SceneTree

var failures: int = 0

func _initialize() -> void:
	_run.call_deferred()

func _check(condition: bool, message: String) -> void:
	if not condition:
		failures += 1
		printerr("FAIL: " + message)
	else:
		print("PASS: " + message)

func _frames(count: int) -> void:
	for index: int in range(count):
		await physics_frame

func _run() -> void:
	if not ResourceLoader.exists("res://scenes/world/main.tscn"):
		_check(false, "The game has a playable main scene")
		quit(1)
		return
	var packed: PackedScene = load("res://scenes/world/main.tscn")
	var world: Node3D = packed.instantiate()
	root.add_child(world)
	current_scene = world
	await _frames(30)
	var player: CharacterBody3D = world.get_node("Player")
	var camera: Camera3D = player.get_node("%Camera3D")
	var interaction: RayCast3D = player.get_node("%Interaction")
	var bag: RigidBody3D = world.get_node("Baggage/StarterCase")
	var bench: StaticBody3D = world.get_node("Hangar").get_node("%Workbench")
	_check(player.is_on_floor(), "Player spawns on a solid floor")
	var start: Vector3 = player.position
	Input.action_press("move_forward")
	await _frames(30)
	Input.action_release("move_forward")
	await _frames(20)
	_check(player.position.z < start.z - 0.5, "WASD moves the player forward")
	_check(player.velocity.length() < 0.1, "Releasing movement brings the player to rest")
	player.position = Vector3(0, 0.05, 2.2)
	player.velocity = Vector3.ZERO
	await _frames(5)
	camera.look_at(bag.global_position + Vector3(0, 0.15, 0))
	await _frames(5)
	interaction.force_raycast_update()
	_check(interaction.get_collider() == bag, "Aiming at luggage detects the actual suitcase")
	interaction.call("interact")
	await _frames(20)
	_check(interaction.get("held_item") == bag, "Interact picks up the aimed suitcase")
	_check(bag.freeze and bag.collision_layer == 0, "Held luggage cannot push or launch the player")
	_check(bag.get_parent() == player.get_node("%CarryAnchor"), "Held luggage follows the carry anchor")
	var held_position: Vector3 = bag.global_position
	Input.action_press("move_backward")
	await _frames(20)
	Input.action_release("move_backward")
	await _frames(15)
	_check(bag.global_position.distance_to(held_position) > 0.3, "Luggage travels with the walking player")
	camera.look_at(Vector3(1.1, 0, 2.2))
	await _frames(5)
	interaction.call("interact")
	await _frames(45)
	_check(interaction.get("held_item") == null, "Interact places luggage on a clear surface")
	_check(not bag.freeze and bag.collision_layer == 2, "Placed luggage regains physics")
	_check(bag.global_position.y > -0.1 and bag.global_position.y < 0.15, "Placed luggage settles on the floor")
	camera.look_at(bag.global_position + Vector3(0, 0.14, 0))
	await _frames(5)
	interaction.call("interact")
	await _frames(20)
	_check(interaction.get("held_item") == bag, "A placed suitcase can be picked up again")
	player.position = Vector3(0, 0.05, 0)
	player.velocity = Vector3.ZERO
	camera.look_at(Vector3(2.65, 0.91, 0))
	await _frames(5)
	interaction.call("interact")
	await _frames(40)
	_check(interaction.get("held_item") == null, "Luggage can be placed on the real workbench")
	bag = bench.get("item") as RigidBody3D
	_check(is_instance_valid(bag), "The workbench swaps the pile bag for the full interactive bag")
	_check(bag.global_position.y > 0.85 and bag.global_position.y < 1.05, "Workbench supports the placed suitcase")
	camera.look_at(bag.global_position + Vector3(0, 0.14, 0))
	await _frames(5)
	interaction.call("interact")
	await _frames(20)
	_check(interaction.get("held_item") == bag, "Workbench luggage is still interactive")
	player.position = Vector3(0, 0.05, 5.35)
	player.velocity = Vector3.ZERO
	camera.look_at(Vector3(0, 1.5, 6))
	await _frames(5)
	interaction.call("interact")
	await _frames(5)
	_check(interaction.get("held_item") == bag, "A wall cannot accept luggage or swallow it")
	player.position = Vector3(0, 0.05, 4.8)
	camera.rotation = Vector3.ZERO
	Input.action_press("move_backward")
	await _frames(80)
	Input.action_release("move_backward")
	_check(player.position.z < 5.8, "The player cannot walk through the hangar wall")
	world.call("set_paused", true)
	await process_frame
	_check(paused and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "Pause freezes the world and releases the cursor")
	world.call("set_paused", false)
	_check(not paused, "Resume unpauses the world")
	world.queue_free()
	await process_frame
	print("MVP TESTS: %s" % ("PASS" if failures == 0 else "FAIL (%d)" % failures))
	quit(0 if failures == 0 else 1)
