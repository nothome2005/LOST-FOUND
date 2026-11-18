extends SceneTree

var door: Node3D

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var hangar: Node3D = load("res://scenes/world/hangar.tscn").instantiate()
	root.add_child(hangar)
	current_scene = hangar
	door = hangar.get_node("Architecture/Walls/ExitDoor")
	var camera := Camera3D.new()
	camera.fov = 72.0
	hangar.add_child(camera)
	camera.make_current()
	root.size = Vector2i(1280, 720)
	for index: int in range(40):
		await process_frame
	await _shot(camera, Vector3(-2.0, 1.62, 3.4), Vector3(-2.0, 1.3, 6.0), "door_inside_closed")
	await _shot(camera, Vector3(-3.1, 1.62, 4.3), Vector3(-2.0, 1.1, 6.0), "door_inside_angle")
	await _shot(camera, Vector3(-2.0, 2.05, 4.35), Vector3(-2.0, 2.44, 5.95), "door_sign_closeup")
	await _shot(camera, Vector3(-2.15, 1.2, 5.05), Vector3(-2.02, 1.12, 5.98), "door_leaf_closeup")
	await _shot(camera, Vector3(-2.0, 1.62, 7.2), Vector3(-2.0, 1.3, 5.8), "door_outside_closed")
	door.call("toggle_door")
	for index: int in range(80):
		await process_frame
	await _shot(camera, Vector3(-2.0, 1.62, 3.4), Vector3(-2.0, 1.3, 6.0), "door_inside_open")
	await _shot(camera, Vector3(-2.0, 1.62, 7.2), Vector3(-1.6, 1.2, 6.0), "door_outside_open")
	print("DOOR REVIEW COMPLETE")
	quit()

func _shot(camera: Camera3D, from: Vector3, to: Vector3, filename: String) -> void:
	camera.position = from
	camera.look_at(to)
	for index: int in range(4):
		await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	image.save_png("res://_DevTest/screenshots/" + filename + ".png")
	print("CAPTURE: " + filename)
