@tool
extends SceneTree

const MAIN_SCENE: String = "res://scenes/world/main.tscn"
const SCREENSHOT_PATH: String = "res://_DevTest/screenshots/door_open_birds_view.png"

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
	
	# Open the hangar door
	var hangar: Node3D = main.get_node("Hangar")
	var door: HangarDoor = hangar.find_child("RightFront", true, false) as HangarDoor
	if door != null:
		door.toggle_door()
		print("Opened the exit door.")
	
	# Configure flock parameters to be right outside the doorway over the yard
	var flock: BirdFlock = main.get_node_or_null("BirdFlock") as BirdFlock
	if flock != null:
		flock.flock_center = Vector3(10.0, 9.5, 4.5)
		flock.base_radius = 8.5
		flock.base_height = 9.5
		flock.base_speed = 6.5
	
	# Position player just inside the doorway looking straight out through the door into the yard & sky
	var player: CharacterBody3D = main.get_node("%Player") as CharacterBody3D
	if player != null:
		player.global_position = Vector3(2.5, 0.05, 4.0) # 1.5m inside the door
		var head: Node3D = player.get_node_or_null("Head")
		if head != null:
			# Look towards +X through the doorway and slightly up at the sky
			head.rotation_degrees = Vector3(12.0, -90.0, 0.0)
	
	for i in range(35):
		await process_frame
	await RenderingServer.frame_post_draw
	
	var img: Image = root.get_texture().get_image()
	if img != null:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://_DevTest/screenshots"))
		img.save_png(ProjectSettings.globalize_path(SCREENSHOT_PATH))
		print("SUCCESS: Captured door_open_birds_view.png")
	
	quit(0)
