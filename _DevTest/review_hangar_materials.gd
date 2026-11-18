extends SceneTree


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world

	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.42, 0.44, 0.46)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.66, 0.68, 0.72)
	environment.ambient_light_energy = 0.7
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var world_environment := WorldEnvironment.new()
	world_environment.environment = environment
	world.add_child(world_environment)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -35, 0)
	sun.light_energy = 1.6
	sun.shadow_enabled = true
	world.add_child(sun)

	var materials := [
		"hangar_concrete", "hangar_cladding", "hangar_lane_paint",
		"hangar_steel", "hangar_steel_graphite", "hangar_galvanized",
	]
	var tile_mesh := PlaneMesh.new()
	tile_mesh.size = Vector2(2.2, 2.2)
	for index: int in range(materials.size()):
		var material: Material = load("res://resources/materials/world/" + materials[index] + ".tres")
		var x := (index - 2.5) * 2.5
		var wall_tile := MeshInstance3D.new()
		wall_tile.mesh = tile_mesh
		wall_tile.material_override = material
		wall_tile.rotation_degrees = Vector3(90, 0, 0)
		wall_tile.position = Vector3(x, 2.4, 6.0)
		world.add_child(wall_tile)
		var floor_tile := MeshInstance3D.new()
		floor_tile.mesh = tile_mesh
		floor_tile.material_override = material
		floor_tile.position = Vector3(x, 0.0, 9.5)
		world.add_child(floor_tile)

	var camera := Camera3D.new()
	camera.fov = 70.0
	world.add_child(camera)
	camera.make_current()
	camera.position = Vector3(0.0, 5.5, 15.5)
	camera.look_at(Vector3(0.0, 1.2, 6.0))
	root.size = Vector2i(1280, 720)
	for index: int in range(4):
		await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	image.save_png("res://_DevTest/screenshots/hangar_materials_grid.png")
	print("CAPTURE: hangar_materials_grid")
	quit()
