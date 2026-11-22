@tool
extends SceneTree

const MAIN_SCENE: String = "res://scenes/world/main.tscn"
const SCREENSHOT_PATH: String = "res://_DevTest/screenshots/yard_birds_clear_view.png"

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	root.size = Vector2i(1280, 720)
	
	var main_packed: PackedScene = load(MAIN_SCENE) as PackedScene
	var main: Node3D = main_packed.instantiate() as Node3D
	root.add_child(main)
	current_scene = main
	
	for i in range(15):
		await process_frame
	
	# Open the door
	var hangar: Node3D = main.get_node("Hangar")
	var door: HangarDoor = hangar.find_child("RightFront", true, false) as HangarDoor
	if door != null:
		door.toggle_door()
	
	# Position player on the stoop looking across the yard
	var player: CharacterBody3D = main.get_node("%Player") as CharacterBody3D
	if player != null:
		player.global_position = Vector3(4.8, 0.4, 4.0) # On the door stoop
		var head: Node3D = player.get_node_or_null("Head")
		if head != null:
			head.rotation_degrees = Vector3(20.0, -80.0, 0.0) # Look into the yard and up at sky
	
	# Run frames so birds orbit into view
	for i in range(40):
		await process_frame
	await RenderingServer.frame_post_draw
	
	var img: Image = root.get_texture().get_image()
	if img != null:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://_DevTest/screenshots"))
		img.save_png(ProjectSettings.globalize_path(SCREENSHOT_PATH))
		print("SUCCESS: Captured yard_birds_clear_view.png")
	
	quit(0)
