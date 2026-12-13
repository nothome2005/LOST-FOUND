extends SceneTree

const SHOT_DIR: String = "res://_DevTest/screenshots/"


func _initialize() -> void:
	_run.call_deferred()


func _wait_frames(count: int) -> void:
	for _i: int in range(count):
		await physics_frame
		await process_frame


func _capture(filename: String) -> void:
	await _wait_frames(6)
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	image.save_png(SHOT_DIR + filename + ".png")
	print("CAPTURE: ", filename)


func _run() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1440, 810))
	root.size = Vector2i(1440, 810)

	var packed: PackedScene = load("res://scenes/world/main.tscn") as PackedScene
	var world: Node3D = packed.instantiate() as Node3D
	root.add_child(world)
	current_scene = world
	await _wait_frames(20)

	var hud: CanvasLayer = world.get_node_or_null("%HUD") as CanvasLayer
	if hud != null:
		hud.visible = false

	var door: Node3D = world.get_node("Hangar/Architecture/Walls/RightFront") as Node3D
	if door != null:
		for _attempt: int in range(3):
			if bool(door.get("is_open")):
				break
			door.call("toggle_door")
			await _wait_frames(90)

	var player: CharacterBody3D = world.get_node("Player") as CharacterBody3D
	player.set_physics_process(false)
	player.set_process(false)
	var camera: Camera3D = player.get_node("%Camera3D") as Camera3D
	camera.fov = 78.0

	var settings: GameSettings = root.get_node_or_null("Settings") as GameSettings

	# Exterior view matching the user's reference screenshot
	player.global_position = Vector3(8.55, 0.05, 3.65)
	camera.global_position = Vector3(8.55, 1.52, 3.65)
	camera.look_at(Vector3(4.0, 1.24, 2.05))
	await _wait_frames(50)

	if settings != null:
		settings.set_visual_style(&"photoreal_hangar")
	await _capture("ext_ref_photoreal")

	if settings != null:
		settings.set_visual_style(&"original")
	await _capture("ext_ref_original")

	# Wide exterior check (door + window + bench + bins)
	player.global_position = Vector3(11.5, 0.05, 6.2)
	camera.global_position = Vector3(11.5, 1.65, 6.2)
	camera.look_at(Vector3(4.0, 1.65, 1.2))
	await _wait_frames(15)
	if settings != null:
		settings.set_visual_style(&"photoreal_hangar")
	await _capture("ext_wide_photoreal")

	# Interior window & bay view check
	player.global_position = Vector3(0.0, 0.05, 4.8)
	camera.global_position = Vector3(0.0, 1.62, 4.8)
	camera.look_at(Vector3(0.8, 1.5, -2.5))
	await _wait_frames(50)
	if settings != null:
		settings.set_visual_style(&"photoreal_hangar")
	await _capture("int_ref_photoreal")

	if settings != null:
		settings.reset_visual_style()
	print("EXTERIOR REFERENCE VERIFY COMPLETE")
	quit(0)
