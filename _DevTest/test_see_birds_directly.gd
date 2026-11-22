@tool
extends SceneTree

const MAIN_SCENE: String = "res://scenes/world/main.tscn"
const SCREENSHOT_PATH: String = "res://_DevTest/screenshots/direct_bird_view.png"

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	root.size = Vector2i(1280, 720)
	
	var main_packed: PackedScene = load(MAIN_SCENE) as PackedScene
	var main: Node3D = main_packed.instantiate() as Node3D
	root.add_child(main)
	current_scene = main
	
	# Wait for ready and simulation
	for i in range(20):
		await process_frame
	
	var flock: BirdFlock = main.get_node_or_null("BirdFlock") as BirdFlock
	assert(flock != null, "BirdFlock must exist")
	
	var bird1: AmbientBird = flock.get_node("Bird_1") as AmbientBird
	var bird1_pos: Vector3 = bird1.global_position
	var shadow_pos: Vector3 = bird1.get_node("%ShadowDecal").global_position
	print("Bird 1 position: ", bird1_pos)
	print("Bird 1 shadow position: ", shadow_pos)
	
	# Create a dedicated test camera looking between bird1 and its shadow
	var cam := Camera3D.new()
	root.add_child(cam)
	# Position camera 15m away looking right at the bird and ground
	cam.position = Vector3(bird1_pos.x - 12.0, 4.0, bird1_pos.z + 10.0)
	cam.look_at(Vector3(bird1_pos.x, 6.0, bird1_pos.z))
	cam.fov = 70.0
	cam.make_current()
	
	for i in range(20):
		await process_frame
	await RenderingServer.frame_post_draw
	
	var img: Image = root.get_texture().get_image()
	if img != null:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://_DevTest/screenshots"))
		img.save_png(ProjectSettings.globalize_path(SCREENSHOT_PATH))
		print("SUCCESS: Captured direct_bird_view.png")
	
	quit(0)
