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

	# A. Conveyor alone (with IntakeTray at end)
	directives.call("purchase_equipment", &"conveyor")
	await _frames(4)
	await _shot(cam, "eq_16_conveyor_alone", Vector3(0.4, 1.85, 0.5), Vector3(-1.6, 0.65, -1.8))

	# B. Bench Opener (MANUAL on workbench) + Laser + Hydraulic + Confiscator + Chute + CoffeeMaker (NO flipper!)
	for id: StringName in [&"opener", &"laser_cutter", &"hydraulic_cutters", &"confiscator", &"chute", &"coffee_maker"]:
		directives.call("purchase_equipment", id)
	await _frames(5)
	await _shot(cam, "eq_17_manual_bench_opener_chute", Vector3(0.3, 1.9, 1.35), Vector3(2.65, 0.95, -0.35))
	await _shot(cam, "eq_18_manual_opener_closeup", Vector3(1.2, 1.65, 0.65), Vector3(2.77, 1.25, -0.16))
	await _shot(cam, "eq_19_chute_and_receiver_no_flipper", Vector3(0.4, 2.0, -0.6), Vector3(-0.2, 0.65, -3.2))

	# B2. ManualReviewQueue close-up
	var queue: Node3D = game.get_node("SortingOperation/ManualReviewQueue")
	queue.visible = true
	await _shot(cam, "eq_21_manual_review_rack", Vector3(1.25, 1.55, -2.55), Vector3(2.63, 0.75, -2.25))

	# C. Ground vacuum close-up (clear sky/no fog for clear visual inspection)
	directives.call("purchase_equipment", &"turtle")
	directives.call("purchase_equipment", &"vacuum")
	await _frames(4)
	var world_env: WorldEnvironment = game.get_node_or_null("Hangar/WorldEnvironment") as WorldEnvironment
	if world_env != null and world_env.environment != null:
		world_env.environment.fog_enabled = false
		world_env.environment.volumetric_fog_enabled = false
	var vac: Node3D = game.get_node("SortingOperation/Vacuum")
	await _shot(cam, "eq_20_ground_vacuum_close", vac.global_position + Vector3(-2.6, 1.3, -1.8), vac.global_position + Vector3(0.4, 0.35, 0.0))

	print("EXTRA EQUIPMENT AUDIT COMPLETE")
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
