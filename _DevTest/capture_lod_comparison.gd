extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	root.size = Vector2i(1280, 720)

	var env_node := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.2, 0.22, 0.25)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.6, 0.6, 0.6)
	env_node.environment = env
	root.add_child(env_node)

	var light := DirectionalLight3D.new()
	root.add_child(light)
	light.position = Vector3(2, 5, 3)
	light.look_at(Vector3.ZERO)

	# Camera at origin looking along -Z
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.position = Vector3(0, 0.5, 0)
	camera.look_at(Vector3(0, 0.2, -5.0))
	camera.fov = 60.0
	camera.make_current()

	# Bag 1 (Close up, 1.2m away -> HighPoly LOD active)
	var bag_close: PileBag = load("res://scenes/items/spinner_suitcase_pile.tscn").instantiate() as PileBag
	bag_close.position = Vector3(-0.4, 0.1, -1.2)
	bag_close.rotation_degrees = Vector3(15, 25, 0)
	bag_close.freeze = true
	root.add_child(bag_close)

	# Bag 2 (Duck bag, 1.3m away -> HighPoly LOD active)
	var bag_duck: PileBag = load("res://scenes/items/duck_bag_pile.tscn").instantiate() as PileBag
	bag_duck.position = Vector3(0.4, 0.1, -1.3)
	bag_duck.rotation_degrees = Vector3(10, -20, 0)
	bag_duck.freeze = true
	root.add_child(bag_duck)

	# Wait a few frames for rendering to stabilize
	for i in range(15):
		await process_frame
	await RenderingServer.frame_post_draw

	var img_close: Image = root.get_texture().get_image()
	img_close.save_png("res://_DevTest/screenshots/lod_closeup_highpoly.png")
	print("Captured lod_closeup_highpoly.png")

	# Now move camera back to 5.0m to see Low-Poly LOD
	camera.position = Vector3(0, 0.8, 4.0)
	camera.look_at(Vector3(0, 0.2, -1.2))

	for i in range(15):
		await process_frame
	await RenderingServer.frame_post_draw

	var img_distant: Image = root.get_texture().get_image()
	img_distant.save_png("res://_DevTest/screenshots/lod_distant_lowpoly.png")
	print("Captured lod_distant_lowpoly.png")

	quit(0)
