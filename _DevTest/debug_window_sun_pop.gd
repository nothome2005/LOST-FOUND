extends SceneTree

const SHOT_DIR: String = "res://_DevTest/screenshots/"

var _world: Node3D
var _hangar: Node3D
var _sun: DirectionalLight3D
var _camera: Camera3D
var _player: CharacterBody3D


func _initialize() -> void:
	_run.call_deferred()


func _wait_frames(n: int) -> void:
	for _i: int in range(n):
		await process_frame


func _capture(name: String) -> Image:
	await _wait_frames(2)
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	if not name.is_empty():
		img.save_png(SHOT_DIR + name + ".png")
	return img


func _has_line_of_sight(world_pt: Vector3) -> bool:
	var space: PhysicsDirectSpaceState3D = _world.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(_camera.global_position, world_pt + Vector3(0.0, 0.08, 0.0), 1)
	var hit: Dictionary = space.intersect_ray(q)
	return hit.is_empty()


func _sample_floor_luma(img: Image, world_pt: Vector3) -> float:
	if _camera.is_position_behind(world_pt):
		return -1.0
	if not _has_line_of_sight(world_pt):
		return -1.0
	var vis_size: Vector2 = root.get_visible_rect().size
	var scale_xy := Vector2(float(img.get_width()) / vis_size.x, float(img.get_height()) / vis_size.y)
	var p: Vector2 = _camera.unproject_position(world_pt) * scale_xy
	var x: int = int(round(p.x))
	var y: int = int(round(p.y))
	if x < 60 or x >= img.get_width() - 60 or y < 60 or y >= img.get_height() - 60:
		return -1.0
	var acc: float = 0.0
	var count: int = 0
	for dy: int in range(-6, 7, 2):
		for dx: int in range(-6, 7, 2):
			var c: Color = img.get_pixel(x + dx, y + dy)
			acc += c.r * 0.299 + c.g * 0.587 + c.b * 0.114
			count += 1
	return acc / float(count)


func _set_pose(pos: Vector3, look_target: Vector3) -> void:
	_player.global_position = Vector3(pos.x, 0.05, pos.z)
	_camera.global_position = pos
	_camera.look_at(look_target)


func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var verify_only: bool = "--verify" in args

	var packed: PackedScene = load("res://scenes/world/main.tscn")
	_world = packed.instantiate()
	root.add_child(_world)
	current_scene = _world

	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(Vector2i(1280, 720))
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	await _wait_frames(8)

	_world.get_node("HUD").visible = false
	_player = _world.get_node("Player")
	_player.set_physics_process(false)
	_player.set_process(false)
	_player.set_process_unhandled_input(false)
	_camera = _player.get_node("%Camera3D")
	_camera.fov = 78.0
	_hangar = _world.get_node("Hangar")
	_sun = _hangar.get_node("Lighting/Sun")

	# Hide obstructions (dust, archive cage, loose aisle baggage)
	for path_str: String in ["Lighting/SunbeamDust", "Equipment/ArchiveLiftSystem"]:
		var node: Node = _hangar.get_node_or_null(path_str)
		if node != null:
			node.visible = false
	var baggage_root: Node3D = _world.get_node_or_null("Baggage") as Node3D
	if baggage_root != null:
		baggage_root.visible = false

	await _wait_frames(6)

	var pts: Array[Vector3] = [
		Vector3(0.0, 0.01, 0.55),   # between chevrons center
		Vector3(-0.65, 0.01, 0.55), # between chevrons right
		Vector3(-1.35, 0.01, 0.55), # between chevrons far right
		Vector3(0.0, 0.01, -0.25),  # rear chevron
		Vector3(-0.65, 0.01, -0.25),# rear chevron right
		Vector3(0.45, 0.01, -0.25), # rear chevron left
	]
	var pt_names: Array[String] = ["btw_mid", "btw_right", "btw_far", "rear_chev", "rear_right", "rear_left"]

	if verify_only:
		var stand_pos := Vector3(0.5, 1.62, -2.5)
		_player.global_position = Vector3(stand_pos.x, 0.05, stand_pos.z)
		_camera.global_position = stand_pos
		_camera.look_at(Vector3(-0.65, 0.01, 0.55), Vector3.UP)
		var base_yaw: float = _camera.rotation_degrees.y

		var v_min_l: Array[float] = []
		var v_max_l: Array[float] = []
		var v_min_rot: Array[Vector3] = []
		var v_max_rot: Array[Vector3] = []
		var v_samples: Array[int] = []
		for _i: int in range(pts.size()):
			v_min_l.append(999.0)
			v_max_l.append(-1.0)
			v_min_rot.append(Vector3.ZERO)
			v_max_rot.append(Vector3.ZERO)
			v_samples.append(0)

		var total_poses: int = 0
		for pitch_deg: int in range(-35, 11, 5):
			for yaw_off: int in range(-30, 31, 5):
				total_poses += 1
				var rot := Vector3(float(pitch_deg), base_yaw + float(yaw_off), 0.0)
				_camera.rotation_degrees = rot
				var img: Image = await _capture("")
				for i: int in range(pts.size()):
					var l: float = _sample_floor_luma(img, pts[i])
					if l < 0.0:
						continue
					v_samples[i] += 1
					if l < v_min_l[i]:
						v_min_l[i] = l
						v_min_rot[i] = rot
					if l > v_max_l[i]:
						v_max_l[i] = l
						v_max_rot[i] = rot

		print("=== CLEAN PITCH/YAW STABILITY SWEEP (%d poses at %s) ===" % [total_poses, str(stand_pos)])
		var v_best_idx: int = -1
		var v_best_span: float = 0.0
		for i: int in range(pts.size()):
			var span: float = v_max_l[i] - v_min_l[i] if v_max_l[i] >= 0.0 else 0.0
			print("  %-10s (n=%3d): min=%.4f max=%.4f span=%.4f | min_rot=%s | max_rot=%s" % [
				pt_names[i], v_samples[i], v_min_l[i], v_max_l[i], span, str(v_min_rot[i]), str(v_max_rot[i])
			])
			if span > v_best_span:
				v_best_span = span
				v_best_idx = i
		print("MAX_SPAN=%.4f (pt=%s)" % [v_best_span, pt_names[v_best_idx] if v_best_idx >= 0 else "none"])
		if v_best_idx >= 0:
			_camera.rotation_degrees = v_min_rot[v_best_idx]
			await _capture("sunpop_verified_A")
			_camera.rotation_degrees = v_max_rot[v_best_idx]
			await _capture("sunpop_verified_B")
		_world.queue_free()
		quit(0)
		return

	# 1. Blocker Identification Test
	_set_pose(Vector3(0.4, 1.62, -2.4), Vector3(-1.4, 0.5, 2.8))
	var base_img: Image = await _capture("")
	var base_l: Array[float] = []
	for pt: Vector3 in pts:
		base_l.append(_sample_floor_luma(base_img, pt))
	print("=== BLOCKER IDENTIFICATION AT (0.4, 1.62, -2.4) ===")
	print("  BASELINE: ", base_l.map(func(v: float) -> String: return "%.3f" % v))

	var blockers: Array[String] = [
		"Architecture/Walls/RightMiddle",
		"Architecture/Walls/RightRear",
		"Architecture/Walls/RightFront",
		"Architecture/Roof",
		"Architecture/Frames",
		"Equipment/Workbench",
		"Equipment/Pegboard",
		"Equipment/NoticeBoard",
		"Lighting/Sun",
	]
	for bpath: String in blockers:
		var bn: Node3D = _hangar.get_node_or_null(bpath) as Node3D
		if bn == null:
			continue
		bn.visible = false
		var bimg: Image = await _capture("")
		var diffs: Array[String] = []
		for i: int in range(pts.size()):
			var lv: float = _sample_floor_luma(bimg, pts[i])
			diffs.append("%s:%+.3f" % [pt_names[i], lv - base_l[i]])
		bn.visible = true
		print("  HIDE %-30s | %s" % [bpath, " ".join(diffs)])

	# 2. Unobstructed 2D Sweep
	var min_luma: Array[float] = []
	var max_luma: Array[float] = []
	var min_pose: Array[Array] = []
	var max_pose: Array[Array] = []
	for _i: int in range(pts.size()):
		min_luma.append(999.0)
		max_luma.append(-1.0)
		min_pose.append([])
		max_pose.append([])

	var poses: Array[Array] = []
	for sx: float in [-2.0, -1.0, 0.0, 1.0, 2.0, 3.0]:
		for sz: float in [-4.5, -3.5, -2.5, -1.5, -0.8]:
			var pos := Vector3(sx, 1.62, sz)
			for tx: float in [-3.0, -1.5, 0.0]:
				for ty: float in [-0.4, 0.4, 1.2]:
					poses.append([pos, Vector3(tx, ty, 3.0)])
	for sx: float in [-1.5, 0.0, 1.5]:
		for sz: float in [3.5, 4.5]:
			poses.append([Vector3(sx, 1.62, sz), Vector3(-0.5, 0.0, -1.0)])

	for pose: Array in poses:
		_set_pose(pose[0], pose[1])
		var img: Image = await _capture("")
		for i: int in range(pts.size()):
			var l: float = _sample_floor_luma(img, pts[i])
			if l < 0.0:
				continue
			if l < min_luma[i]:
				min_luma[i] = l
				min_pose[i] = pose
			if l > max_luma[i]:
				max_luma[i] = l
				max_pose[i] = pose

	print("=== UNOBSTRUCTED 2D SWEEP (%d poses) ===" % poses.size())
	var best_idx: int = -1
	var best_span: float = 0.0
	for i: int in range(pts.size()):
		var span: float = max_luma[i] - min_luma[i] if max_luma[i] >= 0.0 else 0.0
		print("  %-10s: min=%.4f max=%.4f span=%.4f | min=%s | max=%s" % [
			pt_names[i], min_luma[i], max_luma[i], span, str(min_pose[i]), str(max_pose[i])
		])
		if span > best_span:
			best_span = span
			best_idx = i

	print("MAX_SPAN=%.4f (pt=%s)" % [best_span, pt_names[best_idx] if best_idx >= 0 else "none"])

	if best_idx < 0:
		_world.queue_free()
		quit(0)
		return

	var p_dark: Array = min_pose[best_idx]
	var p_bright: Array = max_pose[best_idx]
	var tpt: Vector3 = pts[best_idx]

	if verify_only:
		_set_pose(p_dark[0], p_dark[1])
		await _capture("sunpop_fixed_dark")
		_set_pose(p_bright[0], p_bright[1])
		await _capture("sunpop_fixed_bright")
		_world.queue_free()
		quit(0)
		return

	_set_pose(p_dark[0], p_dark[1])
	await _capture("sunpop_clean_dark")
	_set_pose(p_bright[0], p_bright[1])
	await _capture("sunpop_clean_bright")

	if best_span > 0.06:
		var orig_mode: int = _sun.directional_shadow_mode
		var orig_dist: float = _sun.directional_shadow_max_distance
		var orig_s1: float = _sun.directional_shadow_split_1
		var orig_s2: float = _sun.directional_shadow_split_2
		var orig_s3: float = _sun.directional_shadow_split_3
		var orig_pancake: float = _sun.directional_shadow_pancake_size
		var orig_blend: bool = _sun.directional_shadow_blend_splits
		var orig_far: float = _camera.far
		var orig_near: float = _camera.near
		var orig_lod: float = root.mesh_lod_threshold
		var env: Environment = (_hangar.get_node("WorldEnvironment") as WorldEnvironment).environment
		var orig_fog: bool = env.volumetric_fog_enabled

		var arch_meshes: Array[MeshInstance3D] = []
		var occ_nodes: Array[OccluderInstance3D] = []
		var st2: Array[Node] = [_hangar.get_node("Architecture")]
		while not st2.is_empty():
			var n: Node = st2.pop_back()
			for c: Node in n.get_children():
				st2.append(c)
			if n is MeshInstance3D:
				arch_meshes.append(n)
			elif n is OccluderInstance3D:
				occ_nodes.append(n)

		var tests: Array[String] = [
			"H0_baseline",
			"H1_pancake_0",
			"H2_pancake_5",
			"H3_pancake_80",
			"H4_maxdist_45",
			"H5_maxdist_110",
			"H6_occ_off",
			"H7_cull_margin",
			"H8_double_sided",
			"H9_pssm2",
			"H10_orthogonal",
			"H11_no_blend_splits",
			"H12_camera_far_300",
			"H13_lod_off",
			"H14_no_fog",
			"H15_no_lightmap",
		]
		print("=== 15-HYPOTHESIS ABLATION ===")
		for t: String in tests:
			_sun.directional_shadow_mode = orig_mode
			_sun.directional_shadow_max_distance = orig_dist
			_sun.directional_shadow_split_1 = orig_s1
			_sun.directional_shadow_split_2 = orig_s2
			_sun.directional_shadow_split_3 = orig_s3
			_sun.directional_shadow_pancake_size = orig_pancake
			_sun.directional_shadow_blend_splits = orig_blend
			_camera.far = orig_far
			_camera.near = orig_near
			root.mesh_lod_threshold = orig_lod
			env.volumetric_fog_enabled = orig_fog
			_hangar.get_node("LightmapGI").visible = true
			for occ: OccluderInstance3D in occ_nodes:
				occ.visible = true
			for mi: MeshInstance3D in arch_meshes:
				mi.extra_cull_margin = 0.0
				mi.ignore_occlusion_culling = false
				if not mi.name.ends_with("Glazing"):
					mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

			match t:
				"H1_pancake_0":
					_sun.directional_shadow_pancake_size = 0.0
				"H2_pancake_5":
					_sun.directional_shadow_pancake_size = 5.0
				"H3_pancake_80":
					_sun.directional_shadow_pancake_size = 80.0
				"H4_maxdist_45":
					_sun.directional_shadow_max_distance = 45.0
					_sun.directional_shadow_split_1 = 0.25
					_sun.directional_shadow_split_2 = 0.50
					_sun.directional_shadow_split_3 = 0.75
				"H5_maxdist_110":
					_sun.directional_shadow_max_distance = 110.0
					_sun.directional_shadow_split_1 = 0.06
					_sun.directional_shadow_split_2 = 0.18
					_sun.directional_shadow_split_3 = 0.46
				"H6_occ_off":
					for occ: OccluderInstance3D in occ_nodes:
						occ.visible = false
				"H7_cull_margin":
					for mi: MeshInstance3D in arch_meshes:
						mi.extra_cull_margin = 32.0
						mi.ignore_occlusion_culling = true
				"H8_double_sided":
					for mi: MeshInstance3D in arch_meshes:
						if not mi.name.ends_with("Glazing"):
							mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
				"H9_pssm2":
					_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
					_sun.directional_shadow_max_distance = 28.0
					_sun.directional_shadow_split_1 = 0.5
				"H10_orthogonal":
					_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
					_sun.directional_shadow_max_distance = 22.0
				"H11_no_blend_splits":
					_sun.directional_shadow_blend_splits = false
				"H12_camera_far_300":
					_camera.far = 300.0
					_camera.near = 0.08
				"H13_lod_off":
					root.mesh_lod_threshold = 0.0
				"H14_no_fog":
					env.volumetric_fog_enabled = false
				"H15_no_lightmap":
					_hangar.get_node("LightmapGI").visible = false

			_set_pose(p_dark[0], p_dark[1])
			var ld: float = _sample_floor_luma(await _capture(""), tpt)
			_set_pose(p_bright[0], p_bright[1])
			var lb: float = _sample_floor_luma(await _capture(""), tpt)
			print("  %-22s | dark=%.4f bright=%.4f | span=%.4f" % [t, ld, lb, abs(lb - ld)])

	_world.queue_free()
	quit(0)
