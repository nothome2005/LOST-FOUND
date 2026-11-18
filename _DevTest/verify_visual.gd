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

func _press(action: String) -> void:
	var event: InputEventAction = InputEventAction.new()
	event.action = action
	event.pressed = true
	Input.parse_input_event(event)
	await process_frame
	event = InputEventAction.new()
	event.action = action
	event.pressed = false
	Input.parse_input_event(event)
	await process_frame

func _run() -> void:
	var packed: PackedScene = load("res://scenes/world/main.tscn")
	var world: Node3D = packed.instantiate()
	root.add_child(world)
	current_scene = world
	await _wait_frames(90)
	await _capture("01_arrival")
	var player: CharacterBody3D = world.get_node("Player")
	var camera: Camera3D = player.get_node("%Camera3D")
	var bag: RigidBody3D = world.get_node("Baggage/StarterCase")
	player.position = Vector3(0, 0.05, 2.2)
	player.velocity = Vector3.ZERO
	camera.look_at(bag.global_position + Vector3(0, 0.14, 0))
	await _wait_frames(10)
	await _capture("02_aim")
	await _press("interact")
	await _wait_frames(30)
	camera.rotation = Vector3(-0.1, 0, 0)
	await _wait_frames(5)
	await _capture("03_carry")
	player.position = Vector3(0, 0.05, 0)
	player.velocity = Vector3.ZERO
	camera.look_at(Vector3(2.65, 0.91, 0))
	await _wait_frames(10)
	await _capture("04_place_prompt")
	await _press("interact")
	await _wait_frames(45)
	await _capture("05_workbench")
	player.position = Vector3(0.6, 0.05, -0.8)
	player.velocity = Vector3.ZERO
	camera.look_at(Vector3(-2.4, 0.55, -2.6))
	await _wait_frames(10)
	await _capture("06_luggage_pile")
	await _press("pause")
	await _capture("07_pause")
	await _press("ui_accept")
	if paused:
		printerr("FAIL: Resume button did not unpause the game")
		quit(1)
		return
	print("PASS: focused Resume button restores gameplay")
	root.size = Vector2i(960, 600)
	await _wait_frames(10)
	await _capture("08_small_window")
	print("VISUAL CHECK COMPLETE")
	quit()
