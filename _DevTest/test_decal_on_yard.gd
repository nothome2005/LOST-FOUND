@tool
extends SceneTree

const MAIN_SCENE: String = "res://scenes/world/main.tscn"
const SCREENSHOT_PATH: String = "res://_DevTest/screenshots/decal_on_yard_check.png"

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	root.size = Vector2i(1280, 720)
	
	var main_packed: PackedScene = load(MAIN_SCENE) as PackedScene
	var main: Node3D = main_packed.instantiate() as Node3D
	root.add_child(main)
	current_scene = main
	
	# Wait for ready
	for i in range(15):
		await process_frame
	
	# Create a static test decal directly on the yard concrete at (10, 0, 4)
	var decal := Decal.new()
	decal.name = "TestYardDecal"
	decal.texture_albedo = load("res://assets/textures/world/bird/bird_shadow_glide.png")
	decal.size = Vector3(5.0, 20.0, 5.0)
	decal.modulate = Color(0.0, 0.0, 0.0, 0.95)
	main.add_child(decal)
	decal.global_position = Vector3(10.0, 0.0, 4.0)
	
	# Position test camera 6m away looking directly down at the decal on the apron
	var cam := Camera3D.new()
	main.add_child(cam)
	cam.global_position = Vector3(10.0, 5.0, 9.0)
	cam.look_at(Vector3(10.0, 0.0, 4.0))
	cam.fov = 55.0
	cam.make_current()
	
	for i in range(20):
		await process_frame
	await RenderingServer.frame_post_draw
	
	var img: Image = root.get_texture().get_image()
	if img != null:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://_DevTest/screenshots"))
		img.save_png(ProjectSettings.globalize_path(SCREENSHOT_PATH))
		print("SUCCESS: Captured decal_on_yard_check.png")
	
	quit(0)
