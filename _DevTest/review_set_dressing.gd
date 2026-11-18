extends SceneTree


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var hangar_scene: PackedScene = load("res://scenes/world/hangar.tscn")
	var hangar: Node3D = hangar_scene.instantiate()
	root.add_child(hangar)
	current_scene = hangar
	var camera := Camera3D.new()
	camera.fov = 68.0
	hangar.add_child(camera)
	camera.make_current()
	root.size = Vector2i(1280, 720)
	var shots := {
		"set_dressing_rear_wall": [Vector3(0.6, 1.6, 0.6), Vector3(2.4, 1.6, -5.9)],
		"set_dressing_rear_corner": [Vector3(1.2, 1.5, -2.2), Vector3(3.3, 0.5, -5.6)],
		"set_dressing_rack": [Vector3(0.9, 1.5, 2.4), Vector3(2.4, 0.9, 5.6)],
		"set_dressing_conduit": [Vector3(-1.1, 1.7, 1.3), Vector3(-3.8, 3.1, 1.6)],
		"set_dressing_ceiling": [Vector3(1.4, 1.6, 4.6), Vector3(-0.6, 4.0, -1.6)],
		"set_dressing_left_pallet": [Vector3(-1.2, 1.4, 2.2), Vector3(-3.4, 0.5, 0.6)],
		"set_dressing_workbench": [Vector3(1.7, 1.5, 2.1), Vector3(3.4, 0.6, 0.6)],
		"set_dressing_hose_reel": [Vector3(-1.6, 2.1, 3.0), Vector3(-3.9, 1.9, 1.5)],
		"set_dressing_speaker": [Vector3(0.8, 2.4, 2.8), Vector3(2.4, 3.3, 5.9)],
		"set_dressing_camera": [Vector3(-1.8, 2.9, 3.4), Vector3(-3.85, 3.55, 5.25)],
		"set_dressing_toolbox": [Vector3(1.85, 1.30, 0.45), Vector3(2.75, 0.98, -0.62)],
		"set_dressing_toolbox_top": [Vector3(2.0, 1.62, 0.25), Vector3(2.72, 1.02, -0.62)],
		"set_dressing_toolbox_inside": [Vector3(2.45, 1.85, -0.15), Vector3(2.72, 1.06, -0.62)],
	}
	for shot_name: String in shots:
		var shot: Array = shots[shot_name]
		camera.position = shot[0]
		camera.look_at(shot[1])
		await _capture(shot_name)
	print("SET DRESSING REVIEW COMPLETE")
	quit()


func _capture(filename: String) -> void:
	for index: int in range(4):
		await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	image.save_png("res://_DevTest/screenshots/" + filename + ".png")
	print("CAPTURE: " + filename)
