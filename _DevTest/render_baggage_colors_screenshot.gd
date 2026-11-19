extends SceneTree

const SHOT_PATH: String = "res://_DevTest/screenshots/baggage_color_pile.png"
const BAGS: Array[String] = [
	"duck_bag",
	"leather_trunk",
	"metal_case",
	"spinner_suitcase",
	"travel_duffel"
]

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	print("Setting up baggage color pile screenshot...")
	var env: WorldEnvironment = WorldEnvironment.new()
	var env_res: Environment = Environment.new()
	env_res.background_mode = Environment.BG_COLOR
	env_res.background_color = Color(0.12, 0.14, 0.16)
	env_res.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env_res.ambient_light_color = Color(0.4, 0.45, 0.5)
	env.environment = env_res
	root.add_child(env)

	var light: DirectionalLight3D = DirectionalLight3D.new()
	light.transform = Transform3D().looking_at(Vector3(-0.5, -1.0, -0.6).normalized(), Vector3.UP)
	light.light_energy = 1.2
	root.add_child(light)

	var camera: Camera3D = Camera3D.new()
	root.add_child(camera)
	camera.position = Vector3(0.0, 1.8, 3.2)
	camera.look_at(Vector3(0.0, 0.2, 0.0), Vector3.UP)
	camera.current = true

	# Spawn bags in two neat rows showcasing distinct colors
	for i: int in range(10):
		var bag_type: String = BAGS[i % BAGS.size()]
		var scene_path: String = "res://scenes/items/%s_pile.tscn" % bag_type
		var packed: PackedScene = load(scene_path) as PackedScene
		var bag: PileBag = packed.instantiate() as PileBag
		var col: int = i % 5
		var row: int = i / 5
		bag.position = Vector3(float(col - 2) * 0.7, float(row) * 0.35, float(row) * -0.5)
		bag.freeze = true
		root.add_child(bag)

	# Wait a couple frames for rendering
	for frame in range(4):
		await process_frame

	var img: Image = root.get_viewport().get_texture().get_image()
	if img != null:
		var dir := SHOT_PATH.get_base_dir()
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
		img.save_png(ProjectSettings.globalize_path(SHOT_PATH))
		print("Screenshot successfully saved to: ", SHOT_PATH)
	else:
		printerr("FAIL: Could not grab viewport texture.")

	quit(0)
