extends SceneTree

const SHOT_PATH: String = "res://_DevTest/screenshots/tags_preview.png"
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
	print("Setting up front-facing camera tags preview...")
	var env: WorldEnvironment = WorldEnvironment.new()
	var env_res: Environment = Environment.new()
	env_res.background_mode = Environment.BG_COLOR
	env_res.background_color = Color(0.12, 0.14, 0.16)
	env_res.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env_res.ambient_light_color = Color(0.7, 0.75, 0.8)
	env.environment = env_res
	root.add_child(env)

	var light: DirectionalLight3D = DirectionalLight3D.new()
	light.transform = Transform3D().looking_at(Vector3(0.3, -0.8, 0.6).normalized(), Vector3.UP)
	light.light_energy = 1.4
	root.add_child(light)

	var camera: Camera3D = Camera3D.new()
	root.add_child(camera)
	# Look from -Z (where the handles and latches are!)
	camera.position = Vector3(0.0, 1.0, -1.8)
	camera.look_at(Vector3(0.0, 0.15, 0.0), Vector3.UP)
	camera.current = true

	for i: int in range(BAGS.size()):
		var bag_type: String = BAGS[i]
		var scene_path: String = "res://scenes/items/%s_pile.tscn" % bag_type
		var packed: PackedScene = load(scene_path) as PackedScene
		var bag: Node = packed.instantiate()
		bag.set("position", Vector3(float(i - 2) * 0.70, 0.0, 0.0))
		bag.set("freeze", true)
		root.add_child(bag)

		if bag.has_method("set_tag"):
			bag.call("set_tag", i, i % 2)

	for frame in range(6):
		await process_frame

	var img: Image = root.get_viewport().get_texture().get_image()
	if img != null:
		var dir := SHOT_PATH.get_base_dir()
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
		img.save_png(ProjectSettings.globalize_path(SHOT_PATH))
		print("Screenshot successfully saved to: ", SHOT_PATH)

	quit(0)
