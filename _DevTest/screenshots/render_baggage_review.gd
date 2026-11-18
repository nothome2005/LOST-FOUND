extends SceneTree

const MODELS: Array[String] = ["spinner_suitcase", "duck_bag", "travel_duffel", "metal_case", "leather_trunk"]
const PANEL: Vector2i = Vector2i(460, 300)
const OUTPUT: String = "res://_DevTest/screenshots/baggage_review.jpg"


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
	light.light_energy = 1.0
	viewport.add_child(light)

	var camera: Camera3D = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.current = true
	viewport.add_child(camera)
	var sheet: Image = Image.create_empty(PANEL.x * 3, PANEL.y * MODELS.size(), false, Image.FORMAT_RGB8)
	for row: int in range(MODELS.size()):
		var path: String = "res://scenes/baggage/%s.tscn" % MODELS[row]
		var packed: PackedScene = load(path) as PackedScene
		var model: BaggageOpening = packed.instantiate() as BaggageOpening
		viewport.add_child(model)
		for col: int in range(3):
			var hinge_progress: float = [0.0, 0.47, 1.0][col]
			var clip: Animation = model.lid_animation.get_animation(&"Open")
			model.lid_animation.seek(clip.length * hinge_progress, true)
			for lock: BaggageLock in model.locks:
				if lock.drag_path != null:
					lock.call("_set_zipper_progress", [0.0, 1.0, 1.0][col])
				elif lock.release_animation != null:
					lock.release_animation.assigned_animation = &"Release"
					lock.release_animation.seek(0.0 if col == 0 else 0.45, true)
			var center: Vector3 = Vector3(0, 0.125 + hinge_progress * 0.17, 0)
			if row == 0:
				center.x = hinge_progress * -0.17
				if col == 1:
					center.y = 0.27
			camera.position = center + Vector3(0.84, 0.95, -1.3)
			camera.size = 0.83 if col == 0 else 1.04
			camera.look_at(center)
			await process_frame
			await RenderingServer.frame_post_draw
			var shot: Image = viewport.get_texture().get_image()
			shot.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(shot, Rect2i(Vector2i.ZERO, PANEL), Vector2i(col * PANEL.x, row * PANEL.y))
		model.free()
	print("BAGGAGE REVIEW: ", sheet.save_jpg(OUTPUT, 0.91))
	quit()
