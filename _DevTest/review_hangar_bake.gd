extends SceneTree


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var hangar_scene: PackedScene = load("res://scenes/world/hangar.tscn")
	var hangar: Node3D = hangar_scene.instantiate()
	root.add_child(hangar)
	current_scene = hangar
	var camera := Camera3D.new()
	camera.fov = 70.0
	hangar.add_child(camera)
	camera.make_current()
	root.size = Vector2i(1280, 720)
	var shots := {
		"hangar_bake_inside_front_up": [Vector3(0.0, 1.4, -4.4), Vector3(0.0, 4.6, 6.0)],
		"hangar_bake_inside_rear_up": [Vector3(0.0, 1.4, 4.4), Vector3(0.0, 4.6, -6.0)],
		"hangar_bake_inside_rear": [Vector3(0.9, 1.6, 5.4), Vector3(0.0, 2.2, -5.0)],
		"hangar_bake_inside_ridge": [Vector3(2.6, 1.2, 3.4), Vector3(-1.0, 4.8, -2.0)],
	}
	for shot_name: String in shots:
		var shot: Array = shots[shot_name]
		camera.position = shot[0]
		camera.look_at(shot[1])
		await _capture(shot_name)
	print("HANGAR BAKE REVIEW COMPLETE")
	quit()


func _capture(filename: String) -> void:
	for index: int in range(4):
		await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	image.save_png("res://_DevTest/screenshots/" + filename + ".png")
	print("CAPTURE: " + filename)
