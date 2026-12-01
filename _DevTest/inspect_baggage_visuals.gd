extends SceneTree

const OUT_DIR: String = "res://_DevTest/screenshots/baggage_audit/"

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))

	# 1. Render real workbench InspectionView for LeatherTrunk (marker, chalk, UV ink) + other 4 bags with tags
	var main_scn: PackedScene = load("res://scenes/world/main.tscn") as PackedScene
	var world: Node3D = main_scn.instantiate() as Node3D
	root.add_child(world)
	current_scene = world
	await _frames(6)

	var bench: StaticBody3D = world.get_node("Hangar").get_node("%Workbench") as StaticBody3D
	var view: Marker3D = bench.get("inspection_view") as Marker3D
	var cam: Camera3D = Camera3D.new()
	cam.fov = 45.0
	root.add_child(cam)
	cam.global_transform = view.global_transform
	cam.current = true

	var bag_paths: Array[String] = [
		"res://scenes/items/leather_trunk.tscn",
		"res://scenes/items/spinner_suitcase.tscn",
		"res://scenes/items/metal_case.tscn",
		"res://scenes/items/duck_bag.tscn",
		"res://scenes/items/travel_duffel.tscn",
	]

	for bag_path: String in bag_paths:
		var packed: PackedScene = load(bag_path) as PackedScene
		var bag: Suitcase = packed.instantiate() as Suitcase
		bag.shipment_seed = 0 if bag_path.contains("leather_trunk") else 42
		bag.tag_index = 0
		bag.tag_mount = 0
		world.add_child(bag)
		bench.call("place_item", bag)
		await _frames(4)
		var bname: String = bag_path.get_file().get_basename()
		await _save_shot(OUT_DIR + "wb_%s_lid_tag.png" % bname)

		bag.set_tag(1, 1)
		await _frames(4)
		await _save_shot(OUT_DIR + "wb_%s_handle_tag.png" % bname)

		if bname == "leather_trunk":
			var puzzle: BaggagePuzzle = bag.get("puzzle") as BaggagePuzzle
			# Force show UV ink too so we see its orientation in InspectionView
			var ink: MeshInstance3D = puzzle.get_node("%Ink") as MeshInstance3D
			ink.visible = true
			ink.set_instance_shader_parameter(&"uv_exposure", 1.0)
			ink.set_instance_shader_parameter(&"code_digits", Vector3(4, 7, 9))
			RenderingServer.global_shader_parameter_set(&"uv_beam_pos", ink.global_position + Vector3(0.0, 0.6, 0.0))
			RenderingServer.global_shader_parameter_set(&"uv_beam_dir", Vector3.DOWN)
			RenderingServer.global_shader_parameter_set(&"uv_beam_params", Vector4(2.8, 0.9, 0.5, 1.0))
			RenderingServer.global_shader_parameter_set(&"uv_beam_energy", 1.0)
			await _frames(3)
			await _save_shot(OUT_DIR + "wb_leather_trunk_uv_ink.png")
			RenderingServer.global_shader_parameter_set(&"uv_beam_energy", 0.0)
			ink.visible = false
			for extra_seed: int in [1, 3, 101]:
				bag.shipment_seed = extra_seed
				puzzle.configure(bag.get("opening"), extra_seed)
				await _frames(3)
				await _save_shot(OUT_DIR + "wb_leather_trunk_seed_%d.png" % extra_seed)

		bag.queue_free()
		await _frames(3)

	world.queue_free()
	await _frames(2)

	# 2. Render studio close-ups of every bag's Lid tag and Handle tag from 3/4 front and side
	var studio: Node3D = Node3D.new()
	root.add_child(studio)
	var env: WorldEnvironment = WorldEnvironment.new()
	var env_res: Environment = Environment.new()
	env_res.background_mode = Environment.BG_COLOR
	env_res.background_color = Color(0.14, 0.16, 0.19)
	env_res.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env_res.ambient_light_color = Color(0.8, 0.85, 0.9)
	env.environment = env_res
	studio.add_child(env)
	var light: DirectionalLight3D = DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-45, 30, 0)
	light.light_energy = 1.3
	studio.add_child(light)

	for bag_path: String in bag_paths:
		var packed: PackedScene = load(bag_path) as PackedScene
		var bag: Suitcase = packed.instantiate() as Suitcase
		bag.freeze = true
		bag.shipment_seed = 7
		studio.add_child(bag)
		var bname: String = bag_path.get_file().get_basename()
		for mount: int in [0, 1]:
			bag.set_tag(0 if mount == 0 else 1, mount)
			await _frames(3)
			if mount == 0:
				cam.position = Vector3(-0.36, 0.56, -0.52)
				cam.look_at(Vector3(-0.04, 0.18, -0.04))
			else:
				cam.position = Vector3(-0.24, 0.18, -0.68)
				cam.look_at(Vector3(-0.05, 0.10, -0.24))
			await _frames(2)
			await _save_shot(OUT_DIR + "studio_%s_m%d.png" % [bname, mount])
		if bname == "leather_trunk":
			bag.set_tag(4, 1)
			cam.position = Vector3(-0.24, 0.18, -0.68)
			cam.look_at(Vector3(-0.07, 0.11, -0.27))
			await _frames(3)
			await _save_shot(OUT_DIR + "studio_leather_trunk_id_tag.png")
			bag.set_tag(5, 1)
			await _frames(3)
			await _save_shot(OUT_DIR + "studio_leather_trunk_torn_tag.png")
		bag.queue_free()
		await _frames(2)

	print("AUDIT DONE")
	quit(0)

func _save_shot(path: String) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = root.get_viewport().get_texture().get_image()
	if img != null:
		img.save_png(ProjectSettings.globalize_path(path))

func _frames(n: int) -> void:
	for i in range(n):
		await physics_frame
