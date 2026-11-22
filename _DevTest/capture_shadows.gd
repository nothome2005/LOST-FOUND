@tool
extends SceneTree

const BIRD_SCENE: String = "res://scenes/world/birds/bird.tscn"
const SCREENSHOT_PATH: String = "res://_DevTest/screenshots/shadow_check.png"

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	root.size = Vector2i(1280, 720)
	
	var env_node := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.5, 0.7, 0.9)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.8, 0.8, 0.8)
	env_node.environment = env
	root.add_child(env_node)
	
	var sun := DirectionalLight3D.new()
	sun.basis = Basis(Vector3(0.277, -0.452, 0.848), Vector3(0.0, 0.882, 0.471), Vector3(-0.961, -0.130, 0.245))
	sun.light_energy = 2.0
	sun.shadow_enabled = true
	root.add_child(sun)
	
	# Concrete ground
	var ground := MeshInstance3D.new()
	var ground_mesh := PlaneMesh.new()
	ground_mesh.size = Vector2(50.0, 50.0)
	var ground_mat := StandardMaterial3D.new()
	ground_mat.albedo_color = Color(0.65, 0.67, 0.64)
	ground.mesh = ground_mesh
	ground.material_override = ground_mat
	root.add_child(ground)
	
	# Camera looking directly at the shadow on the ground
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.position = Vector3(0.0, 6.0, 6.0)
	cam.look_at(Vector3(0.0, 0.0, 0.0))
	cam.fov = 55.0
	cam.make_current()
	
	# Bird positioned so its shadow lands directly at origin (0, 0, 0)
	var bird_scene: PackedScene = load(BIRD_SCENE)
	var bird: Node3D = bird_scene.instantiate() as Node3D
	# If ground_y = 0, bird at Y = 10:
	# shadow_pos.x = bird.x + (10 / 0.4706) * -0.8478 = bird.x - 18.015
	# shadow_pos.z = bird.z + (10 / 0.4706) * -0.2445 = bird.z - 5.195
	# For shadow to be at (0, 0, 0): bird must be at (18.015, 10.0, 5.195)!
	bird.set("orbit_center", Vector3(18.015, 10.0, 5.195))
	bird.set("orbit_radius", 0.001)
	bird.set("orbit_height", 10.0)
	bird.set("flight_speed", 0.0)
	root.add_child(bird)
	
	for i in range(20):
		await process_frame
	await RenderingServer.frame_post_draw
	
	var img: Image = root.get_texture().get_image()
	if img != null:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://_DevTest/screenshots"))
		img.save_png(ProjectSettings.globalize_path(SCREENSHOT_PATH))
		print("SUCCESS: Captured shadow_check.png")
	
	quit(0)
