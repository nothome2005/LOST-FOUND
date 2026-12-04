extends SceneTree

## Captures 4 animated promo clips (720x405 PNG sequences) and 2 HUD-free 1440x810 hero shots
## from real project scenes for the LOST&FOUND website, itch.io, and Game Jolt.

const FRAMES_ROOT: String = "res://_DevTest/screenshots/promo_frames"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var mriya_only: bool = OS.get_cmdline_user_args().has("--mriya-only")
	if not mriya_only:
		await _capture_vortex_menu()
	await _capture_world_clips(mriya_only)
	print("PROMO MEDIA CAPTURE COMPLETE")
	quit()


func _capture_vortex_menu() -> void:
	print("--- Capturing Clip 1: vortex_menu ---")
	var out_dir: String = _ensure_clip_dir("vortex_menu")
	var menu_scene: PackedScene = load("res://scenes/ui/main_menu.tscn") as PackedScene
	var menu: Node3D = menu_scene.instantiate() as Node3D
	root.add_child(menu)
	current_scene = menu
	root.size = Vector2i(720, 405)

	# Wait for the menu fade-in tween to complete cleanly.
	await _settle(50)

	for i: int in range(42):
		await _settle(2)
		await _save_frame(out_dir, i)

	menu.queue_free()
	await _settle(6)
	print("DONE: vortex_menu (42 frames)")


func _capture_world_clips(mriya_only: bool = false) -> void:
	var main_scene: PackedScene = load("res://scenes/world/main.tscn") as PackedScene
	var game: Node3D = main_scene.instantiate() as Node3D
	root.add_child(game)
	current_scene = game
	await _settle(12)

	var landing: Node = game.get_node_or_null("LandingSequence")
	if landing != null:
		landing.emit_signal("sequence_finished")
	await _settle(8)

	# Hide HUD for clean cinematic promotional renders.
	var hud: CanvasLayer = game.find_child("HUD", true, false) as CanvasLayer
	if hud != null:
		hud.visible = false

	var cam := Camera3D.new()
	cam.fov = 64.0
	game.add_child(cam)
	cam.make_current()

	if not mriya_only:
		# Install full cozy hangar + automation suite.
		var directives: Node = root.get_node("Directives")
		directives.set("balance", 50000)
		directives.call("set_equipment_available", true)
		for id: StringName in [
			&"conveyor", &"fast_motor", &"scanner", &"flipper",
			&"opener", &"laser_cutter", &"hydraulic_cutters", &"confiscator",
			&"chute", &"vacuum", &"tape_player", &"cassette_set", &"coffee_maker", &"desk_fan"
		]:
			directives.call("purchase_equipment", id)
		await _settle(12)

		# Clean 1440x810 Hero Shot 1: Upgraded Hangar Overview
		root.size = Vector2i(1440, 810)
		cam.position = Vector3(0.35, 1.65, 4.65)
		cam.look_at(Vector3(-0.35, 1.35, -4.5))
		await _settle(8)
		await RenderingServer.frame_post_draw
		var hero_hangar: Image = root.get_texture().get_image()
		hero_hangar.save_png("res://_DevTest/screenshots/promo_hero_hangar.png")
		print("SAVED: promo_hero_hangar.png")

		# Clip 2: Sorting Conveyor + X-Ray Analyzer + Pneumatic Flipper
		print("--- Capturing Clip 2: automation_line ---")
		var auto_dir: String = _ensure_clip_dir("automation_line")
		root.size = Vector2i(720, 405)
		cam.fov = 62.0
		cam.position = Vector3(0.75, 1.85, 2.05)
		cam.look_at(Vector3(-2.15, 1.15, -1.65))
		await _settle(6)

		var conveyor: Node = get_first_node_in_group(&"sorting_conveyor")
		var starter_bag: RigidBody3D = game.get_node_or_null("Baggage/StarterCase") as RigidBody3D
		if conveyor != null and starter_bag != null:
			conveyor.call("place_item", starter_bag)

		var contraband_fed: bool = false
		for i: int in range(48):
			if i == 24 and not contraband_fed and conveyor != null:
				contraband_fed = true
				var bag_scene: PackedScene = load("res://scenes/items/spinner_suitcase.tscn") as PackedScene
				if bag_scene != null:
					var bag: Suitcase = bag_scene.instantiate() as Suitcase
					bag.contents_data = BaggageContentsData.new()
					bag.contents_data.is_generated = true
					bag.contents_data.awaiting_first_open = true
					bag.contents_data.add_or_update_record(&"wristwatch", Transform3D.IDENTITY)
					game.add_child(bag)
					conveyor.call("place_item", bag)
			await _settle(2)
			await _save_frame(auto_dir, i)
		print("DONE: automation_line (48 frames)")

	# Clip 3: An-225 Mriya Exterior & Cargo Ramp Lowering
	print("--- Capturing Clip 3: mriya_ramp ---")
	var mriya_dir: String = _ensure_clip_dir("mriya_ramp")
	var aircraft: An225Mriya = game.get_node_or_null("Aircraft") as An225Mriya
	if aircraft != null:
		aircraft.reveal()
		await _settle(6)
		# Gently tone down heavy interior-calibrated fog for crisp exterior airfield visibility.
		var world_env: WorldEnvironment = game.find_child("WorldEnvironment", true, false) as WorldEnvironment
		var orig_fog_density: float = 0.0
		var orig_fog_enabled: bool = false
		var orig_vol_fog: bool = false
		if world_env != null and world_env.environment != null:
			orig_fog_enabled = world_env.environment.fog_enabled
			orig_fog_density = world_env.environment.fog_density
			orig_vol_fog = world_env.environment.volumetric_fog_enabled
			world_env.environment.fog_density = minf(orig_fog_density, 0.0025)
			world_env.environment.volumetric_fog_enabled = false

		var ramp_foot_pos: Vector3 = aircraft.ramp_foot.global_position
		var cargo_exit_pos: Vector3 = aircraft.cargo_exit.global_position
		var ramp_dir: Vector3 = ramp_foot_pos - cargo_exit_pos
		ramp_dir.y = 0.0
		if ramp_dir.length_squared() < 0.01:
			ramp_dir = Vector3(-1.0, 0.0, 0.0)
		else:
			ramp_dir = ramp_dir.normalized()
		var side_dir: Vector3 = Vector3.UP.cross(ramp_dir).normalized()
		var cam_pos: Vector3 = ramp_foot_pos + ramp_dir * 13.5 + side_dir * 9.5 + Vector3(0.0, 3.6, 0.0)
		var look_target: Vector3 = cargo_exit_pos + Vector3(0.0, 1.8, 0.0)
		print("MRIYA CAM: ", cam_pos, " -> ", look_target, " (aircraft=", aircraft.global_position, ")")

		root.size = Vector2i(720, 405)
		cam.fov = 60.0
		cam.position = cam_pos
		cam.look_at(look_target)
		await _settle(4)
		aircraft.open_ramp()

		for i: int in range(48):
			await _settle(3)
			await _save_frame(mriya_dir, i)

		# Clean 1440x810 Hero Shot 2: An-225 Mriya with Lowered Ramp
		root.size = Vector2i(1440, 810)
		await _settle(8)
		await RenderingServer.frame_post_draw
		var hero_mriya: Image = root.get_texture().get_image()
		hero_mriya.save_png("res://_DevTest/screenshots/promo_hero_mriya.png")
		print("SAVED: promo_hero_mriya.png")

		if world_env != null and world_env.environment != null:
			world_env.environment.fog_enabled = orig_fog_enabled
			world_env.environment.fog_density = orig_fog_density
			world_env.environment.volumetric_fog_enabled = orig_vol_fog
	else:
		printerr("WARNING: Aircraft node not found!")
	print("DONE: mriya_ramp (48 frames)")

	if not mriya_only:
		# Clip 4: Cozy Workbench, Press, CRT Terminal, Desk Fan & Claims Board Tour
		print("--- Capturing Clip 4: workbench_tour ---")
		var bench_dir: String = _ensure_clip_dir("workbench_tour")
		root.size = Vector2i(720, 405)
		cam.fov = 60.0
		var start_pos := Vector3(0.35, 1.78, 0.45)
		var end_pos := Vector3(1.15, 1.55, 3.20)
		var start_look := Vector3(2.85, 1.05, 0.25)
		var end_look := Vector3(3.35, 1.08, 1.90)

		for i: int in range(45):
			var t: float = float(i) / 44.0
			var smooth_t: float = t * t * (3.0 - 2.0 * t)
			cam.position = start_pos.lerp(end_pos, smooth_t)
			cam.look_at(start_look.lerp(end_look, smooth_t))
			await _settle(2)
			await _save_frame(bench_dir, i)
		print("DONE: workbench_tour (45 frames)")

	game.queue_free()
	await _settle(4)


func _ensure_clip_dir(clip_name: String) -> String:
	var res_path: String = FRAMES_ROOT + "/" + clip_name
	var abs_path: String = ProjectSettings.globalize_path(res_path)
	DirAccess.make_dir_recursive_absolute(abs_path)
	return res_path


func _save_frame(dir_res_path: String, index: int) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	img.save_png("%s/frame_%03d.png" % [dir_res_path, index])


func _settle(count: int) -> void:
	for _i: int in range(count):
		await physics_frame
		await process_frame
