extends SceneTree

## Modular 1080p @ 30fps trailer clip capture runner for LOST&FOUND.
## Captures 10 live shots directly from real res:// scenes under _DevTest/trailer/frames/.
## Usage:
##   Godot_v4.8-beta5_win64_console.exe --path . --windowed --resolution 1920x1080 --fixed-fps 30 \
##       -s res://_DevTest/trailer/capture_trailer_clips.gd -- --clip=shot01_mriya

const FRAMES_ROOT: String = "res://_DevTest/trailer/frames"
const TARGET_SIZE: Vector2i = Vector2i(1920, 1080)
const JPG_QUALITY: float = 0.96

var _logged_res: bool = false


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
	DisplayServer.window_set_position(Vector2i(0, 0))
	DisplayServer.window_set_size(TARGET_SIZE)
	root.size = TARGET_SIZE

	var clip_name: String = "all"
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--clip="):
			clip_name = arg.substr(7)

	match clip_name:
		"shot01_mriya":
			await _shot01_mriya()
		"shot02_hangar":
			await _shot02_hangar()
		"shot03_uv_lock":
			await _shot03_uv_lock()
		"shot04_unzip_finds":
			await _shot04_unzip_finds()
		"shot05_contraband":
			await _shot05_contraband()
		"shot06_tech_tree":
			await _shot06_tech_tree()
		"shot07_turtle":
			await _shot07_turtle()
		"shot08_factory":
			await _shot08_factory()
		"shot09_archive_and_shelf":
			await _shot09_archive_and_shelf()
		"shot10_vortex_outro":
			await _shot10_vortex_outro()
		"all":
			await _shot01_mriya()
			await _shot02_hangar()
			await _shot03_uv_lock()
			await _shot04_unzip_finds()
			await _shot05_contraband()
			await _shot06_tech_tree()
			await _shot07_turtle()
			await _shot08_factory()
			await _shot09_archive_and_shelf()
			await _shot10_vortex_outro()
		_:
			printerr("Unknown --clip value: ", clip_name)
			quit(1)
			return

	print("TRAILER CLIP COMPLETE: ", clip_name)
	quit(0)


# ---------------------------------------------------------------------------
# SHOT 01: An-225 Mriya Exterior Reveal & Cargo Ramp Lowering (4.5s = 135f)
# ---------------------------------------------------------------------------
func _shot01_mriya() -> void:
	print("=== shot01_mriya ===")
	var out_dir: String = _ensure_clip_dir("shot01_mriya")
	var game: Node3D = await _load_main(true)

	var aircraft: An225Mriya = game.get_node_or_null("Aircraft") as An225Mriya
	var door: HangarDoor = game.get_node_or_null("Hangar/Architecture/Walls/RightFront") as HangarDoor
	if door != null:
		door.toggle_door()
	aircraft.reveal()
	await _ticks(6)

	var world_env: WorldEnvironment = game.find_child("WorldEnvironment", true, false) as WorldEnvironment
	if world_env != null and world_env.environment != null:
		world_env.environment.fog_density = minf(world_env.environment.fog_density, 0.002)
		world_env.environment.volumetric_fog_enabled = false

	var ramp_foot_pos: Vector3 = aircraft.ramp_foot.global_position
	var cargo_exit_pos: Vector3 = aircraft.cargo_exit.global_position
	var ramp_dir: Vector3 = ramp_foot_pos - cargo_exit_pos
	ramp_dir.y = 0.0
	ramp_dir = ramp_dir.normalized() if ramp_dir.length_squared() > 0.01 else Vector3(-1.0, 0.0, 0.0)
	var side_dir: Vector3 = Vector3.UP.cross(ramp_dir).normalized()

	var cam_start: Vector3 = ramp_foot_pos + ramp_dir * 18.0 + side_dir * 13.0 + Vector3(0.0, 5.2, 0.0)
	var cam_end: Vector3 = ramp_foot_pos + ramp_dir * 10.5 + side_dir * 5.5 + Vector3(0.0, 2.8, 0.0)
	var look_start: Vector3 = cargo_exit_pos + Vector3(0.0, 2.5, 0.0)
	var look_end: Vector3 = cargo_exit_pos + Vector3(0.0, 1.6, 0.0)

	var cam: Camera3D = _make_camera(game, 58.0, 2200.0)
	cam.position = cam_start
	cam.look_at(look_start)
	await _ticks(4)

	aircraft.open_ramp()

	const FRAMES: int = 135
	for i: int in range(FRAMES):
		var t: float = _smoothstep(float(i) / float(FRAMES - 1))
		cam.position = cam_start.lerp(cam_end, t)
		cam.look_at(look_start.lerp(look_end, t))
		await _step_and_save(out_dir, i)

	await _cleanup_world(game)


# ---------------------------------------------------------------------------
# SHOT 02: Retro-Industrial Hangar & Mountain of Unclaimed Bags (4.5s = 135f)
# ---------------------------------------------------------------------------
func _shot02_hangar() -> void:
	print("=== shot02_hangar ===")
	var out_dir: String = _ensure_clip_dir("shot02_hangar")
	var game: Node3D = await _load_main(true)
	await _ticks(18)

	var cam: Camera3D = _make_camera(game, 62.0, 500.0)
	var cam_start := Vector3(-0.35, 1.42, 4.95)
	var cam_end := Vector3(0.75, 1.52, 2.35)
	var look_start := Vector3(-0.75, 0.92, 1.85)
	var look_end := Vector3(2.85, 1.12, 0.35)

	const FRAMES: int = 135
	for i: int in range(FRAMES):
		var t: float = _smoothstep(float(i) / float(FRAMES - 1))
		cam.position = cam_start.lerp(cam_end, t)
		cam.look_at(look_start.lerp(look_end, t))
		await _step_and_save(out_dir, i)

	await _cleanup_world(game)


# ---------------------------------------------------------------------------
# SHOT 03: Tactile Inspection — UV Lamp Invisible Ink + Combination Dials (5.5s = 165f)
# ---------------------------------------------------------------------------
func _shot03_uv_lock() -> void:
	print("=== shot03_uv_lock ===")
	var out_dir: String = _ensure_clip_dir("shot03_uv_lock")
	var game: Node3D = await _load_main(true)
	await _ticks(16)

	var bench: StaticBody3D = game.get_node("Hangar/%Workbench") as StaticBody3D
	var pile_trunk: RigidBody3D = game.get_node("Baggage/PileTrunkA") as RigidBody3D
	bench.call("place_item", pile_trunk)
	await _ticks(12)

	var trunk: RigidBody3D = bench.get("item") as RigidBody3D
	var opening: BaggageOpening = trunk.get("opening") as BaggageOpening
	var combo_lock: BaggageLock = opening.locks[0]
	var code := Vector3i(3, 1, 5)
	combo_lock.set_inspection_code(code, "UV Ink")

	# Locate BaggagePuzzle and force crisp UV ink display matching our code.
	var puzzle: Node = _find_node_of_class(trunk, "BaggagePuzzle")
	var ink_mesh: MeshInstance3D = null
	var clue_label: Label3D = null
	if puzzle != null:
		puzzle.set_physics_process(false)
		clue_label = puzzle.get_node_or_null("%Clue") as Label3D
		ink_mesh = puzzle.get_node_or_null("%Ink") as MeshInstance3D
		if clue_label != null:
			clue_label.visible = false
		if ink_mesh != null:
			ink_mesh.visible = true
			ink_mesh.set_instance_shader_parameter(&"code_digits", Vector3(code))
			ink_mesh.set_instance_shader_parameter(&"uv_exposure", 0.0)

	# Purple UV SpotLight sweeping over the trunk lid.
	var uv_light := SpotLight3D.new()
	uv_light.light_color = Color(0.55, 0.16, 1.0)
	uv_light.light_energy = 0.0
	uv_light.spot_range = 3.0
	uv_light.spot_angle = 26.0
	uv_light.spot_attenuation = 1.2
	game.add_child(uv_light)

	var slot_pos: Vector3 = (bench.get("slot") as Marker3D).global_position
	var cam: Camera3D = _make_camera(game, 48.0, 200.0)
	var cam_start: Vector3 = slot_pos + Vector3(-0.78, 0.62, 0.34)
	var cam_mid: Vector3 = slot_pos + Vector3(-0.68, 0.48, 0.12)
	var cam_end: Vector3 = slot_pos + Vector3(-0.56, 0.34, 0.04)
	var look_uv: Vector3 = slot_pos + Vector3(0.02, 0.24, 0.02)
	var look_dials: Vector3 = combo_lock.global_position + Vector3(0.0, 0.02, 0.0)

	# Sort dial targets left-to-right from camera perspective for natural order.
	var dial_targets: Array[Area3D] = []
	for t_area: Area3D in combo_lock.targets:
		dial_targets.append(t_area)

	# Schedule dial clicks for code 3-1-5 during frames 82..136.
	var click_schedule: Dictionary = {
		82: 0, 88: 0, 94: 0,
		104: 1,
		112: 2, 118: 2, 124: 2, 130: 2, 136: 2,
	}

	const FRAMES: int = 165
	for i: int in range(FRAMES):
		if i < 80:
			var t: float = _smoothstep(float(i) / 79.0)
			cam.position = cam_start.lerp(cam_mid, t)
			cam.look_at(look_uv)
		else:
			var t2: float = _smoothstep(float(i - 80) / float(FRAMES - 81))
			cam.position = cam_mid.lerp(cam_end, t2)
			cam.look_at(look_uv.lerp(look_dials, minf(t2 * 1.4, 1.0)))

		# UV lamp sweep (frames 8..78)
		var uv_energy: float = 0.0
		var uv_exp: float = 0.0
		if i >= 8 and i <= 88:
			var u: float = clampf(float(i - 8) / 56.0, 0.0, 1.0)
			var sweep_z: float = lerpf(0.32, -0.18, _smoothstep(u))
			var light_pos: Vector3 = slot_pos + Vector3(-0.28, 0.72, sweep_z + 0.12)
			var light_target: Vector3 = slot_pos + Vector3(0.0, 0.25, sweep_z)
			uv_light.position = light_pos
			uv_light.look_at(light_target)
			if i < 16:
				uv_energy = float(i - 8) / 8.0
			elif i > 76:
				uv_energy = maxf(0.0, 1.0 - float(i - 76) / 12.0)
			else:
				uv_energy = 1.0
			uv_exp = clampf(float(i - 14) / 26.0, 0.0, 1.0) * uv_energy
			uv_light.light_energy = 3.8 * uv_energy
			RenderingServer.global_shader_parameter_set(&"uv_beam_pos", light_pos)
			RenderingServer.global_shader_parameter_set(&"uv_beam_dir", (light_target - light_pos).normalized())
			RenderingServer.global_shader_parameter_set(&"uv_beam_energy", uv_energy)
		else:
			uv_light.light_energy = 0.0
			RenderingServer.global_shader_parameter_set(&"uv_beam_energy", 0.0)

		if ink_mesh != null:
			ink_mesh.set_instance_shader_parameter(&"uv_exposure", uv_exp)

		# Turn dials on scheduled frames
		if click_schedule.has(i):
			var d_idx: int = int(click_schedule[i])
			if d_idx < dial_targets.size():
				combo_lock.operate(dial_targets[d_idx])

		await _step_and_save(out_dir, i)

	RenderingServer.global_shader_parameter_set(&"uv_beam_energy", 0.0)
	await _cleanup_world(game)


# ---------------------------------------------------------------------------
# SHOT 04: Unzip & Pop Open — Quirky Finds & Easter Eggs (4.5s = 135f)
# ---------------------------------------------------------------------------
func _shot04_unzip_finds() -> void:
	print("=== shot04_unzip_finds ===")
	var out_dir: String = _ensure_clip_dir("shot04_unzip_finds")
	var game: Node3D = await _load_main(true)
	await _ticks(14)

	var bench: StaticBody3D = game.get_node("Hangar/%Workbench") as StaticBody3D
	var spinner_scene: PackedScene = load("res://scenes/items/spinner_suitcase.tscn") as PackedScene
	var bag: Suitcase = spinner_scene.instantiate() as Suitcase
	game.add_child(bag)
	bench.call("place_item", bag)
	await _ticks(10)

	# Spawn curated recognizable 3D finds (including upgraded glass bottles & devices) inside the suitcase.
	var find_scene: PackedScene = load("res://scenes/items/find_item.tscn") as PackedScene
	var interior_items: Array = [
		[&"toy_duck", Vector3(-0.12, 0.06, -0.10), Vector3(0, 0.6, 0)],
		[&"travel_camera", Vector3(0.10, 0.055, -0.10), Vector3(0, -0.4, 0)],
		[&"crowbar", Vector3(0.0, 0.045, 0.02), Vector3(0, 0.25, 0)],
		[&"nuka_flask", Vector3(-0.10, 0.055, 0.12), Vector3(0, 0.4, PI * 0.5)],
		[&"lime_soda_bottle", Vector3(0.11, 0.055, 0.12), Vector3(0, -0.2, PI * 0.5)],
	]
	var spawned_finds: Array[FindItem] = []
	for spec: Array in interior_items:
		var item: FindItem = find_scene.instantiate() as FindItem
		item.item_data = FindItemRegistry.get_item_data(spec[0])
		item.freeze = true
		item.collision_layer = 0
		item.collision_mask = 0
		item.visible = false
		bag.add_child(item)
		item.position = spec[1]
		item.rotation = spec[2]
		spawned_finds.append(item)

	var opening: BaggageOpening = bag.get("opening") as BaggageOpening
	var zipper_lock: BaggageLock = opening.locks[0]
	var lid_anim: AnimationPlayer = opening.lid_animation
	var open_len: float = lid_anim.get_animation(&"Open").length

	var slot_pos: Vector3 = (bench.get("slot") as Marker3D).global_position
	var cam: Camera3D = _make_camera(game, 46.0, 200.0)
	var cam_zip_start: Vector3 = slot_pos + Vector3(-0.75, 0.42, 0.46)
	var cam_zip_end: Vector3 = slot_pos + Vector3(-0.78, 0.58, -0.18)
	var cam_hero_end: Vector3 = slot_pos + Vector3(-0.48, 0.88, 0.22)
	var look_base: Vector3 = slot_pos + Vector3(0.02, 0.12, 0.0)

	const FRAMES: int = 135
	for i: int in range(FRAMES):
		if i <= 54:
			var zp: float = _smoothstep(float(i) / 54.0)
			zipper_lock.call("_set_zipper_progress", zp)
			cam.position = cam_zip_start.lerp(cam_zip_end, zp)
			cam.look_at(look_base)
			if i == 54:
				zipper_lock.force_release()
				for f: FindItem in spawned_finds:
					f.visible = true
		elif i <= 94:
			var op: float = _smoothstep(float(i - 54) / 40.0)
			lid_anim.assigned_animation = &"Open"
			lid_anim.seek(open_len * op, true)
			cam.position = cam_zip_end.lerp(cam_hero_end, op)
			cam.look_at(look_base + Vector3(0.0, 0.02 * op, 0.0))
		else:
			var t3: float = _smoothstep(float(i - 94) / float(FRAMES - 95))
			var orbit_pos: Vector3 = cam_hero_end.lerp(slot_pos + Vector3(-0.36, 0.90, -0.24), t3)
			cam.position = orbit_pos
			cam.look_at(look_base + Vector3(0.02, 0.02, 0.0))

		await _step_and_save(out_dir, i)

	await _cleanup_world(game)


# ---------------------------------------------------------------------------
# SHOT 05: Security Directives, WANTED Board & Contraband Chute (4.0s = 120f)
# ---------------------------------------------------------------------------
func _shot05_contraband() -> void:
	print("=== shot05_contraband ===")
	var out_dir: String = _ensure_clip_dir("shot05_contraband")
	var game: Node3D = await _load_main(true)
	await _ticks(14)

	# Stage iconic finds on the workbench mat beside the upgraded PBR sorting tubes,
	# and vacuum one legal item into the Green Tube + one contraband item into the Red Tube live on camera.
	var bench: StaticBody3D = game.get_node("Hangar/%Workbench") as StaticBody3D
	var red_tube: SortingTube = bench.call("get_red_sorting_tube") as SortingTube if bench.has_method("get_red_sorting_tube") else null
	var green_tube: SortingTube = null
	for node: Node in get_nodes_in_group(&"sorting_tube"):
		var t_node: SortingTube = node as SortingTube
		if t_node != null and t_node != red_tube and t_node.mode == SortingTube.TubeMode.PERMITTED and bench.is_ancestor_of(t_node):
			green_tube = t_node
			break

	var find_scene: PackedScene = load("res://scenes/items/find_item.tscn") as PackedScene
	var directives: DirectiveEconomy = root.get_node("Directives") as DirectiveEconomy
	var banned_id: StringName = &"wristwatch"
	if directives != null:
		var board_entries: Array[ContrabandEntry] = directives.get_board_entries(1)
		if not board_entries.is_empty():
			banned_id = board_entries[0].item_id
	var legal_id: StringName = &"travel_mug" if (directives == null or not directives.is_item_prohibited(&"travel_mug")) else &"folded_scarf"

	var staged_specs: Array = [
		[&"toy_duck", Vector3(2.50, 0.96, 0.42), Vector3(0, -1.2, 0)],
		[banned_id, Vector3(2.58, 0.95, 0.62), Vector3(0, -0.7, 0)],
		[legal_id, Vector3(2.52, 0.96, 0.82), Vector3(0, -1.5, 0)],
	]
	var staged_items: Array[FindItem] = []
	for spec: Array in staged_specs:
		var item: FindItem = find_scene.instantiate() as FindItem
		item.item_data = FindItemRegistry.get_item_data(spec[0])
		item.freeze = true
		game.add_child(item)
		item.global_position = spec[1]
		item.rotation = spec[2]
		staged_items.append(item)
	await _ticks(6)

	var cam: Camera3D = _make_camera(game, 52.0, 200.0)
	var cam_start := Vector3(1.85, 1.62, 1.85)
	var cam_end := Vector3(1.25, 1.48, 0.55)
	var look_start := Vector3(3.85, 1.55, 1.75)
	var look_end := Vector3(2.80, 1.04, 0.48)

	const FRAMES: int = 120
	for i: int in range(FRAMES):
		if i == 54 and green_tube != null and is_instance_valid(staged_items[2]):
			staged_items[2].global_position = green_tube.get_intake_target().global_position + Vector3(0.0, 0.08, 0.0)
			green_tube.suck_item(staged_items[2])
		elif i == 78 and red_tube != null and is_instance_valid(staged_items[1]):
			staged_items[1].global_position = red_tube.get_intake_target().global_position + Vector3(0.0, 0.08, 0.0)
			red_tube.suck_item(staged_items[1])
		var t: float = _smoothstep(float(i) / float(FRAMES - 1))
		cam.position = cam_start.lerp(cam_end, t)
		cam.look_at(look_start.lerp(look_end, t))
		await _step_and_save(out_dir, i)

	await _cleanup_world(game)


# ---------------------------------------------------------------------------
# SHOT 06: Paper Dossier Tech Tree & Live Installations (3.5s = 105f)
# ---------------------------------------------------------------------------
func _shot06_tech_tree() -> void:
	print("=== shot06_tech_tree ===")
	var out_dir: String = _ensure_clip_dir("shot06_tech_tree")
	var game: Node3D = await _load_main(false)
	await _ticks(10)

	var landing: Node = game.get_node_or_null("LandingSequence")
	if landing != null:
		landing.emit_signal("sequence_finished")
	var directives: Node = root.get_node("Directives")
	directives.set("balance", 50000)
	directives.call("set_equipment_available", true)
	for disc_id: StringName in [&"toy_duck", &"travel_camera", &"alarm_clock", &"nuka_flask", &"crowbar", &"companion_cube", &"pip_wrist", &"anomaly_detector"]:
		directives.call("record_item_discovered", disc_id)
	await _ticks(6)

	var hud: CanvasLayer = game.find_child("HUD", true, false) as CanvasLayer
	hud.call("open_tech_tree")
	await _ticks(15)
	var overlay: TechTreeOverlay = hud.get_node_or_null("%TechTreeOverlay") as TechTreeOverlay

	var purchases: Dictionary = {
		12: &"turtle",
		22: &"conveyor",
		32: &"scanner",
		42: &"flipper",
		52: &"opener",
		62: &"confiscator",
	}

	const FRAMES: int = 105
	for i: int in range(FRAMES):
		if purchases.has(i):
			directives.call("purchase_equipment", purchases[i])
		elif i == 74 and overlay != null:
			overlay.call("_switch_tab", &"bestiary", true)
			overlay.call("_on_bestiary_selected", &"travel_camera")
		await _step_and_save(out_dir, i)

	await _cleanup_world(game)


# ---------------------------------------------------------------------------
# SHOT 07: Autonomous Baggage Turtle Hauling Cargo (4.5s = 135f)
# ---------------------------------------------------------------------------
func _shot07_turtle() -> void:
	print("=== shot07_turtle ===")
	var out_dir: String = _ensure_clip_dir("shot07_turtle")
	var game: Node3D = await _load_main(true)
	await _ticks(8)

	var landing: Node = game.get_node_or_null("LandingSequence")
	if landing != null:
		landing.emit_signal("sequence_finished")
	var directives: Node = root.get_node("Directives")
	directives.set("balance", 50000)
	directives.call("set_equipment_available", true)
	directives.call("purchase_equipment", &"turtle_capacity_3")
	directives.call("purchase_equipment", &"turtle_speed_3")
	directives.call("purchase_equipment", &"turtle")

	var carrier: BaggageTurtle = game.get_node("SortingOperation/BaggageTurtle") as BaggageTurtle

	# Wait until the Turtle leaves its charging dock, loads cargo, and rolls into the open hangar aisle.
	for _w: int in range(420):
		await physics_frame
		await process_frame
		if carrier.cargo.size() > 0 and carrier.global_position.z < 4.35:
			break

	var cam: Camera3D = _make_camera(game, 56.0, 250.0)
	var smooth_target: Vector3 = carrier.global_position + Vector3(0.0, 0.42, 0.0)
	var aisle_start := Vector3(0.65, 1.18, 1.35)
	var aisle_end := Vector3(-0.25, 1.12, 2.55)

	const FRAMES: int = 135
	for i: int in range(FRAMES):
		var t: float = _smoothstep(float(i) / float(FRAMES - 1))
		var target_pos: Vector3 = carrier.global_position + Vector3(0.0, 0.42, 0.0)
		smooth_target = smooth_target.lerp(target_pos, 0.14)
		cam.position = aisle_start.lerp(aisle_end, t)
		cam.look_at(smooth_target)
		await _step_and_save(out_dir, i)

	await _cleanup_world(game)


# ---------------------------------------------------------------------------
# SHOT 08: Full Modular Automation Factory in Motion (6.5s = 195f)
# ---------------------------------------------------------------------------
func _shot08_factory() -> void:
	print("=== shot08_factory ===")
	var out_dir: String = _ensure_clip_dir("shot08_factory")
	var game: Node3D = await _load_main(true)
	await _ticks(8)

	var landing: Node = game.get_node_or_null("LandingSequence")
	if landing != null:
		landing.emit_signal("sequence_finished")
	var aircraft: An225Mriya = game.get_node_or_null("Aircraft") as An225Mriya
	if aircraft != null:
		aircraft.reveal()
		aircraft.open_ramp()

	var directives: Node = root.get_node("Directives")
	directives.set("balance", 50000)
	directives.call("set_equipment_available", true)
	for id: StringName in [
		&"conveyor", &"fast_motor", &"scanner", &"flipper",
		&"opener", &"laser_cutter", &"hydraulic_cutters", &"confiscator",
		&"chute", &"vacuum", &"tape_player", &"cassette_set", &"coffee_maker", &"desk_fan"
	]:
		directives.call("purchase_equipment", id)
	await _ticks(12)

	var conveyor: Node = get_first_node_in_group(&"sorting_conveyor")
	var starter_bag: RigidBody3D = game.get_node_or_null("Baggage/StarterCase") as RigidBody3D
	if conveyor != null and starter_bag != null:
		conveyor.call("place_item", starter_bag)

	var cam: Camera3D = _make_camera(game, 62.0, 500.0)
	var wide_start := Vector3(1.15, 2.02, 3.65)
	var wide_end := Vector3(0.45, 1.72, 0.85)
	var wide_look_start := Vector3(-2.10, 1.05, -0.85)
	var wide_look_end := Vector3(-1.85, 1.05, -1.65)

	var press_start := Vector3(0.55, 1.68, -0.35)
	var press_end := Vector3(0.32, 1.48, -1.08)
	var press_look := Vector3(-1.22, 1.02, -1.91)

	const FRAMES: int = 195
	for i: int in range(FRAMES):
		if i == 42 and conveyor != null:
			_feed_contraband_bag(game, conveyor, &"wristwatch")
		elif i == 96 and conveyor != null:
			_feed_contraband_bag(game, conveyor, &"toy_duck")
		elif i == 144 and conveyor != null:
			_feed_contraband_bag(game, conveyor, &"moon_lamp")

		if i < 105:
			var t: float = _smoothstep(float(i) / 104.0)
			cam.fov = 62.0
			cam.position = wide_start.lerp(wide_end, t)
			cam.look_at(wide_look_start.lerp(wide_look_end, t))
		else:
			var t2: float = _smoothstep(float(i - 105) / float(FRAMES - 106))
			cam.fov = 54.0
			cam.position = press_start.lerp(press_end, t2)
			cam.look_at(press_look)

		await _step_and_save(out_dir, i)

	await _cleanup_world(game)


# ---------------------------------------------------------------------------
# SHOT 09: Archive Lift Descent + Collectible Display Shelf (5.0s = 150f)
# ---------------------------------------------------------------------------
func _shot09_archive_and_shelf() -> void:
	print("=== shot09_archive_and_shelf ===")
	var out_dir: String = _ensure_clip_dir("shot09_archive_and_shelf")
	var game: Node3D = await _load_main(true)
	await _ticks(10)

	var hangar: Node3D = game.get_node("Hangar") as Node3D
	var lift: ArchiveLiftSystem = hangar.get_node("Equipment/ArchiveLiftSystem") as ArchiveLiftSystem
	var button: RedButton = hangar.get_node("Equipment/RedButton") as RedButton

	# Spawn 2 colorful cases inside the Archive Cage.
	var metal_scene: PackedScene = load("res://scenes/items/metal_case.tscn") as PackedScene
	var spinner_scene: PackedScene = load("res://scenes/items/spinner_suitcase.tscn") as PackedScene
	var bag_a: RigidBody3D = metal_scene.instantiate() as RigidBody3D
	var bag_b: RigidBody3D = spinner_scene.instantiate() as RigidBody3D
	hangar.add_child(bag_a)
	hangar.add_child(bag_b)
	bag_a.global_position = lift.archive_cage.global_position + Vector3(-0.32, 0.35, 0.0)
	bag_b.global_position = lift.archive_cage.global_position + Vector3(0.32, 0.35, 0.05)
	await _ticks(25)

	# Populate DisplayShelf with 9 iconic finds & Easter eggs for Part B.
	var shelf: Node3D = hangar.get_node("Equipment/DisplayShelf") as Node3D
	var find_scene: PackedScene = load("res://scenes/items/find_item.tscn") as PackedScene
	var trophy_ids: Array[StringName] = [
		&"crowbar", &"companion_cube", &"nuka_flask",
		&"pip_wrist", &"travel_camera", &"anomaly_detector",
		&"retro_cartridge", &"toy_duck", &"moon_lamp",
	]
	for item_id: StringName in trophy_ids:
		var item: FindItem = find_scene.instantiate() as FindItem
		item.item_data = FindItemRegistry.get_item_data(item_id)
		hangar.add_child(item)
		var trans: Transform3D = shelf.call("get_placement_for", item, shelf.global_position)
		shelf.call("place_item", item, trans)

	# Trigger lift cycle and wait briefly for hatch leaves to begin parting.
	button.toggle_door()
	await _ticks(22)

	var cam: Camera3D = _make_camera(game, 58.0, 250.0)
	var lift_cam_start := Vector3(-0.75, 2.20, -2.45)
	var lift_cam_end := Vector3(-1.35, 1.55, -3.15)
	var lift_look_start := Vector3(-2.50, 0.45, -4.75)
	var lift_look_end := Vector3(-2.50, -1.65, -4.75)

	var shelf_cam_start := Vector3(0.38, 1.38, -3.88)
	var shelf_cam_end := Vector3(2.22, 1.12, -3.88)
	var shelf_look := Vector3(1.35, 1.15, -5.48)

	const PART_A: int = 84
	const TOTAL: int = 150
	for i: int in range(TOTAL):
		if i < PART_A:
			var t: float = _smoothstep(float(i) / float(PART_A - 1))
			cam.fov = 58.0
			cam.position = lift_cam_start.lerp(lift_cam_end, t)
			cam.look_at(lift_look_start.lerp(lift_look_end, t))
		else:
			var t2: float = _smoothstep(float(i - PART_A) / float(TOTAL - PART_A - 1))
			cam.fov = 48.0
			cam.position = shelf_cam_start.lerp(shelf_cam_end, t2)
			cam.look_at(shelf_look)

		await _step_and_save(out_dir, i)

	await _cleanup_world(game)


# ---------------------------------------------------------------------------
# SHOT 10: Iconic 3D Vortex Finale (6.0s = 180f)
# ---------------------------------------------------------------------------
func _shot10_vortex_outro() -> void:
	print("=== shot10_vortex_outro ===")
	var out_dir: String = _ensure_clip_dir("shot10_vortex_outro")
	var menu_scene: PackedScene = load("res://scenes/ui/main_menu.tscn") as PackedScene
	var menu: Node3D = menu_scene.instantiate() as Node3D
	root.add_child(menu)
	current_scene = menu
	await _ticks(38)

	# Hide buttons/title UI so only the swirling 3D vortex + floating items remain.
	var front_menu: Control = menu.get_node_or_null("%FrontMenu") as Control
	if front_menu != null:
		front_menu.visible = false

	const FRAMES: int = 180
	for i: int in range(FRAMES):
		await _step_and_save(out_dir, i)

	menu.queue_free()
	await _ticks(4)


# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------
func _load_main(hide_hud: bool) -> Node3D:
	var main_scene: PackedScene = load("res://scenes/world/main.tscn") as PackedScene
	var game: Node3D = main_scene.instantiate() as Node3D
	root.add_child(game)
	current_scene = game
	await _ticks(8)
	var tutorial: CanvasLayer = game.get_node_or_null("%TutorialCoordinator") as CanvasLayer
	if tutorial != null:
		tutorial.visible = false
		tutorial.set_process(false)
		tutorial.set_process_input(false)
	if hide_hud:
		var hud: CanvasLayer = game.find_child("HUD", true, false) as CanvasLayer
		if hud != null:
			hud.visible = false
	return game


func _make_camera(parent_node: Node, fov: float, far_dist: float) -> Camera3D:
	var cam := Camera3D.new()
	cam.fov = fov
	cam.far = far_dist
	parent_node.add_child(cam)
	cam.make_current()
	return cam


func _feed_contraband_bag(game: Node3D, conveyor: Node, item_id: StringName) -> void:
	var bag_scene: PackedScene = load("res://scenes/items/spinner_suitcase.tscn") as PackedScene
	if bag_scene == null:
		return
	var bag: Suitcase = bag_scene.instantiate() as Suitcase
	bag.contents_data = BaggageContentsData.new()
	bag.contents_data.is_generated = true
	bag.contents_data.awaiting_first_open = true
	bag.contents_data.add_or_update_record(item_id, Transform3D.IDENTITY)
	game.add_child(bag)
	conveyor.call("place_item", bag)


func _find_node_of_class(node: Node, target_class: String) -> Node:
	if node.get_script() != null:
		var scr: Script = node.get_script() as Script
		if scr.get_global_name() == target_class:
			return node
	for child: Node in node.get_children():
		var found: Node = _find_node_of_class(child, target_class)
		if found != null:
			return found
	return null


func _ensure_clip_dir(clip_name: String) -> String:
	var res_path: String = FRAMES_ROOT + "/" + clip_name
	var abs_path: String = ProjectSettings.globalize_path(res_path)
	DirAccess.make_dir_recursive_absolute(abs_path)
	return res_path


func _step_and_save(dir_res_path: String, index: int) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	if not _logged_res:
		_logged_res = true
		print("CAPTURE_RES: %dx%d" % [img.get_width(), img.get_height()])
	img.save_jpg("%s/frame_%04d.jpg" % [dir_res_path, index], JPG_QUALITY)


func _ticks(count: int) -> void:
	for _i: int in range(count):
		await physics_frame
		await process_frame


func _cleanup_world(game: Node3D) -> void:
	game.queue_free()
	await _ticks(4)


func _smoothstep(t: float) -> float:
	var x: float = clampf(t, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)
