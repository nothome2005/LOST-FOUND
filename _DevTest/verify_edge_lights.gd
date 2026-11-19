extends SceneTree

## Close-up check that the runway edge lights survived the MultiMesh collapse.


func _initialize() -> void:
	_run.call_deferred()


func _frames(count: int) -> void:
	for index: int in range(count):
		await physics_frame


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var world: Node3D = load("res://scenes/world/main.tscn").instantiate() as Node3D
	root.add_child(world)
	current_scene = world
	await _frames(30)
	var hud: Node = world.get_node_or_null("HUD")
	if hud != null:
		hud.visible = false
	var camera: Camera3D = Camera3D.new()
	camera.fov = 62.0
	camera.far = 2000.0
	world.add_child(camera)
	camera.make_current()
	var lights: MultiMeshInstance3D = world.get_node("Yard/Background/EdgeLights") as MultiMeshInstance3D
	print("EDGE instances=%d surfaces=%d" % [lights.multimesh.instance_count, lights.multimesh.mesh.get_surface_count()])
	print("EDGE node global=%s instance0=%s" % [str(lights.global_transform.origin), str(lights.multimesh.get_instance_transform(0).origin)])
	camera.position = Vector3(94.0, 1.0, -177.0)
	camera.look_at(Vector3(91.6, 0.2, -180))
	await _frames(60)
	await RenderingServer.frame_post_draw
	var draws: int = root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
	var shadow: int = root.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
	print("EDGE view draw calls: %d visible + %d shadow" % [draws, shadow])
	var image: Image = root.get_texture().get_image()
	image.save_png("res://_DevTest/screenshots/edge_lights_multimesh.png")
	print("CAPTURE: edge_lights_multimesh")
	quit(0)