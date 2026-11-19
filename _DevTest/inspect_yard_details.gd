extends SceneTree

var camera: Camera3D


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
	camera = Camera3D.new()
	camera.fov = 62.0
	camera.far = 2000.0
	world.add_child(camera)
	camera.make_current()
	var player: CharacterBody3D = world.get_node("Player")
	player.position = Vector3(24, 0.05, 14)
	player.velocity = Vector3.ZERO
	await _frames(60)

	await _shot(Vector3(25.4, 1.6, 6.0), Vector3(27.86, 1.5, 6.0), "detail_fence_sign")
	await _shot(Vector3(30.5, 1.6, 14.0), Vector3(34.5, 1.2, 14.0), "detail_taxi_sign")
	await _shot(Vector3(20, 2.4, 10), Vector3(30, 1.0, 8), "detail_gate_props")
	await _shot(Vector3(120, 160, 0), Vector3(120, 0, 0), "detail_airfield_top")
	await _shot(Vector3(145, 1.7, -330), Vector3(145, 1.6, 0), "detail_runway_eye")
	await _shot(Vector3(100, 1.7, -190), Vector3(100, 1.6, 0), "detail_taxi_eye")
	await _shot(Vector3(13.5, 1.6, 6.5), Vector3(14.5, 0.8, 11.5), "detail_tug_close")
	quit(0)


func _shot(position: Vector3, target: Vector3, filename: String) -> void:
	camera.position = position
	camera.look_at(target)
	for index: int in range(4):
		await physics_frame
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	image.save_png("res://_DevTest/screenshots/" + filename + ".png")
	print("CAPTURE: " + filename)