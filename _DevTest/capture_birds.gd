@tool
extends SceneTree

const BIRD_SCENE: String = "res://scenes/world/birds/bird.tscn"
const FLOCK_SCENE: String = "res://scenes/world/birds/bird_flock.tscn"
const SCREENSHOT_PATH: String = "res://_DevTest/screenshots/birds_check.png"

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	root.size = Vector2i(1280, 720)
	
	# Environment
	var env_node := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.48, 0.68, 0.88) # Sky blue
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.75, 0.80)
	env_node.environment = env
	root.add_child(env_node)
	
	# Sun matching the game's sun angle in hangar.tscn
	var sun := DirectionalLight3D.new()
	sun.basis = Basis(Vector3(0.277, -0.452, 0.848), Vector3(0.0, 0.882, 0.471), Vector3(-0.961, -0.130, 0.245))
	sun.light_color = Color(1.0, 0.92, 0.82)
	sun.light_energy = 2.2
	sun.shadow_enabled = true
	root.add_child(sun)
	
	# Concrete / asphalt airfield ground
	var ground := MeshInstance3D.new()
	var ground_mesh := PlaneMesh.new()
	ground_mesh.size = Vector2(120.0, 120.0)
	var ground_mat := StandardMaterial3D.new()
	ground_mat.albedo_color = Color(0.52, 0.54, 0.50) # Runway asphalt gray
	ground.mesh = ground_mesh
	ground.material_override = ground_mat
	root.add_child(ground)
	
	# Camera looking over the yard: bird flying overhead, shadow visible on ground
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.position = Vector3(5.0, 2.0, 18.0)
	cam.look_at(Vector3(0.0, 5.0, 0.0))
	cam.fov = 68.0
	cam.make_current()
	
	# Bird flock
	var flock_scene: PackedScene = load(FLOCK_SCENE)
	var flock: Node3D = flock_scene.instantiate() as Node3D
	flock.set("flock_center", Vector3(0.0, 8.0, 0.0))
	flock.set("base_radius", 9.0)
	flock.set("base_height", 8.0)
	flock.set("base_speed", 5.5)
	root.add_child(flock)
	
	# Wait for frames to simulate and render
	for i in range(35):
		await process_frame
	await RenderingServer.frame_post_draw
	
	var img: Image = root.get_texture().get_image()
	if img != null:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://_DevTest/screenshots"))
		img.save_png(ProjectSettings.globalize_path(SCREENSHOT_PATH))
		print("SUCCESS: Captured birds_check.png")
	
	quit(0)
