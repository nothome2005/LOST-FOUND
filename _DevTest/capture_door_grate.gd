extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var world: Node3D = load("res://scenes/world/main.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	var camera := Camera3D.new()
	camera.fov = 72.0
	root.add_child(camera)
	camera.make_current()
	root.size = Vector2i(1414, 1128)
	for index: int in range(90):
		await process_frame
	await _shot(camera, Vector3(2.45, 1.58, 4.02), Vector3(4.0, 1.62, 4.0), "grate_inside")
	await _shot(camera, Vector3(3.55, 1.36, 3.66), Vector3(4.0, 1.52, 4.0), "grate_close")
	await _shot(camera, Vector3(3.68, 1.44, 4.16), Vector3(4.0, 1.53, 3.95), "grate_oblique")
	await _shot(camera, Vector3(3.5, 1.8, 3.86), Vector3(4.0, 1.38, 4.0), "grate_sill_down")
	print("GRATE CAPTURE COMPLETE")
	quit()

func _shot(camera: Camera3D, from: Vector3, to: Vector3, filename: String) -> void:
	camera.position = from
	camera.look_at(to)
	for index: int in range(6):
		await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	image.save_png("res://_DevTest/screenshots/" + filename + ".png")
	print("CAPTURE: " + filename)
