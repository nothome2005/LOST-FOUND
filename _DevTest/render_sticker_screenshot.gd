extends SceneTree

const SHOT_PATH: String = "res://_DevTest/screenshots/stickers_preview.png"

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var env: WorldEnvironment = WorldEnvironment.new()
	var env_res: Environment = Environment.new()
	env_res.background_mode = Environment.BG_COLOR
	env_res.background_color = Color(0.12, 0.14, 0.16)
	env_res.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env_res.ambient_light_color = Color(0.6, 0.65, 0.7)
	env.environment = env_res
	root.add_child(env)

	var light: DirectionalLight3D = DirectionalLight3D.new()
	light.transform = Transform3D().looking_at(Vector3(-0.3, -1.0, -0.4).normalized(), Vector3.UP)
	light.light_energy = 1.2
	root.add_child(light)

	var camera: Camera3D = Camera3D.new()
	root.add_child(camera)
	camera.position = Vector3(0.0, 1.2, 1.2)
	camera.look_at(Vector3(0.0, 0.0, 0.0), Vector3.UP)
	camera.current = true

	var mat: Material = load("res://resources/materials/baggage/baggage_sticker.tres") as Material
	var quad: QuadMesh = QuadMesh.new()
	quad.material = mat
	quad.size = Vector2(0.2, 0.2)
	quad.orientation = PlaneMesh.FACE_Y

	# Line up 8 stickers in 2 rows of 4
	for i in range(8):
		var mi: MeshInstance3D = MeshInstance3D.new()
		mi.mesh = quad
		var col: int = i % 4
		var row: int = i / 4
		mi.position = Vector3(float(col - 1.5) * 0.28, 0.0, float(row - 0.5) * 0.28)
		mi.set_instance_shader_parameter("sticker_index", i)
		mi.set_instance_shader_parameter("sticker_visible", 1.0)
		root.add_child(mi)

	for frame in range(4):
		await process_frame

	var img: Image = root.get_viewport().get_texture().get_image()
	if img != null:
		var dir: String = SHOT_PATH.get_base_dir()
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
		img.save_png(ProjectSettings.globalize_path(SHOT_PATH))
		print("Saved sticker screenshot to: ", SHOT_PATH)

	quit(0)
