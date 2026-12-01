extends SceneTree


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var main_scene: PackedScene = load("res://scenes/world/main.tscn") as PackedScene
	var game: Node3D = main_scene.instantiate() as Node3D
	root.add_child(game)
	current_scene = game
	await _frames(4)

	var landing: Node = game.get_node_or_null("LandingSequence")
	if landing != null:
		landing.emit_signal("sequence_finished")
	await _frames(3)

	var directives: Node = root.get_node("Directives")
	directives.set("balance", 50000)
	directives.call("set_equipment_available", true)

	root.size = Vector2i(1440, 810)

	var cam := Camera3D.new()
	cam.fov = 62.0
	game.add_child(cam)
	cam.make_current()

	# 1. Baseline: no upgrades purchased yet
	await _shot(cam, "eq_01_baseline_bench", Vector3(0.4, 1.85, 1.3), Vector3(2.8, 0.85, 0.0))
	await _shot(cam, "eq_02_baseline_archive", Vector3(-0.3, 1.9, -1.6), Vector3(-2.5, 0.9, -4.5))

	# 2. Buy Conveyor + FastMotor + Analyzer + Flipper + Turtle + Amenities
	for id: StringName in [&"conveyor", &"fast_motor", &"scanner", &"flipper", &"turtle", &"tape_player", &"cassette_pack", &"coffee_maker", &"desk_fan"]:
		directives.call("purchase_equipment", id)
	await _frames(5)

	await _shot(cam, "eq_07_turtle_charging", Vector3(0.8, 1.45, 3.6), Vector3(2.55, 0.35, 4.78))
	directives.call("purchase_equipment", &"vacuum")
	await _frames(4)

	await _shot(cam, "eq_03_conveyor_overview", Vector3(0.9, 2.5, 3.3), Vector3(-1.8, 0.8, -0.8))
	await _shot(cam, "eq_04_conveyor_vacuum_outlet", Vector3(0.3, 1.45, 2.9), Vector3(-1.65, 0.85, 1.4))
	await _shot(cam, "eq_05_conveyor_analyzer_flipper", Vector3(0.3, 1.65, -0.3), Vector3(-2.0, 0.85, -1.2))
	await _shot(cam, "eq_06_conveyor_to_archive_merge", Vector3(0.2, 2.1, -1.3), Vector3(-2.4, 0.8, -4.1))
	await _shot(cam, "eq_08_terminal_amenities", Vector3(1.8, 1.5, 1.8), Vector3(3.4, 0.9, 1.5))

	# 3. Buy Bench Opener + Attachments + Confiscator + Chute (inline layout!)
	for id: StringName in [&"opener", &"laser_cutter", &"hydraulic_cutters", &"confiscator", &"chute"]:
		directives.call("purchase_equipment", id)
	await _frames(5)

	await _shot(cam, "eq_09_all_full_hall", Vector3(0.8, 3.1, 4.2), Vector3(-0.5, 0.7, -1.5))
	await _shot(cam, "eq_10_workbench_inline_full", Vector3(0.3, 1.9, 1.35), Vector3(2.65, 0.95, -0.35))
	await _shot(cam, "eq_11_workbench_left_side", Vector3(0.8, 1.6, -2.5), Vector3(2.4, 0.95, -0.4))
	await _shot(cam, "eq_12_inline_opener_cradle", Vector3(0.25, 1.55, -0.55), Vector3(1.85, 0.85, -1.24))
	await _shot(cam, "eq_13_confiscator_tubes", Vector3(1.5, 1.55, 0.35), Vector3(2.9, 0.95, 0.75))
	await _shot(cam, "eq_14_chute_to_archive", Vector3(0.6, 2.1, -0.3), Vector3(0.0, 0.7, -3.5))
	await _shot(cam, "eq_22_ymerge_closeup", Vector3(-0.35, 1.75, -1.55), Vector3(-1.85, 0.78, -3.25))
	await _shot(cam, "eq_15_ground_vacuum_outside", Vector3(38.0, 2.2, 7.5), Vector3(42.3, 0.6, 4.55))

	# 4. Also inspect manual opener (turn off flipper or check opener alone)
	# We can move Opener to manual pose or check without flipper by reloading or inspecting
	print("EQUIPMENT AUDIT SCREENSHOTS COMPLETE")
	game.queue_free()
	await _frames(2)
	quit()


func _shot(cam: Camera3D, name: String, pos: Vector3, target: Vector3) -> void:
	cam.position = pos
	cam.look_at(target)
	await _frames(4)
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	img.save_png("res://_DevTest/screenshots/" + name + ".png")
	print("SAVED: " + name)


func _frames(count: int) -> void:
	for _i: int in range(count):
		await process_frame
