extends SceneTree

## Close-up verification render for all 5 bottle finds (front and side views).

const OUT_PATH: String = "res://_DevTest/screenshots/all_bottles_closeup.png"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var vp: SubViewport = SubViewport.new()
	vp.size = Vector2i(1920, 900)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.msaa_3d = Viewport.MSAA_4X
	vp.own_world_3d = true
	root.add_child(vp)

	var world_env: WorldEnvironment = WorldEnvironment.new()
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.18, 0.21, 0.25, 1.0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.95, 0.93, 0.88, 1.0)
	env.ambient_light_energy = 0.90
	world_env.environment = env
	vp.add_child(world_env)

	var key: DirectionalLight3D = DirectionalLight3D.new()
	key.light_energy = 1.65
	key.light_color = Color(1.0, 0.97, 0.92, 1.0)
	key.rotation_degrees = Vector3(-35.0, 28.0, 0.0)
	vp.add_child(key)

	var fill: DirectionalLight3D = DirectionalLight3D.new()
	fill.light_energy = 0.9
	fill.light_color = Color(0.88, 0.94, 1.0, 1.0)
	fill.rotation_degrees = Vector3(-15.0, -145.0, 0.0)
	vp.add_child(fill)

	var table: MeshInstance3D = MeshInstance3D.new()
	var tbox: BoxMesh = BoxMesh.new()
	tbox.size = Vector3(2.0, 0.04, 0.8)
	var tmat: StandardMaterial3D = StandardMaterial3D.new()
	tmat.albedo_color = Color(0.36, 0.28, 0.21, 1.0)
	tmat.roughness = 0.78
	table.mesh = tbox
	table.material_override = tmat
	table.position = Vector3(0.0, -0.02, 0.0)
	vp.add_child(table)

	var find_scene: PackedScene = load("res://scenes/items/find_item.tscn") as PackedScene
	var specs: Array[Dictionary] = [
		{"id": &"cola_bottle", "pos": Vector3(-0.34, 0.0, 0.0), "rot": Vector3(0.0, 0.0, 0.0)},
		{"id": &"lime_soda_bottle", "pos": Vector3(-0.17, 0.0, 0.0), "rot": Vector3(0.0, 0.0, 0.0)},
		{"id": &"orange_soda_bottle", "pos": Vector3(0.00, 0.0, 0.0), "rot": Vector3(0.0, 0.0, 0.0)},
		{"id": &"water_bottle", "pos": Vector3(0.17, 0.0, 0.0), "rot": Vector3(0.0, 0.0, 0.0)},
		{"id": &"nuka_flask", "pos": Vector3(0.34, 0.072, -0.028), "rot": Vector3(90.0, 0.0, 0.0)},
		# Side-angle row showing side ML volume gauge on water_bottle and lying nuka_flask
		{"id": &"water_bottle", "pos": Vector3(0.17, 0.0, -0.15), "rot": Vector3(0.0, -90.0, 0.0)},
	]

	for s: Dictionary in specs:
		var item: FindItem = find_scene.instantiate() as FindItem
		item.freeze = true
		vp.add_child(item)
		var data: FindItemData = FindItemRegistry.get_item_data(s["id"])
		item.setup_item(data)
		item.position = s["pos"]
		item.rotation_degrees = s["rot"]
		var lbl: MeshInstance3D = item.find_child("BottleLabel", true, false) as MeshInstance3D
		assert(lbl != null, "Missing BottleLabel mesh in %s" % String(s["id"]))
		if item.liquid_slosh != null:
			item.liquid_slosh.set_process(false)

	var cam: Camera3D = Camera3D.new()
	cam.fov = 26.0
	cam.position = Vector3(0.0, 0.22, 0.84)
	vp.add_child(cam)
	cam.look_at(Vector3(0.0, 0.095, -0.02), Vector3.UP)

	for _i: int in range(6):
		await process_frame

	var img: Image = vp.get_texture().get_image()
	if img != null:
		var global_out: String = ProjectSettings.globalize_path(OUT_PATH)
		img.save_png(global_out)
		print("Saved close-up screenshot: ", global_out)

	print("ALL_BOTTLES_VERIFY: PASS")
	vp.queue_free()
	await process_frame
	quit.call_deferred(0)
