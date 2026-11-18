extends SceneTree

## Renders the trunk lid at closed, new pop and old pop for comparison.
const PANEL: Vector2i = Vector2i(520, 340)
const OUTPUT: String = "res://_DevTest/screenshots/trunk_pop_review.jpg"
const STEPS: Array[float] = [0.0, 0.10, 0.20]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var viewport: SubViewport = SubViewport.new()
	viewport.size = PANEL
	viewport.own_world_3d = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.msaa_3d = Viewport.MSAA_4X
	root.add_child(viewport)

	var world: WorldEnvironment = WorldEnvironment.new()
	var environment: Environment = Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#262d36")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#e0e9ff")
	environment.ambient_light_energy = 0.65
	world.environment = environment
	viewport.add_child(world)

	var light: DirectionalLight3D = DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-51, 24, 0)
	viewport.add_child(light)

	var camera: Camera3D = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.current = true
	viewport.add_child(camera)

	var packed: PackedScene = load("res://scenes/baggage/leather_trunk.tscn") as PackedScene
	var model: BaggageOpening = packed.instantiate() as BaggageOpening
	viewport.add_child(model)
	var clip: Animation = model.lid_animation.get_animation(&"Open")
	var sheet: Image = Image.create_empty(PANEL.x * STEPS.size(), PANEL.y, false, Image.FORMAT_RGB8)
	for col: int in range(STEPS.size()):
		model.lid_animation.seek(clip.length * STEPS[col], true)
		var center: Vector3 = Vector3(0, 0.17, -0.03)
		camera.position = center + Vector3(0.62, 0.16, -0.55)
		camera.size = 0.55
		camera.look_at(center)
		await process_frame
		await RenderingServer.frame_post_draw
		var shot: Image = viewport.get_texture().get_image()
		shot.convert(Image.FORMAT_RGB8)
		sheet.blit_rect(shot, Rect2i(Vector2i.ZERO, PANEL), Vector2i(col * PANEL.x, 0))
	model.free()
	print("TRUNK POP REVIEW: ", sheet.save_jpg(OUTPUT, 0.92))
	quit()
