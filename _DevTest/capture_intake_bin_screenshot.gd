extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	root.size = Vector2i(1280, 720)
	var scene: PackedScene = load("res://scenes/world/main.tscn")
	var world: Node3D = scene.instantiate()
	root.add_child(world)
	current_scene = world

	for i in range(25):
		await process_frame

	var bench: StaticBody3D = world.get_node("Hangar/%Workbench")
	var dock: Marker3D = bench.get_node("BinDock")
	var bin: RigidBody3D = dock.get_child(0) as RigidBody3D
	var player: CharacterBody3D = world.get_node("Player")
	var camera: Camera3D = player.get_node("%Camera3D")
	var interaction: RayCast3D = player.get_node("%Interaction")

	player.set_physics_process(false)
	# Position camera for a clear, crisp closeup view of the intake bin on the workbench
	player.global_position = Vector3(1.85, 0.05, bin.global_position.z)
	player.rotation = Vector3(0, -PI * 0.5, 0)
	camera.look_at(bin.global_position + Vector3(0, 0.08, 0))

	# Spawn an item inside the bin to showcase contents and outlined edges
	var item_scene: PackedScene = load("res://scenes/items/find_item.tscn")
	var item: FindItem = item_scene.instantiate()
	item.item_data = FindItemRegistry.get_item_data(&"toy_duck")
	world.add_child(item)
	item.global_transform = Transform3D(Basis(Vector3.UP, deg_to_rad(25.0)), bin.global_position + Vector3(0, 0.08, 0))
	item.freeze = true

	for i in range(25):
		await process_frame

	var img: Image = root.get_texture().get_image()
	if img != null:
		var shot_path: String = "res://_DevTest/screenshots/workbench_intake_bin_outline.png"
		img.save_png(ProjectSettings.globalize_path(shot_path))
		print("Saved visual verification screenshot to: " + shot_path)

	world.queue_free()
	await process_frame
	quit.call_deferred(0)
