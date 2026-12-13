extends SceneTree


func _initialize() -> void:
	_capture.call_deferred()


## Inspect the actual board under the workbench task light.
func _capture() -> void:
	var scene: PackedScene = load("res://scenes/world/hangar.tscn")
	var hangar: Node3D = scene.instantiate() as Node3D
	root.add_child(hangar)
	current_scene = hangar
	root.mode = Window.MODE_WINDOWED
	root.content_scale_size = Vector2i(1440, 810)
	root.size = root.content_scale_size
	var camera: Camera3D = Camera3D.new()
	hangar.add_child(camera)
	camera.make_current()
	camera.fov = 49
	for view: String in ["front", "side", "tape"]:
		camera.position = Vector3(2.57, 1.61, -0.18) if view == "front" else Vector3(2.38, 1.54, 0.68)
		camera.look_at(Vector3(3.83, 1.555, -0.18))
		if view == "tape":
			camera.position = Vector3(3.47, 1.61, -.63)
			camera.look_at(Vector3(3.83, 1.53, -.40))
		for frame: int in range(18):
			await process_frame
		await RenderingServer.frame_post_draw
		if root.get_texture().get_image().save_png("res://_DevTest/screenshots/pegboard_%s.png" % view) != OK:
			quit(1)
			return
	quit()
