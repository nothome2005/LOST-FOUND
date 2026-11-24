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
	for i in range(count):
		await physics_frame

func _run() -> void:
	print("--- Running Test: Intake Bin RMB Release Physics ---")
	var scene: PackedScene = load("res://scenes/world/main.tscn")
	var world: Node3D = scene.instantiate()
	root.add_child(world)
	current_scene = world
	await _frames(10)

	var bench: StaticBody3D = world.get_node("Hangar").get_node("%Workbench")
	var dock: Marker3D = bench.get_node("BinDock")
	var bin: RigidBody3D = dock.get_child(0) as RigidBody3D
	var contents: Node3D = bin.get_node("%Contents")
	var player: CharacterBody3D = world.get_node("Player")
	var camera: Camera3D = player.get_node("%Camera3D")
	var interaction: RayCast3D = player.get_node("%Interaction")

	# === Test Case 1: Release Empty Bin ===
	print("--- Case 1: Empty Bin Release ---")
	player.global_position = Vector3(1.85, 0.05, -0.74)
	player.rotation = Vector3(0, -PI * 0.5, 0) # Facing +X
	camera.rotation = Vector3(0, 0, 0)
	await _frames(2)

	interaction.call("pick_up_direct", bin)
	await _frames(5)
	_check(interaction.get("held_item") == bin, "Player picked up empty intake bin")

	# Press RMB to throw / drop the bin
	interaction.call("throw_item")
	_check(interaction.get("held_item") == null, "Player released empty intake bin via RMB")
	_check(bin.linear_velocity.y <= 0.0, "Empty bin immediate vertical velocity <= 0 (no upward boost, got %f)" % bin.linear_velocity.y)

	var max_vy_case1: float = bin.linear_velocity.y
	for f in range(30):
		await physics_frame
		max_vy_case1 = maxf(max_vy_case1, bin.linear_velocity.y)

	_check(max_vy_case1 <= 0.1, "Empty bin never gained upward velocity during drop (max vy: %f)" % max_vy_case1)
	_check(bin.global_position.y < 1.5, "Empty bin stayed grounded/settling, did not fly up (pos.y: %f)" % bin.global_position.y)

	# Return bin to dock for Case 2
	bench.call("dock_bin", bin)
	await _frames(5)

	# === Test Case 2: Release Bin with Contraband FindItems Inside ===
	print("--- Case 2: Loaded Bin Release ---")
	var item_scene: PackedScene = load("res://scenes/items/find_item.tscn")
	var contraband: FindItem = item_scene.instantiate()
	contraband.item_data = FindItemRegistry.get_item_data(&"antique_pocket_watch")
	world.add_child(contraband)
	contraband.global_position = bin.global_position + Vector3(0, 0.05, 0)
	bin.call("capture_contained_items")
	await _frames(2)
	_check(contents.get_child_count() > 0, "Contraband item placed inside bin contents")

	# Player walks forward slightly while holding bin
	player.velocity = Vector3(1.5, 0.0, 0.0)
	interaction.call("pick_up_direct", bin)
	await _frames(5)
	_check(interaction.get("held_item") == bin, "Player picked up loaded intake bin")

	# Press RMB to throw / drop the loaded bin
	interaction.call("throw_item")
	_check(interaction.get("held_item") == null, "Player released loaded intake bin via RMB")
	_check(bin.linear_velocity.y <= 0.0, "Loaded bin immediate vertical velocity <= 0 (no upward boost, got %f)" % bin.linear_velocity.y)

	var max_vy_case2: float = bin.linear_velocity.y
	var min_y_case2: float = bin.global_position.y
	var max_y_case2: float = bin.global_position.y
	for f in range(40):
		await physics_frame
		max_vy_case2 = maxf(max_vy_case2, bin.linear_velocity.y)
		min_y_case2 = minf(min_y_case2, bin.global_position.y)
		max_y_case2 = maxf(max_y_case2, bin.global_position.y)

	_check(max_vy_case2 <= 0.1, "Loaded bin never gained upward velocity during drop (max vy: %f)" % max_vy_case2)
	_check(max_y_case2 <= 1.4, "Loaded bin never flew up into the air (max y: %f)" % max_y_case2)
	_check(contents.get_child_count() > 0, "Contraband items remained inside bin")

	print("--- Results: %d failures ---" % failures)
	world.queue_free()
	quit(0 if failures == 0 else 1)
