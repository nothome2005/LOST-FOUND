extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var packed: PackedScene = load("res://scenes/world/main.tscn")
	var world: Node3D = packed.instantiate()
	root.add_child(world)
	current_scene = world
	var dust: Node = world.get_node_or_null("Hangar/Lighting/SunbeamDust")
	if DisplayServer.get_name() != "headless":
		var stage: String = "after" if dust != null else "before"
		await create_timer(1.8).timeout
		var player: CharacterBody3D = world.get_node("Player")
		var camera: Camera3D = player.get_node("%Camera3D")
		player.position = Vector3(0.9, 0.05, 5.6)
		player.velocity = Vector3.ZERO
		camera.look_at(Vector3(0.15, 1.55, -1.6))
		await _capture("hangar_windows_%s" % stage)
	if dust == null or dust.find_children("*", "GPUParticles3D", false, false).is_empty():
		printerr("FAIL: The gameplay hangar has no sunbeam dust emitters.")
		quit(1)
		return
	var walls: Node = world.get_node("Hangar/Architecture/Walls")
	var floor_meshes: Node = world.get_node("Hangar/Architecture/Floor")
	for window_name: String in ["RightRear", "RightMiddle"]:
		if not _uses_material(walls.get_node(window_name), "res://resources/materials/world/hangar_glazing.tres"):
			printerr("FAIL: %s is missing its glazing shader." % window_name)
			quit(1)
			return
	if not _uses_material(floor_meshes, "res://resources/materials/world/hangar_concrete.tres"):
		printerr("FAIL: Concrete material is missing from the imported hangar floor.")
		quit(1)
		return
	print("PASS: The gameplay hangar has dust, the glazing shader and concrete.")
	quit()

func _uses_material(parent: Node, expected_path: String) -> bool:
	for node: Node in parent.find_children("*", "MeshInstance3D", true, false):
		var instance: MeshInstance3D = node as MeshInstance3D
		for surface: int in instance.mesh.get_surface_count():
			var material: Material = instance.get_active_material(surface)
			if material != null and material.resource_path == expected_path:
				return true
	return false

func _capture(filename: String) -> void:
	await create_timer(1.8).timeout
	await RenderingServer.frame_post_draw
	var screenshot: Image = root.get_texture().get_image()
	if screenshot.save_png("res://_DevTest/screenshots/" + filename + ".png") != OK:
		printerr("Cannot save screenshot " + filename)
