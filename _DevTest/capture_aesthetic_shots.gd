extends SceneTree

## Captures a curated set of 7 cinematic 1920x1080 screenshots in _DevTest/screenshots/aesthetic/
## without HUD or tutorial overlays, using real project scenes and assets.

const OUT_DIR: String = "res://_DevTest/screenshots/aesthetic"
const FIND_ITEM_SCENE_PATH: String = "res://scenes/items/find_item.tscn"
const DisplayShelfScript = preload("res://scenes/world/display_shelf.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var birds_eye_only: bool = OS.get_cmdline_user_args().has("--birds-eye-only")

	if not birds_eye_only:
		await _capture_main_menu()
	await _capture_hangar_and_airfield(birds_eye_only)

	print("AESTHETIC SCREENSHOTS COMPLETE")
	quit()


func _capture_main_menu() -> void:
	var menu_scene: PackedScene = load("res://scenes/ui/main_menu.tscn") as PackedScene
	if menu_scene == null:
		return
	var menu: Node = menu_scene.instantiate()
	root.add_child(menu)
	current_scene = menu
	root.size = Vector2i(1920, 1080)
	await _settle(55)
	await _save_shot("01_main_menu_vortex.png")
	menu.queue_free()
	await _settle(6)


func _capture_hangar_and_airfield(birds_eye_only: bool = false) -> void:
	var main_scene: PackedScene = load("res://scenes/world/main.tscn") as PackedScene
	var game: Node3D = main_scene.instantiate() as Node3D
	root.add_child(game)
	current_scene = game
	root.size = Vector2i(1920, 1080)
	await _settle(14)

	var landing: Node = game.get_node_or_null("LandingSequence")
	if landing != null:
		landing.emit_signal("sequence_finished")
	await _settle(10)

	# Hide ALL CanvasLayers (HUD, TutorialObjectives, TutorialNotebook, etc.) for pure cinematic shots
	for child: Node in game.find_children("", "CanvasLayer", true, false):
		if child is CanvasLayer:
			(child as CanvasLayer).visible = false

	# Install cozy + automation upgrades for rich visual detail
	var directives: Node = root.get_node_or_null("Directives")
	if directives != null:
		directives.set("balance", 50000)
		directives.call("set_equipment_available", true)
		for id: StringName in [
			&"conveyor", &"fast_motor", &"scanner", &"flipper",
			&"opener", &"laser_cutter", &"hydraulic_cutters", &"confiscator",
			&"chute", &"vacuum", &"turtle",
			&"tape_player", &"cassette_set", &"coffee_maker", &"desk_fan"
		]:
			directives.call("purchase_equipment", id)
	await _settle(14)

	var cam := Camera3D.new()
	cam.near = 0.05
	cam.far = 650.0
	game.add_child(cam)
	cam.make_current()

	if birds_eye_only:
		# Shot 9: High-angle diagonal bird's-eye inside the hangar (safely below roof ridge)
		await _shot(cam, 66.0, Vector3(-2.6, 3.45, 4.9), Vector3(0.8, 0.85, -1.5), "09_hangar_interior_high_angle.png")

		# Shot 8: Exterior Bird's-Eye 3/4 view over the Hangar, Apron & An-225 Mriya
		var aircraft_be: An225Mriya = game.get_node_or_null("Aircraft") as An225Mriya
		var world_env_be: WorldEnvironment = game.find_child("WorldEnvironment", true, false) as WorldEnvironment
		if world_env_be != null and world_env_be.environment != null:
			world_env_be.environment.fog_density = minf(world_env_be.environment.fog_density, 0.0014)
			world_env_be.environment.volumetric_fog_enabled = false
		if aircraft_be != null:
			aircraft_be.reveal()
			await _settle(8)
			aircraft_be.open_ramp()
			await _settle(45)
		await _shot(cam, 46.0, Vector3(-28.0, 42.0, 56.0), Vector3(32.0, 1.5, 4.0), "08_airfield_birds_eye.png")

		game.queue_free()
		await _settle(4)
		return

	# Shot 2: Wide Golden-Hour Hangar Overview (54 deg FOV)
	await _shot(cam, 54.0, Vector3(0.45, 1.72, 4.75), Vector3(-0.35, 1.28, -4.5), "02_hangar_golden_hour.png")

	# Shot 3: Workbench Craft & Tubes Close-Up with a suitcase + finds on the green mat (46 deg FOV)
	var bag_scene: PackedScene = load("res://scenes/items/spinner_suitcase.tscn") as PackedScene
	var bench_props: Array[Node] = []
	if bag_scene != null:
		var bench_bag: Suitcase = bag_scene.instantiate() as Suitcase
		game.add_child(bench_bag)
		bench_bag.freeze = false
		bench_bag.global_position = Vector3(2.82, 1.02, -0.08)
		bench_bag.rotation_degrees = Vector3(0.0, -78.0, 0.0)
		bench_props.append(bench_bag)
	var item_scene: PackedScene = load(FIND_ITEM_SCENE_PATH) as PackedScene
	if item_scene != null:
		var watch: FindItem = item_scene.instantiate() as FindItem
		watch.item_data = FindItemRegistry.get_item_data(&"wristwatch")
		if watch.item_data != null:
			game.add_child(watch)
			watch.freeze = true
			watch.global_position = Vector3(2.74, 0.96, 0.38)
			watch.rotation_degrees = Vector3(0.0, 28.0, 0.0)
			bench_props.append(watch)
		var cam_item: FindItem = item_scene.instantiate() as FindItem
		cam_item.item_data = FindItemRegistry.get_item_data(&"travel_camera")
		if cam_item.item_data != null:
			game.add_child(cam_item)
			cam_item.freeze = true
			cam_item.global_position = Vector3(2.96, 0.96, 0.50)
			cam_item.rotation_degrees = Vector3(0.0, -35.0, 0.0)
			bench_props.append(cam_item)
	await _shot(cam, 46.0, Vector3(1.15, 1.72, 1.18), Vector3(2.85, 0.98, 0.05), "03_workbench_inspection.png")
	for p: Node in bench_props:
		p.queue_free()

	# Shot 4: Retro Desk, CRT Terminal, Claims Board & Cozy Amenities (45 deg FOV, no tutorial popups)
	await _shot(cam, 45.0, Vector3(1.38, 1.50, 3.12), Vector3(3.45, 1.08, 1.92), "04_retro_desk_terminal.png")

	# Shot 5: Automation Conveyor + X-Ray Scanner in Action (50 deg FOV)
	var starter: Suitcase = game.get_node_or_null("Baggage/StarterCase") as Suitcase
	var conveyor: Node = get_first_node_in_group(&"sorting_conveyor")
	if conveyor != null and starter != null:
		starter.freeze = false
		conveyor.call("place_item", starter)
	if conveyor != null and bag_scene != null:
		var extra_bag: Suitcase = bag_scene.instantiate() as Suitcase
		extra_bag.contents_data = BaggageContentsData.new()
		extra_bag.contents_data.is_generated = true
		extra_bag.contents_data.awaiting_first_open = true
		extra_bag.contents_data.add_or_update_record(&"wristwatch", Transform3D.IDENTITY)
		game.add_child(extra_bag)
		conveyor.call("place_item", extra_bag)
	await _settle(26)
	await _shot(cam, 50.0, Vector3(0.85, 1.82, 1.95), Vector3(-2.15, 1.12, -1.65), "05_automation_xray_line.png")

	# Shot 7: DisplayShelf (Trophy Shelf) populated with rare/secret finds (42 deg FOV)
	var shelf = game.get_node_or_null("Hangar/Equipment/DisplayShelf")
	if shelf != null and item_scene != null:
		var trophy_ids: Array[StringName] = [&"travel_camera", &"alarm_clock", &"moon_lamp", &"companion_cube"]
		for idx: int in range(trophy_ids.size()):
			var data: Resource = FindItemRegistry.get_item_data(trophy_ids[idx])
			if data == null:
				continue
			var it: FindItem = item_scene.instantiate() as FindItem
			it.item_data = data
			game.add_child(it)
			var offset: Vector3 = Vector3(0.0, 0.25 * float(idx % 2), -0.35 + 0.23 * float(idx))
			var trans: Transform3D = shelf.call("get_placement_for", it, shelf.global_position + offset)
			shelf.call("place_item", it, trans)
		await _settle(16)
		var shelf_pos: Vector3 = (shelf as Node3D).global_position
		await _shot(cam, 44.0, shelf_pos + Vector3(0.55, 1.32, 1.55), shelf_pos + Vector3(0.0, 1.12, 0.0), "07_trophy_shelf_cozy.png")

	# Shot 6: Epic An-225 Mriya Exterior 3/4 Wide Shot showing full wingspan, 6 engines & lowered ramp (48 deg FOV)
	var aircraft: An225Mriya = game.get_node_or_null("Aircraft") as An225Mriya
	if aircraft != null:
		aircraft.reveal()
		await _settle(8)
		var world_env: WorldEnvironment = game.find_child("WorldEnvironment", true, false) as WorldEnvironment
		if world_env != null and world_env.environment != null:
			world_env.environment.fog_density = minf(world_env.environment.fog_density, 0.0018)
			world_env.environment.volumetric_fog_enabled = false
		aircraft.open_ramp()
		await _settle(55)
		var ac_pos: Vector3 = aircraft.global_position
		var ramp_foot_pos: Vector3 = aircraft.ramp_foot.global_position
		var cargo_exit_pos: Vector3 = aircraft.cargo_exit.global_position
		var ramp_dir: Vector3 = ramp_foot_pos - cargo_exit_pos
		ramp_dir.y = 0.0
		ramp_dir = Vector3(-1.0, 0.0, 0.0) if ramp_dir.length_squared() < 0.01 else ramp_dir.normalized()
		var side_dir: Vector3 = Vector3.UP.cross(ramp_dir).normalized()
		# Front-3/4 hero angle showing nose, engines, and MRIYA livery without foreground winglet
		var cam_pos: Vector3 = ac_pos - ramp_dir * 44.0 + side_dir * 21.0 + Vector3(0.0, 4.4, 0.0)
		var look_target: Vector3 = ac_pos - ramp_dir * 6.0 + Vector3(0.0, 4.2, 0.0)
		await _shot(cam, 50.0, cam_pos, look_target, "06_mriya_airfield_epic.png")

	game.queue_free()
	await _settle(4)


func _shot(cam: Camera3D, fov_deg: float, pos: Vector3, target: Vector3, filename: String) -> void:
	cam.fov = fov_deg
	cam.position = pos
	cam.look_at(target)
	await _settle(10)
	await _save_shot(filename)


func _save_shot(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	var path: String = OUT_DIR + "/" + filename
	img.save_png(path)
	print("SAVED: ", path)


func _settle(count: int) -> void:
	for _i: int in range(count):
		await physics_frame
		await process_frame
