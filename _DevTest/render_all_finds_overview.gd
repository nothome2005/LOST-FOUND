extends SceneTree

## Renders the 1:1 world-scale studio overview of all 35 suitcase items (26 regular + 9 secret).

const OUT_PATH: String = "res://_DevTest/screenshots/suitcase_items_screenshots/overview/01_all_35_items_table_3quarter.png"
const FIND_ITEM_SCENE_PATH: String = "res://scenes/items/find_item.tscn"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var all_ids: Array[StringName] = []
	all_ids.append_array(FindItemRegistry.ALL_ITEM_IDS)
	all_ids.append_array(FindItemRegistry.SECRET_ITEM_IDS)

	var vp: SubViewport = SubViewport.new()
	vp.size = Vector2i(2400, 1500)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.msaa_3d = Viewport.MSAA_4X
	vp.own_world_3d = true
	root.add_child(vp)

	var world_env: WorldEnvironment = WorldEnvironment.new()
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.16, 0.19, 0.23, 1.0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.95, 0.92, 0.87, 1.0)
	env.ambient_light_energy = 0.85
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.05
	world_env.environment = env
	vp.add_child(world_env)

	var key: DirectionalLight3D = DirectionalLight3D.new()
	key.light_energy = 1.65
	key.light_color = Color(1.0, 0.96, 0.91, 1.0)
	key.rotation_degrees = Vector3(-50.0, 28.0, 0.0)
	key.shadow_enabled = true
	vp.add_child(key)

	var fill: DirectionalLight3D = DirectionalLight3D.new()
	fill.light_energy = 0.55
	fill.light_color = Color(0.82, 0.89, 1.0, 1.0)
	fill.rotation_degrees = Vector3(-30.0, -140.0, 0.0)
	vp.add_child(fill)

	# Neutral studio tabletop
	var table: MeshInstance3D = MeshInstance3D.new()
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(2.45, 1.95)
	var tmat: StandardMaterial3D = StandardMaterial3D.new()
	tmat.albedo_color = Color(0.42, 0.45, 0.49, 1.0)
	tmat.roughness = 0.88
	plane.material = tmat
	table.mesh = plane
	table.position = Vector3(0.0, 0.0, 0.02)
	vp.add_child(table)

	var cols: int = 7
	var rows: int = ceili(float(all_ids.size()) / float(cols))
	var step_x: float = 0.295
	var step_z: float = 0.340
	var start_x: float = -float(cols - 1) * 0.5 * step_x
	var start_z: float = -float(rows - 1) * 0.5 * step_z

	var cam: Camera3D = Camera3D.new()
	cam.fov = 34.0
	cam.near = 0.05
	cam.far = 20.0
	cam.position = Vector3(0.0, 2.05, 2.22)
	vp.add_child(cam)
	cam.look_at(Vector3(0.0, 0.02, 0.02), Vector3.UP)

	var item_scene: PackedScene = load(FIND_ITEM_SCENE_PATH) as PackedScene
	var label_positions: Array[Dictionary] = []

	for idx: int in range(all_ids.size()):
		var item_id: StringName = all_ids[idx]
		var data: FindItemData = FindItemRegistry.get_item_data(item_id)
		var col: int = idx % cols
		var row: int = idx / cols
		var slot_pos: Vector3 = Vector3(start_x + col * step_x, 0.0, start_z + row * step_z)

		var inst: FindItem = item_scene.instantiate() as FindItem
		inst.setup_item(data)
		inst.freeze = true
		var min_y: float = data.collision_center.y - data.collision_size.y * 0.5
		inst.position = Vector3(slot_pos.x - data.collision_center.x, -min_y, slot_pos.z - data.collision_center.z)
		vp.add_child(inst)

		label_positions.append({
			"name": String(item_id),
			"world_pos": Vector3(slot_pos.x, 0.0, slot_pos.z + 0.115),
		})

	# Wait frames so camera & projection are settled
	for _i: int in range(5):
		await process_frame

	# Overlay clean pill labels and title inside the SubViewport
	var canvas: CanvasLayer = CanvasLayer.new()
	vp.add_child(canvas)

	var header: PanelContainer = PanelContainer.new()
	var hstyle: StyleBoxFlat = StyleBoxFlat.new()
	hstyle.bg_color = Color(0.10, 0.12, 0.15, 0.92)
	header.add_theme_stylebox_override(&"panel", hstyle)
	header.set_anchors_preset(Control.PRESET_TOP_WIDE)
	var hmargin: MarginContainer = MarginContainer.new()
	hmargin.add_theme_constant_override(&"margin_left", 24)
	hmargin.add_theme_constant_override(&"margin_top", 10)
	hmargin.add_theme_constant_override(&"margin_bottom", 10)
	var hlabel: Label = Label.new()
	hlabel.text = "ALL %d SUITCASE ITEMS — 1:1 WORLD SCALE (3/4 STUDIO VIEW)" % all_ids.size()
	hlabel.add_theme_font_size_override(&"font_size", 24)
	hlabel.add_theme_color_override(&"font_color", Color(0.95, 0.96, 0.98, 1.0))
	hmargin.add_child(hlabel)
	header.add_child(hmargin)
	canvas.add_child(header)

	var pill_style: StyleBoxFlat = StyleBoxFlat.new()
	pill_style.bg_color = Color(0.10, 0.12, 0.15, 0.90)
	pill_style.set_corner_radius_all(3)
	pill_style.content_margin_left = 7
	pill_style.content_margin_right = 7
	pill_style.content_margin_top = 2
	pill_style.content_margin_bottom = 2

	for entry: Dictionary in label_positions:
		var screen_pt: Vector2 = cam.unproject_position(entry["world_pos"])
		var pill: PanelContainer = PanelContainer.new()
		pill.add_theme_stylebox_override(&"panel", pill_style)
		var lbl: Label = Label.new()
		lbl.text = entry["name"]
		lbl.add_theme_font_size_override(&"font_size", 15)
		lbl.add_theme_color_override(&"font_color", Color(0.95, 0.96, 0.98, 1.0))
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		pill.add_child(lbl)
		canvas.add_child(pill)
		await process_frame
		pill.position = screen_pt - Vector2(pill.size.x * 0.5, 0.0)

	for _i: int in range(3):
		await process_frame

	var img: Image = vp.get_texture().get_image()
	if img != null:
		var global_out: String = ProjectSettings.globalize_path(OUT_PATH)
		DirAccess.make_dir_recursive_absolute(global_out.get_base_dir())
		img.save_png(global_out)
		print("Saved overview screenshot: ", global_out)

	vp.queue_free()
	await process_frame
	quit.call_deferred(0)
