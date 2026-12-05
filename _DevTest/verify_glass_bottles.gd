extends SceneTree

## Renders a multi-pose verification screenshot of cola_bottle, lime_soda_bottle, and orange_soda_bottle:
## upright (0 deg), tilted (40 deg) with active slosh wobble, and lying flat (90 deg as in a suitcase).

const OUT_PATH: String = "res://_DevTest/screenshots/glass_bottles_verify.png"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var vp: SubViewport = SubViewport.new()
	vp.size = Vector2i(1680, 720)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.msaa_3d = Viewport.MSAA_4X
	vp.own_world_3d = true
	root.add_child(vp)

	var world_env: WorldEnvironment = WorldEnvironment.new()
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.20, 0.24, 0.28, 1.0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.95, 0.92, 0.86, 1.0)
	env.ambient_light_energy = 0.85
	world_env.environment = env
	vp.add_child(world_env)

	var key: DirectionalLight3D = DirectionalLight3D.new()
	key.light_energy = 1.8
	key.light_color = Color(1.0, 0.97, 0.91, 1.0)
	key.rotation_degrees = Vector3(-42.0, 32.0, 0.0)
	vp.add_child(key)

	var rim: DirectionalLight3D = DirectionalLight3D.new()
	rim.light_energy = 1.1
	rim.light_color = Color(0.86, 0.94, 1.0, 1.0)
	rim.rotation_degrees = Vector3(-18.0, -145.0, 0.0)
	vp.add_child(rim)

	var table: MeshInstance3D = MeshInstance3D.new()
	var tbox: BoxMesh = BoxMesh.new()
	tbox.size = Vector3(2.2, 0.04, 0.9)
	var tmat: StandardMaterial3D = StandardMaterial3D.new()
	tmat.albedo_color = Color(0.42, 0.31, 0.22, 1.0)
	tmat.roughness = 0.72
	table.mesh = tbox
	table.material_override = tmat
	table.position = Vector3(0.0, -0.02, 0.0)
	vp.add_child(table)

	var find_scene: PackedScene = load("res://scenes/items/find_item.tscn") as PackedScene
	var specs: Array[Dictionary] = [
		# Cola (left)
		{"id": &"cola_bottle", "pos": Vector3(-0.56, 0.0, 0.0), "rot": Vector3(0.0, 0.0, 0.0), "wobble": Vector2(0.0, 0.0)},
		{"id": &"cola_bottle", "pos": Vector3(-0.44, 0.02, 0.0), "rot": Vector3(0.0, 0.0, -40.0), "wobble": Vector2(0.32, -0.10)},
		{"id": &"cola_bottle", "pos": Vector3(-0.31, 0.03, 0.04), "rot": Vector3(90.0, 0.0, 0.0), "wobble": Vector2(0.08, 0.14)},
		# Sprite / Lime Soda (center)
		{"id": &"lime_soda_bottle", "pos": Vector3(-0.12, 0.0, 0.0), "rot": Vector3(0.0, 0.0, 0.0), "wobble": Vector2(0.0, 0.0)},
		{"id": &"lime_soda_bottle", "pos": Vector3(0.00, 0.02, 0.0), "rot": Vector3(0.0, 0.0, -40.0), "wobble": Vector2(0.32, -0.10)},
		{"id": &"lime_soda_bottle", "pos": Vector3(0.13, 0.03, 0.04), "rot": Vector3(90.0, 0.0, 0.0), "wobble": Vector2(0.08, 0.14)},
		# Fanta / Orange Soda (right)
		{"id": &"orange_soda_bottle", "pos": Vector3(0.31, 0.0, 0.0), "rot": Vector3(0.0, 0.0, 0.0), "wobble": Vector2(0.0, 0.0)},
		{"id": &"orange_soda_bottle", "pos": Vector3(0.43, 0.02, 0.0), "rot": Vector3(0.0, 0.0, -40.0), "wobble": Vector2(0.32, -0.10)},
		{"id": &"orange_soda_bottle", "pos": Vector3(0.56, 0.03, 0.04), "rot": Vector3(90.0, 0.0, 0.0), "wobble": Vector2(0.08, 0.14)},
	]

	for s: Dictionary in specs:
		var item: FindItem = find_scene.instantiate() as FindItem
		item.freeze = true
		vp.add_child(item)
		var data: FindItemData = FindItemRegistry.get_item_data(s["id"])
		item.setup_item(data)
		item.position = s["pos"]
		item.rotation_degrees = s["rot"]
		var liq: MeshInstance3D = item.find_child("BottleLiquid", true, false) as MeshInstance3D
		var gls: MeshInstance3D = item.find_child("BottleGlass", true, false) as MeshInstance3D
		assert(liq != null, "Missing BottleLiquid mesh in %s" % String(s["id"]))
		assert(gls != null, "Missing BottleGlass mesh in %s" % String(s["id"]))
		if liq.material_override is ShaderMaterial:
			(liq.material_override as ShaderMaterial).set_shader_parameter(&"wobble", s["wobble"])
			if item.liquid_slosh != null:
				item.liquid_slosh.set_process(false)

	var cam: Camera3D = Camera3D.new()
	cam.fov = 30.0
	cam.position = Vector3(0.0, 0.27, 1.02)
	vp.add_child(cam)
	cam.look_at(Vector3(0.0, 0.085, 0.0), Vector3.UP)

	for _i: int in range(6):
		await process_frame

	var img: Image = vp.get_texture().get_image()
	if img != null:
		var global_out: String = ProjectSettings.globalize_path(OUT_PATH)
		img.save_png(global_out)
		print("Saved glass bottles verification screenshot: ", global_out)

	print("GLASS_BOTTLES_VERIFY: PASS")
	vp.queue_free()
	await process_frame
	quit.call_deferred(0)
