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

func _frames(count: int) -> void:
	for index: int in range(count):
		await physics_frame

func _run() -> void:
	var packed: PackedScene = load("res://scenes/world/main.tscn")
	var world: Node3D = packed.instantiate()
	root.add_child(world)
	current_scene = world
	await _frames(30)
	var player: CharacterBody3D = world.get_node("Player")
	var camera: Camera3D = player.get_node("%Camera3D")
	var interaction: RayCast3D = player.get_node("%Interaction")
	var bag: RigidBody3D = world.get_node("Baggage/StarterCase")
	var hangar: Node3D = world.get_node("Hangar")
	var bench: StaticBody3D = hangar.get_node("%Workbench")
	var mat: CollisionShape3D = bench.get_node("MatCollision")
	player.position = Vector3(0, 0.05, 2.2)
	player.velocity = Vector3.ZERO
	camera.look_at(bag.global_position + Vector3(0, 0.15, 0))
	await _frames(5)
	interaction.call("interact")
	await _frames(20)
	player.position = Vector3(0.2, 0.05, 0.6)
	camera.look_at(Vector3(2.65, 0.91, 0.3))
	await _frames(5)
	interaction.call("interact")
	await _frames(30)
	_check(interaction.get("held_item") == null, "Workbench accepts carried luggage")
	var mat_center: Vector3 = mat.global_position
	var mat_shape: BoxShape3D = mat.shape as BoxShape3D
	var resting_point: Vector3 = mat_center + Vector3.UP * (mat_shape.size.y * 0.5)
	_check(bag.global_position.distance_to(resting_point) < 0.01, "Bag snaps to the dedicated mat position, not the crosshair")
	_check((-bag.global_basis.z).dot(Vector3.LEFT) > 0.999, "Bag faces the operator regardless of approach angle")
	_check(bag.freeze, "Docked bag stays fixed instead of falling or sliding")
	var pose: Transform3D = bag.global_transform
	bag.apply_central_impulse(Vector3(10, 4, 0))
	await _frames(20)
	_check(bag.global_transform.is_equal_approx(pose), "Physics impulses cannot dislodge docked luggage")
	var second: RigidBody3D = world.get_node("Baggage/PinkBag")
	player.position = Vector3(0, 0.05, 1.2)
	player.velocity = Vector3.ZERO
	camera.look_at(second.global_position + Vector3(0, 0.12, 0))
	await _frames(5)
	interaction.call("interact")
	await _frames(20)
	player.position = Vector3(0, 0.05, 0)
	camera.look_at(Vector3(2.65, 0.91, 0.65))
	await _frames(5)
	interaction.call("interact")
	await _frames(20)
	_check(interaction.get("held_item") == second, "Occupied workbench refuses a second suitcase, including at the edge")
	world.queue_free()
	await process_frame
	print("WORKBENCH TESTS: %s" % ("PASS" if failures == 0 else "FAIL"))
	quit(0 if failures == 0 else 1)
