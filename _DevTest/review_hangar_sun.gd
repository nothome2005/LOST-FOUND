extends SceneTree


func _initialize() -> void:
	_run.call_deferred()


func _frames(count: int) -> void:
	for index: int in range(count):
		await physics_frame


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var world: Node3D = load("res://scenes/world/main.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	await _frames(30)
	var hud: Node = world.get_node_or_null("HUD")
	if hud != null:
		hud.visible = false
	var camera := Camera3D.new()
	camera.fov = 70.0
	camera.far = 2000.0
	world.add_child(camera)
	camera.make_current()
	var shots := {
		"hangar_sun_left_floor": [Vector3(2.2, 1.7, 3.6), Vector3(-2.5, 0.4, -1.0)],
		"hangar_sun_left_wall": [Vector3(2.4, 1.9, 1.0), Vector3(-3.9, 1.6, -2.0)],
		"hangar_sun_windows": [Vector3(-0.5, 1.7, 1.5), Vector3(3.9, 3.0, -0.5)],
		"hangar_sun_floor_wide": [Vector3(0.0, 2.6, 4.0), Vector3(-2.0, 0.0, -2.5)],
		"hangar_sun_rear_grid": [Vector3(1.6, 1.8, -1.4), Vector3(-1.3, 1.7, -5.9)],
	}
	for shot_name: String in shots:
		var shot: Array = shots[shot_name]
		camera.position = shot[0]
		camera.look_at(shot[1])
		await _capture(shot_name)
	print("HANGAR SUN REVIEW COMPLETE")
	quit()


func _capture(filename: String) -> void:
	for index: int in range(4):
		await physics_frame
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	image.save_png("res://_DevTest/screenshots/" + filename + ".png")
	print("CAPTURE: " + filename)
