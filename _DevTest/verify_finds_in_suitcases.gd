extends SceneTree

## Verifies that all regular and secret find items
## fit cleanly inside ALL 5 real suitcase scenes with:
## - flush floor contact (zero floating / sinking)
## - zero wall and rounded-corner clipping
## - zero lid clearance violation
## - clean multi-item packing
## Renders high-angle studio verification screenshots of all 5 open suitcases packed with items.

const OUT_PATH: String = "res://_DevTest/screenshots/finds_suitcase_verify.png"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var all_ids: Array[StringName] = []
	all_ids.append_array(FindItemRegistry.ALL_ITEM_IDS)
	all_ids.append_array(FindItemRegistry.SECRET_ITEM_IDS)

	var bag_configs: Array[Dictionary] = [
		{
			"kind": "duck_bag",
			"scene": "res://scenes/items/duck_bag.tscn",
			"pos": Vector3(-0.62, 0.0, -0.34),
			"items": [&"orange_soda_bottle", &"toy_duck", &"sunglasses"],
			"lid_inner_max_y": 0.155,
		},
		{
			"kind": "travel_duffel",
			"scene": "res://scenes/items/travel_duffel.tscn",
			"pos": Vector3(0.04, 0.0, -0.34),
			"items": [&"travel_umbrella", &"lime_soda_bottle", &"ski_gloves"],
			"lid_inner_max_y": 0.236,
		},
		{
			"kind": "metal_case",
			"scene": "res://scenes/items/metal_case.tscn",
			"pos": Vector3(0.70, 0.0, -0.34),
			"items": [&"toy_train", &"alarm_clock", &"compass", &"pocket_notebook"],
			"lid_inner_max_y": 0.145,
		},
		{
			"kind": "leather_trunk",
			"scene": "res://scenes/items/leather_trunk.tscn",
			"pos": Vector3(-0.55, 0.0, 0.43),
			"items": [&"orange_soda_bottle", &"cola_bottle", &"moon_lamp", &"crowbar"],
			"lid_inner_max_y": 0.243,
		},
		{
			"kind": "spinner_suitcase",
			"scene": "res://scenes/items/spinner_suitcase.tscn",
			"pos": Vector3(0.54, 0.0, 0.43),
			"items": [&"cola_bottle", &"lime_soda_bottle", &"travel_camera", &"headphones"],
			"lid_inner_max_y": 0.222,
		},
	]

	var failures: int = 0
	var overlap_warnings: int = 0

	# 1. Exhaustive mathematical audit: every single item in every single bag
	var probe_comp: BaggageCompartment = BaggageCompartment.new()
	for cfg: Dictionary in bag_configs:
		var kind: String = cfg["kind"]
		var lid_max_y: float = float(cfg["lid_inner_max_y"])
		probe_comp.set_bag_kind(kind)
		var half_x: float = probe_comp.compartment_size.x * 0.5
		var half_z: float = probe_comp.compartment_size.z * 0.5
		var floor_y: float = probe_comp.compartment_offset.y
		var radius: float = probe_comp.corner_radius

		for item_id: StringName in all_ids:
			var data: FindItemData = FindItemRegistry.get_item_data(item_id)
			var placement: BaggageItemPlacement = data.get_baggage_placement(kind)
			if placement == null:
				failures += 1
				printerr("[FAIL] Missing BaggageItemPlacement for %s in %s" % [String(item_id), kind])
				continue
			var poses: Array[Transform3D] = probe_comp._calculate_item_poses([data], floor_y)
			var p: Transform3D = poses[0]
			var ext: Vector3 = BaggagePacker.get_half_extents_in_basis(data, p.basis)
			var geom_c: Vector3 = p.origin + p.basis * data.collision_center
			var min_y: float = geom_c.y - ext.y
			var max_y: float = geom_c.y + ext.y
			var expected_floor: float = floor_y + placement.floor_offset_y

			if absf(min_y - expected_floor) > 0.003:
				failures += 1
				printerr("[FAIL] Floor mismatch in %s for %s: min_y=%.4f expected=%.4f" % [kind, String(item_id), min_y, expected_floor])
			if max_y > lid_max_y + 0.002:
				failures += 1
				printerr("[FAIL] Lid clip in %s for %s: max_y=%.4f > lid=%.4f" % [kind, String(item_id), max_y, lid_max_y])

			var ox: float = absf(geom_c.x - probe_comp.compartment_offset.x) + ext.x
			var oz: float = absf(geom_c.z - probe_comp.compartment_offset.z) + ext.z
			if ox > half_x + 0.003 or oz > half_z + 0.003:
				failures += 1
				printerr("[FAIL] Wall clip in %s for %s: ox=%.4f/%.4f oz=%.4f/%.4f" % [kind, String(item_id), ox, half_x, oz, half_z])

			if radius > 0.001:
				var arc_cx: float = maxf(0.0, half_x - radius)
				var arc_cz: float = maxf(0.0, half_z - radius)
				if ox > arc_cx and oz > arc_cz:
					var dist: float = Vector2(ox - arc_cx, oz - arc_cz).length()
					if dist > radius + 0.004:
						failures += 1
						printerr("[FAIL] Corner clip in %s for %s: dist=%.4f > r=%.4f" % [kind, String(item_id), dist, radius])

		# 2. Multi-item randomized packing audit (30 trials per bag)
		for _trial: int in range(30):
			var pack: Array[FindItemData] = FindItemRegistry.pick_items_for_bag(kind)
			var poses: Array[Transform3D] = probe_comp._calculate_item_poses(pack, floor_y)
			var centers_xz: Array[Vector2] = []
			var exts: Array[Vector3] = []
			for i: int in range(pack.size()):
				var d: FindItemData = pack[i]
				var p: Transform3D = poses[i]
				var e: Vector3 = BaggagePacker.get_half_extents_in_basis(d, p.basis)
				var gc: Vector3 = p.origin + p.basis * d.collision_center
				centers_xz.append(Vector2(gc.x, gc.z))
				exts.append(e)
				var ox: float = absf(gc.x - probe_comp.compartment_offset.x) + e.x
				var oz: float = absf(gc.z - probe_comp.compartment_offset.z) + e.z
				if ox > half_x + 0.003 or oz > half_z + 0.003:
					failures += 1
					printerr("[FAIL] Multi-pack wall clip in %s for %s: ox=%.4f/%.4f oz=%.4f/%.4f" % [kind, String(d.id), ox, half_x, oz, half_z])
			for i: int in range(pack.size()):
				for j: int in range(i + 1, pack.size()):
					var delta: Vector2 = centers_xz[j] - centers_xz[i]
					var ov_x: float = (exts[i].x + exts[j].x) - absf(delta.x)
					var ov_z: float = (exts[i].z + exts[j].z) - absf(delta.y)
					if ov_x > 0.005 and ov_z > 0.005:
						overlap_warnings += 1
	probe_comp.free()
	print("[AUDIT] %d items x %d bags + %d multi-item packs: failures=%d, tight_overlaps=%d" % [
		all_ids.size(), bag_configs.size(), 30 * bag_configs.size(), failures, overlap_warnings
	])

	# 3. Render studio screenshot of ALL 5 REAL open suitcases with items packed inside
	var vp: SubViewport = SubViewport.new()
	vp.size = Vector2i(1920, 1280)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.msaa_3d = Viewport.MSAA_4X
	vp.own_world_3d = true
	root.add_child(vp)

	var world_env: WorldEnvironment = WorldEnvironment.new()
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.16, 0.19, 0.22, 1.0)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.94, 0.90, 0.84, 1.0)
	env.ambient_light_energy = 0.85
	world_env.environment = env
	vp.add_child(world_env)

	var key: DirectionalLight3D = DirectionalLight3D.new()
	key.light_energy = 1.65
	key.light_color = Color(1.0, 0.96, 0.90, 1.0)
	key.rotation_degrees = Vector3(-58.0, 24.0, 0.0)
	key.shadow_enabled = true
	vp.add_child(key)

	var fill: DirectionalLight3D = DirectionalLight3D.new()
	fill.light_energy = 0.6
	fill.light_color = Color(0.80, 0.88, 1.0, 1.0)
	fill.rotation_degrees = Vector3(-35.0, -145.0, 0.0)
	vp.add_child(fill)

	for cfg: Dictionary in bag_configs:
		var packed: PackedScene = load(cfg["scene"]) as PackedScene
		var bag: Node3D = packed.instantiate() as Node3D
		bag.position = cfg["pos"]
		if bag is RigidBody3D:
			(bag as RigidBody3D).freeze = true
		vp.add_child(bag)

		var opening: BaggageOpening = bag.get("opening") as BaggageOpening
		if opening != null:
			opening._set_lid_progress(1.0)
		else:
			var anim: AnimationPlayer = bag.find_child("AnimationPlayer", true, false) as AnimationPlayer
			if anim != null and anim.has_animation("Open"):
				anim.play("Open")
				anim.seek(anim.get_animation("Open").length, true)
				anim.pause()

		var comp: BaggageCompartment = bag.call("get_compartment") as BaggageCompartment
		if comp != null:
			var item_list: Array[FindItemData] = []
			for iid: StringName in cfg["items"]:
				item_list.append(FindItemRegistry.get_item_data(iid))
			var floor_y: float = comp.compartment_offset.y
			var poses: Array[Transform3D] = comp._calculate_item_poses(item_list, floor_y)
			comp.contents_data.is_generated = true
			comp.contents_data.awaiting_first_open = false
			for i: int in range(item_list.size()):
				comp.contents_data.add_or_update_record(item_list[i].id, poses[i], false)
				var ext: Vector3 = BaggagePacker.get_half_extents_in_basis(item_list[i], poses[i].basis)
				var gc: Vector3 = poses[i].origin + poses[i].basis * item_list[i].collision_center
				print("[SCENE] %-16s | %-20s | center=(%+.3f, %+.3f, %+.3f) | bottom=%.4f | top=%.4f" % [
					cfg["kind"], String(item_list[i].id), gc.x, gc.y, gc.z, gc.y - ext.y, gc.y + ext.y
				])
			comp.on_docked(false)

	var cam: Camera3D = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 1.76
	cam.position = Vector3(0.04, 2.2, 0.21)
	vp.add_child(cam)
	cam.look_at(Vector3(0.04, 0.05, 0.07), Vector3.UP)

	for _i: int in range(6):
		await process_frame

	var img: Image = vp.get_texture().get_image()
	if img != null:
		var global_out: String = ProjectSettings.globalize_path(OUT_PATH)
		img.save_png(global_out)
		print("Saved suitcase verification screenshot: ", global_out)

	print("CLEARANCE_CHECK: ", "PASS" if failures == 0 else "FAIL")
	vp.queue_free()
	await process_frame
	quit.call_deferred(0 if failures == 0 else 1)
