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

func _aim_and_interact(camera: Camera3D, interaction: RayCast3D, point: Vector3) -> void:
	camera.look_at(point)
	await physics_frame
	await physics_frame
	interaction.call("interact")

func _run() -> void:
	var scene: PackedScene = load("res://scenes/world/main.tscn")
	var world: Node3D = scene.instantiate()
	root.add_child(world)
	current_scene = world
	var bench: StaticBody3D = world.get_node("Hangar").get_node("%Workbench")
	var dock: Marker3D = bench.get_node("BinDock")
	var bin: RigidBody3D = dock.get_child(0) as RigidBody3D
	var contents: Node3D = bin.get_node("%Contents")
	var player: CharacterBody3D = world.get_node("Player")
	var camera: Camera3D = player.get_node("%Camera3D")
	var interaction: RayCast3D = player.get_node("%Interaction")
	player.set_physics_process(false)
	player.global_position = bench.to_global(Vector3(-0.74, 0.2, 0.95))
	var item_scene: PackedScene = load("res://scenes/items/find_item.tscn")
	var item: FindItem = item_scene.instantiate()
	item.item_data = FindItemRegistry.get_item_data(&"toy_duck")
	world.add_child(item)
	item.position = Vector3(0, -10, 0)
	await physics_frame

	interaction.call("pick_up_direct", item)
	var tray: CollisionShape3D = bench.get_node("StagingTray")
	await _aim_and_interact(camera, interaction, tray.global_position)
	_check(item.get_parent() == bench, "E stages a held find on the tray")

	await _aim_and_interact(camera, interaction, item.global_position + Vector3.UP * 0.035)
	_check(interaction.get("held_item") == item, "A staged find can be picked up again")
	await _aim_and_interact(camera, interaction, bin.to_global(Vector3(0, 0.028, 0)))
	_check(item.get_parent() == contents, "E places the find inside the bin")

	var local_pose: Transform3D = item.transform
	await _aim_and_interact(camera, interaction, bin.to_global(Vector3(0.085, 0.211, 0.145)))
	_check(interaction.get("held_item") == bin and item.get_parent() == contents and item.collision_layer == 0,
		"E lifts the loaded bin; its contents stay inside and clear of the interaction ray")

	var other: FindItem = item_scene.instantiate()
	world.add_child(other)
	other.position = Vector3(0, -10, 0)
	var empty_opening: Dictionary = bench.call("get_find_drop", other, dock.global_position)
	_check(empty_opening.is_empty(), "An empty recess refuses loose finds")
	var cradle: CollisionShape3D = bench.get_node("BinCradle")
	await _aim_and_interact(camera, interaction, cradle.global_position)
	_check(bin.get_parent() == dock and bin.global_transform.is_equal_approx(dock.global_transform)
		and interaction.get("held_item") == null, "E returns the bin to the exact recessed pose")
	_check(item.get_parent() == contents and item.transform.is_equal_approx(local_pose) and item.collision_layer == 2,
		"Reseating keeps the original item in place and makes it pickable again")
	await physics_frame
	var occupied: Dictionary = bench.call("get_find_drop", other, item.global_position)
	_check(occupied.is_empty(), "A second find cannot overlap the first one in the bin")

	world.queue_free()
	await process_frame
	quit.call_deferred(0 if failures == 0 else 1)
