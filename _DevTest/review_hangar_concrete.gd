extends SceneTree

## Capture matching concrete close-ups under the hangar's own lights.
func _initialize() -> void:
	_capture.call_deferred()


## Use the real scene and the same eye height for both material revisions.
func _capture() -> void:
	var scene: PackedScene = load("res://scenes/world/hangar.tscn")
	var hangar: Node3D = scene.instantiate() as Node3D
	root.add_child(hangar)
	current_scene = hangar
	root.mode = Window.MODE_WINDOWED
	root.content_scale_size = Vector2i(1280, 720)
	root.size = root.content_scale_size
	var camera: Camera3D = Camera3D.new()
	hangar.add_child(camera)
	camera.make_current()
	camera.fov = 78.0
	var stage: String = "before" if "--before" in OS.get_cmdline_user_args() else "after"
	for view: String in ["wall", "floor", "front", "detail", "cross"]:
		match view:
			"wall":
				camera.position = Vector3(-2.48, 1.56, 2.92)
				camera.look_at(Vector3(-3.94, .43, 1.95))
			"floor":
				camera.position = Vector3(.2, 1.56, 4.5)
				camera.look_at(Vector3(-.5, 0, 3.2))
			"front":
				camera.position = Vector3(1.55, 1.56, 4.05)
				camera.look_at(Vector3(2.18, .54, 6))
			"detail":
				camera.position = Vector3(-2.91, .98, 1.11)
				camera.look_at(Vector3(-3.89, .34, .82))
			"cross":
				camera.position = Vector3(-2.6, .8, 1.09)
				camera.look_at(Vector3(-1.8, 0, 1.09))
		for frame: int in range(12):
			await process_frame
		await RenderingServer.frame_post_draw
		var path: String = "res://_DevTest/screenshots/concrete_%s_%s.png" % [view, stage]
		if root.get_texture().get_image().save_png(path) != OK:
			quit(1)
			return
		print("Captured ", path)
	quit()
