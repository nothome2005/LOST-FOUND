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
	print("--- Running Intake Bin Gravity Drop & Visual Outline Test ---")
	root.size = Vector2i(1280, 720)
	var scene: PackedScene = load("res://scenes/world/main.tscn")
	var world: Node3D = scene.instantiate()
	root.add_child(world)
	current_scene = world
	await _frames(20)

	var bench: StaticBody3D = world.get_node("Hangar").get_node("%Workbench")
	var dock: Marker3D = bench.get_node("BinDock")
	var bin: RigidBody3D = dock.get_child(0) as RigidBody3D
	var contents: Node3D = bin.get_node("%Contents")
	var player: CharacterBody3D = world.get_node("Player")
	var camera: Camera3D = player.get_node("%Camera3D")
	var interaction: RayCast3D = player.get_node("%Interaction")
	var focus_highlight: Node = player.get_node("FocusHighlight")

	player.set_physics_process(false)
	# Position player standing in front of the table edge, facing +X towards the bin
	player.global_position = Vector3(1.80, 0.05, bin.global_position.z)
	player.rotation = Vector3(0, -PI * 0.5, 0)
	camera.look_at(bin.global_position + Vector3(0, 0.05, 0))
	await _frames(25)

	# 1. Spawn a findable item and pick it up
	var item_scene: PackedScene = load("res://scenes/items/find_item.tscn")
	var item: FindItem = item_scene.instantiate()
	item.item_data = FindItemRegistry.get_item_data(&"toy_duck")
	world.add_child(item)
	item.global_position = player.global_position + Vector3.DOWN * 5.0
	await _frames(2)

	interaction.call("pick_up_direct", item)
	_check(interaction.get("held_item") == item, "Player picked up FindItem")
	await _frames(25)
	print("Player pos: ", player.global_position)
	print("Camera pos: ", camera.global_position)
	print("Camera basis: ", camera.global_transform.basis)
	print("Anchor pos: ", interaction.carry_anchor.global_position)
	print("Item pos: ", item.global_position)

	# 2. Aim at intake bin while holding item: verify focus highlight and context prompt
	camera.look_at(bin.global_position + Vector3(0, 0.04, 0))
	await _frames(20)
	interaction.force_raycast_update()
	interaction.call("_update_context")
	await _frames(5)

	var current_focus: RigidBody3D = interaction.get("_last_focus") as RigidBody3D
	_check(current_focus == bin, "Aiming at intake bin with held item focuses/highlights the bin")
	var meshes: Array = focus_highlight.get("_meshes") as Array
	_check(meshes.size() > 0, "Focus highlight applied outline overlay to bin meshes")

	# 3. Test Gravity Release / Drop ("Отпустить")
	# When player presses RMB (throw_item), it gently releases the item under gravity
	var initial_item_pos: Vector3 = item.global_position
	interaction.call("throw_item")
	_check(interaction.get("held_item") == null, "Player released item via throw_item / RMB")
	_check(not item.freeze, "Released item has freeze = false (physics active)")
	_check(item.linear_velocity.length() < 1.5, "Released item drops gently without high-speed cannonball velocity")

	# Simulate gravity drop over 40 physics frames (~0.66s)
	await _frames(45)

	print("Bin pos: ", bin.global_position)
	print("Initial item pos: ", initial_item_pos)
	print("Landed item pos: ", item.global_position)
	print("Item local to bin: ", bin.to_local(item.global_position))
	print("floor_size: ", bin.get("floor_size"))
	print("floor_height: ", bin.get("floor_height"))

	# Check item fell under gravity and landed inside the bin cavity
	_check(item.global_position.y < initial_item_pos.y, "Item fell downwards under gravity")
	var is_in_bin: bool = bin.call("is_over_bin", item.global_position)
	_check(is_in_bin, "Item landed physically inside the intake bin cavity under gravity")

	# 4. Lifting the bin captures gravity-dropped items into contents
	interaction.call("pick_up_direct", bin)
	_check(interaction.get("held_item") == bin, "Player picked up the intake bin")
	_check(item.get_parent() == contents, "Gravity-dropped item was captured into bin contents when lifted")
	_check(item.freeze, "Contained item is frozen while bin is carried")

	# 5. Place bin back into dock
	bench.call("dock_bin", bin)
	interaction.set("held_item", null)
	_check(bin.get_parent() == dock, "Bin returned to workbench dock")
	_check(item.get_parent() == contents, "Item remains safely inside contents")

	# 6. Capture a screenshot if rendering is available
	camera.position = player.to_local(bench.to_global(Vector3(-0.74, 1.35, 0.70)))
	camera.look_at(bin.global_position + Vector3(0, 0.05, 0))
	for i in range(10):
		await process_frame

	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var shot_dir: String = "res://_DevTest/screenshots"
		DirAccess.make_dir_absolute(ProjectSettings.globalize_path(shot_dir))
		var img: Image = root.get_texture().get_image()
		if img != null:
			var shot_path: String = shot_dir + "/intake_bin_gravity_drop.png"
			img.save_png(ProjectSettings.globalize_path(shot_path))
			print("Screenshot saved to: " + shot_path)

	world.queue_free()
	await _frames(5)
	print("--- Intake Bin Gravity Tests Complete: %s (Failures: %d) ---" % [
		"PASS" if failures == 0 else "FAIL", failures
	])
	quit.call_deferred(0 if failures == 0 else 1)
