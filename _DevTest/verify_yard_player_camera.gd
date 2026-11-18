extends SceneTree


func _initialize() -> void:
	_run.call_deferred()


func _frames(count: int) -> void:
	for index: int in range(count):
		await physics_frame


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var world: Node3D = load("res://scenes/world/main.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	await _frames(30)
	var hud: Node = world.get_node_or_null("HUD")
	if hud != null:
		hud.visible = false
	var player: CharacterBody3D = world.get_node("Player")
	var camera: Camera3D = player.get_node("%Camera3D")
	player.position = Vector3(0.0, 0.05, 4.6)
	player.velocity = Vector3.ZERO
	camera.look_at(Vector3(0.0, 2.2, -5.0))
	await _frames(10)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://_DevTest/screenshots/interior_player_camera.png")
	print("CAPTURE: interior_player_camera")
	player.position = Vector3(24.0, 0.05, 14.0)
	player.velocity = Vector3.ZERO
	camera.look_at(Vector3(95.0, 5.0, 22.0))
	await _frames(100)
	print("PLAYER_CAMERA far=%.1f fov=%.1f near=%.2f" % [camera.far, camera.fov, camera.near])
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://_DevTest/screenshots/yard_player_camera.png")
	print("CAPTURE: yard_player_camera")
	print("YARD PLAYER CAMERA CHECK COMPLETE")
	quit()
