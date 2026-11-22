@tool
extends SceneTree

const MAIN_SCENE: String = "res://scenes/world/main.tscn"
const SCREENSHOT_PATH: String = "res://_DevTest/screenshots/main_birds_view.png"

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	print("--- Testing Main Scene with Bird Flock ---")
	root.size = Vector2i(1280, 720)
	
	var main_packed: PackedScene = load(MAIN_SCENE) as PackedScene
	assert(main_packed != null, "main.tscn must load")
	
	var main: Node3D = main_packed.instantiate() as Node3D
	root.add_child(main)
	current_scene = main
	
	# Wait for ready and several frames of gameplay
	for i in range(30):
		await process_frame
	
	var flock: Node3D = main.get_node_or_null("BirdFlock")
	assert(flock != null, "BirdFlock must exist in Main")
	print("PASS: BirdFlock successfully found in main scene hierarchy.")
	
	# Check birds in flock
	var birds_found: int = 0
	for child in flock.get_children():
		if child is AmbientBird:
			birds_found += 1
			var decal: Decal = child.get_node("%ShadowDecal")
			assert(decal != null, "Each bird must have its ShadowDecal")
			print("  Bird found: ", child.name, " pos: ", child.global_position, " shadow_pos: ", decal.global_position)
	assert(birds_found >= 4, "Must find at least 4 active birds")
	print("PASS: All birds active and simulating.")
	
	# Position player outside the door on the yard apron looking across the yard
	var player: CharacterBody3D = main.get_node("%Player") as CharacterBody3D
	if player != null:
		player.global_position = Vector3(6.5, 0.5, 4.0) # Outside the exit door on yard apron
		var head: Node3D = player.get_node_or_null("Head")
		if head != null:
			head.rotation_degrees = Vector3(15.0, -90.0, 0.0) # Look into the yard and towards the sky
	
	for i in range(25):
		await process_frame
	
	var img: Image = root.get_texture().get_image()
	if img != null:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://_DevTest/screenshots"))
		img.save_png(ProjectSettings.globalize_path(SCREENSHOT_PATH))
		print("SUCCESS: Captured main_birds_view.png")
	
	main.queue_free()
	print("ALL MAIN SCENE BIRD CHECKS PASSED!")
	quit(0)
