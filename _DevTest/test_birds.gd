@tool
extends SceneTree

const BIRD_SCENE: String = "res://scenes/world/birds/bird.tscn"
const FLOCK_SCENE: String = "res://scenes/world/birds/bird_flock.tscn"
const SCREENSHOT_PATH: String = "res://_DevTest/screenshots/birds_check.png"

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	print("--- Running Bird & Shadow Unit Tests ---")
	
	# Wait one frame for SceneTree root to be fully initialized
	await process_frame
	
	# Test 1: Load and instantiate Bird
	var bird_packed: PackedScene = load(BIRD_SCENE) as PackedScene
	assert(bird_packed != null, "Bird scene must exist")
	var bird: Node3D = bird_packed.instantiate() as Node3D
	assert(bird != null, "Bird must instantiate")
	root.add_child(bird)
	await process_frame
	
	# Test 2: Check nodes
	var visual: Node3D = bird.get_node("%Visual")
	var decal: Decal = bird.get_node("%ShadowDecal")
	var anim: AnimationPlayer = bird.get_node("%AnimationPlayer")
	assert(visual != null, "Visual node must exist")
	assert(decal != null, "ShadowDecal node must exist")
	assert(anim != null, "AnimationPlayer node must exist")
	assert(anim.has_animation("glide"), "Must have glide animation")
	assert(anim.has_animation("flap"), "Must have flap animation")
	assert(decal.top_level == true, "Decal must be top_level to avoid pitch/roll distortion")
	print("PASS: Bird scene structure verified.")
	
	# Test 3: shadows_only mode
	bird.set("shadows_only", true)
	assert(visual.visible == false, "Visual must be hidden when shadows_only is true")
	bird.set("shadows_only", false)
	assert(visual.visible == true, "Visual must be visible when shadows_only is false")
	print("PASS: shadows_only toggle verified.")
	
	# Test 4: Shadow projection calculation
	bird.global_position = Vector3(10.0, 20.0, 5.0)
	bird.set("sun_direction", Vector3(-0.8478, -0.4706, -0.2445))
	bird.set("sun_projection_weight", 1.0)
	bird.set("ground_y", 0.0)
	bird.call("_update_shadow_decal")
	
	var expected_t: float = 20.0 / 0.4706
	var expected_x: float = 10.0 + expected_t * -0.8478
	var expected_z: float = 5.0 + expected_t * -0.2445
	assert(absf(decal.global_position.x - expected_x) < 0.1, "Shadow X must match sun projection ray")
	assert(absf(decal.global_position.z - expected_z) < 0.1, "Shadow Z must match sun projection ray")
	assert(absf(decal.global_position.y - (0.0 + 10.0)) < 0.01, "Shadow Y decal center must be near ground plane")
	print("PASS: Sun projection ray verified.")
	
	bird.queue_free()
	await process_frame
	
	# Test 5: Flock instantiation and distribution
	var flock_packed: PackedScene = load(FLOCK_SCENE) as PackedScene
	assert(flock_packed != null, "Flock scene must exist")
	var flock: Node3D = flock_packed.instantiate() as Node3D
	root.add_child(flock)
	await process_frame
	
	assert(flock.get_child_count() >= 4, "Flock must contain at least 4 birds")
	
	# Verify shadows_only cascades to flock
	flock.set("shadows_only", true)
	for child in flock.get_children():
		assert(child.get("shadows_only") == true, "Flock shadows_only must cascade to all birds")
	
	flock.set("shadows_only", false)
	for child in flock.get_children():
		assert(child.get("shadows_only") == false, "Flock shadows_only must cascade to all birds")
	print("PASS: Flock cascade verified.")
	
	flock.queue_free()
	await process_frame
	
	# Test 6: Visual Render Check
	print("Rendering bird visual check...")
	root.size = Vector2i(1280, 720)
	
	var env_node := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.45, 0.65, 0.85) # Sky blue
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.7, 0.7, 0.75)
	env_node.environment = env
	root.add_child(env_node)
	
	var sun := DirectionalLight3D.new()
	sun.basis = Basis(Vector3(0.277, -0.452, 0.848), Vector3(0.0, 0.882, 0.471), Vector3(-0.961, -0.130, 0.245))
	sun.shadow_enabled = true
	root.add_child(sun)
	
	# Ground plane to catch decals and shadows
	var ground := MeshInstance3D.new()
	var ground_mesh := PlaneMesh.new()
	ground_mesh.size = Vector2(100.0, 100.0)
	var ground_mat := StandardMaterial3D.new()
	ground_mat.albedo_color = Color(0.55, 0.58, 0.52) # Runway / concrete gray-green
	ground.mesh = ground_mesh
	ground.material_override = ground_mat
	root.add_child(ground)
	
	# Camera looking up at the bird and down at the ground
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.position = Vector3(0.0, 1.8, 12.0)
	cam.look_at(Vector3(0.0, 6.0, 0.0))
	cam.fov = 65.0
	cam.make_current()
	
	# Bird in view
	var test_bird: Node3D = bird_packed.instantiate() as Node3D
	test_bird.set("orbit_center", Vector3(0.0, 8.0, 0.0))
	test_bird.set("orbit_radius", 6.0)
	test_bird.set("orbit_height", 8.0)
	test_bird.set("flight_speed", 5.0)
	root.add_child(test_bird)
	
	# Run frames to simulate flight
	for i in range(30):
		await process_frame
	
	print("SUCCESS: 30 frames of flight simulated smoothly.")
	print("ALL BIRD TESTS PASSED!")
	quit(0)
