@tool
extends SceneTree

const MAIN_SCENE: String = "res://scenes/world/main.tscn"
const SHOT_DIR: String = "res://_DevTest/screenshots/"

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	print("--- Capturing High Soaring Birds in Main World ---")
	root.size = Vector2i(1920, 1080)
	
	var main_packed: PackedScene = load(MAIN_SCENE) as PackedScene
	var main: Node3D = main_packed.instantiate() as Node3D
	root.add_child(main)
	await process_frame
	
	# Position player on the yard apron looking up toward the high sky above the yard and runway
	var player: CharacterBody3D = main.get_node_or_null("%Player") as CharacterBody3D
	if player != null:
		player.global_position = Vector3(8.0, 0.5, 4.0)
		var head: Node3D = player.get_node_or_null("Head")
		if head != null:
			head.rotation_degrees = Vector3(32.0, -85.0, 0.0) # Angle up into sky toward East/Mriya
			var cam: Camera3D = head.get_node_or_null("Camera3D")
			if cam != null:
				cam.fov = 75.0
				cam.make_current()
	
	# Simulate 60 frames so birds soar across the sky
	for i in range(60):
		await process_frame
	
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SHOT_DIR))
	
	var img: Image = root.get_texture().get_image()
	if img != null:
		var shot_path: String = SHOT_DIR + "high_birds_in_sky.png"
		img.save_png(ProjectSettings.globalize_path(shot_path))
		print("SUCCESS: Captured ", shot_path)
	
	# Also capture ground view with shadows
	if player != null:
		var head: Node3D = player.get_node_or_null("Head")
		if head != null:
			head.rotation_degrees = Vector3(-20.0, -90.0, 0.0) # Look down at yard asphalt
	
	for i in range(25):
		await process_frame
	
	var img_ground: Image = root.get_texture().get_image()
	if img_ground != null:
		var ground_shot: String = SHOT_DIR + "high_birds_shadows.png"
		img_ground.save_png(ProjectSettings.globalize_path(ground_shot))
		print("SUCCESS: Captured ", ground_shot)
	
	main.queue_free()
	print("CAPTURE COMPLETE!")
	quit(0)
