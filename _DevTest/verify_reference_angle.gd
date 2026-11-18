extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _wait_frames(count: int) -> void:
	for index: int in range(count):
		await physics_frame

func _capture(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	image.save_png("res://_DevTest/screenshots/" + filename + ".png")
	print("CAPTURE: " + filename)

func _run() -> void:
	root.size = Vector2i(1280, 720)
	var packed: PackedScene = load("res://scenes/world/main.tscn")
	var world: Node3D = packed.instantiate()
	root.add_child(world)
	current_scene = world
	world.get_node("HUD").visible = false
	var env: Environment = world.get_node("Hangar/WorldEnvironment").environment
	print("FOG_ENABLED=", env.volumetric_fog_enabled, " DENSITY=", env.volumetric_fog_density)
	print("CAGE_Z=", world.get_node("Hangar/Equipment/LeftCage").position.z)
	var player: CharacterBody3D = world.get_node("Player")
	var camera: Camera3D = player.get_node("%Camera3D")
	print("CAM_ENV_OVERRIDE=", camera.environment != null)
	await _wait_frames(150)
	player.position = Vector3(0.9, 0.05, 5.6)
	player.velocity = Vector3.ZERO
	camera.look_at(Vector3(-1.2, 1.05, -0.6))
	await _wait_frames(10)
	await _capture("ref_angle_01")
	player.position = Vector3(1.5, 0.05, 1.7)
	player.velocity = Vector3.ZERO
	camera.look_at(Vector3(3.4, 1.35, 0.3))
	await _wait_frames(10)
	await _capture("ref_angle_02_bench")
	player.position = Vector3(1.3, 0.05, 3.0)
	player.velocity = Vector3.ZERO
	camera.look_at(Vector3(-0.55, 1.35, 0.4))
	await _wait_frames(10)
	await _capture("ref_angle_03_scanner")
	print("REFERENCE ANGLE CHECK COMPLETE")
	quit()