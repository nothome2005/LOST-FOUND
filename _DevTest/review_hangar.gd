extends SceneTree


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var hangar_scene: PackedScene = load("res://scenes/world/hangar.tscn")
	var hangar: Node3D = hangar_scene.instantiate()
	root.add_child(hangar)
	current_scene = hangar
	hangar.get_node("LightmapGI").queue_free()
	var baked_env: WorldEnvironment = hangar.get_node("WorldEnvironment")
	baked_env.environment = null
	var sky_env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.55, 0.68, 0.82)
	sky_mat.sky_horizon_color = Color(0.82, 0.85, 0.88)
	sky_mat.ground_horizon_color = Color(0.35, 0.34, 0.32)
	sky_mat.ground_bottom_color = Color(0.18, 0.17, 0.16)
	sky.sky_material = sky_mat
	sky_env.background_mode = Environment.BG_SKY
	sky_env.sky = sky
	sky_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	sky_env.ambient_light_energy = 1.0
	sky_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	baked_env.environment = sky_env
	for light: Node in hangar.get_node("Lighting").get_children():
		if light is Light3D:
			light.visible = false
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -35, 0)
	sun.light_energy = 1.6
	sun.shadow_enabled = true
	hangar.add_child(sun)
	var camera := Camera3D.new()
	camera.fov = 70.0
	hangar.add_child(camera)
	camera.make_current()
	root.size = Vector2i(1280, 720)
	var shots := {
		"hangar_review_exterior_front": [Vector3(9.5, 5.0, 12.5), Vector3(0, 2.2, 0)],
		"hangar_review_exterior_rear": [Vector3(-9.5, 5.0, -12.5), Vector3(0, 2.2, 0)],
		"hangar_review_front_face": [Vector3(0, 2.6, 13.5), Vector3(0, 2.6, 0)],
		"hangar_review_rear_face": [Vector3(0, 2.6, -13.5), Vector3(0, 2.6, 0)],
		"hangar_review_side_face": [Vector3(14.0, 2.6, 0), Vector3(0, 2.6, 0)],
		"hangar_review_inside_rear": [Vector3(0.9, 1.6, 5.4), Vector3(0.0, 2.2, -5.0)],
		"hangar_review_inside_rear_up": [Vector3(0.0, 1.4, 4.4), Vector3(0.0, 4.6, -6.0)],
		"hangar_review_inside_front_up": [Vector3(0.0, 1.4, -4.4), Vector3(0.0, 4.6, 6.0)],
		"hangar_review_inside_corner": [Vector3(-2.8, 1.8, 4.6), Vector3(-4.0, 1.2, 1.0)],
		"hangar_review_inside_ridge": [Vector3(2.6, 1.2, 3.4), Vector3(-1.0, 4.8, -2.0)],
	}
	for shot_name: String in shots:
		var shot: Array = shots[shot_name]
		camera.position = shot[0]
		camera.look_at(shot[1])
		await _capture(shot_name)
	print("HANGAR REVIEW COMPLETE")
	quit()


func _capture(filename: String) -> void:
	for index: int in range(4):
		await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	image.save_png("res://_DevTest/screenshots/" + filename + ".png")
	print("CAPTURE: " + filename)
