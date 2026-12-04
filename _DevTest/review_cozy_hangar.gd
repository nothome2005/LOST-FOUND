extends SceneTree

## Visual audit of the cozy hangar both before and after installing all 23 upgrades.
func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var main_scene: PackedScene = load("res://scenes/world/main.tscn") as PackedScene
	var game: Node3D = main_scene.instantiate() as Node3D
	root.add_child(game)
	current_scene = game
	await _settle(12)

	var landing: Node = game.get_node_or_null("LandingSequence")
	if landing != null:
		landing.emit_signal("sequence_finished")
	await _settle(10)

	root.size = Vector2i(1440, 810)

	var cam := Camera3D.new()
	cam.fov = 66.0
	game.add_child(cam)
	cam.make_current()

	# 1. Baseline cozy overview (no upgrades installed)
	await _shot(cam, "cozy_01_baseline_overview", Vector3(0.0, 1.55, 4.65), Vector3(0.0, 1.35, -4.5))

	# 2. Install Manual Opener + Confiscator + Amenities first to inspect manual workbench setup
	var directives: Node = root.get_node("Directives")
	directives.set("balance", 50000)
	directives.call("set_equipment_available", true)
	for id: StringName in [&"opener", &"laser_cutter", &"hydraulic_cutters", &"confiscator", &"tape_player", &"cassette_set", &"coffee_maker", &"desk_fan"]:
		directives.call("purchase_equipment", id)
	await _settle(8)

	await _shot(cam, "cozy_04_workbench_manual_opener", Vector3(0.55, 1.85, 1.35), Vector3(2.75, 0.95, 0.0))
	await _shot(cam, "cozy_05_terminal_with_amenities", Vector3(1.15, 1.55, 3.25), Vector3(3.45, 1.05, 2.05))

	# 3. Install Baggage Turtle first to inspect dedicated Front-Right Charging Bay
	directives.call("purchase_equipment", &"turtle")
	await _settle(8)
	await _shot(cam, "cozy_07_front_archive_shelf", Vector3(0.85, 1.55, 2.55), Vector3(2.45, 1.05, 5.45))

	# 4. Install remaining upgrades (Full conveyor + inline C-frame press + chute + overhead bridge + vacuum)
	for id: StringName in [&"conveyor", &"fast_motor", &"scanner", &"flipper", &"chute", &"turtle_capacity_2", &"turtle_capacity_3", &"turtle_speed_2", &"turtle_speed_3", &"vacuum"]:
		directives.call("purchase_equipment", id)
	await _settle(10)
	# Also make ManualReviewQueue visible so we can inspect its desk design & placement
	var rev_q: Node3D = game.get_node_or_null("SortingOperation/ManualReviewQueue") as Node3D
	if rev_q != null:
		rev_q.visible = true
	await _settle(4)

	await _shot(cam, "cozy_02_full_upgrades_overview", Vector3(0.35, 1.65, 4.65), Vector3(-0.35, 1.35, -4.5))
	await _shot(cam, "cozy_06_archive_floor_no_hatch", Vector3(0.45, 1.55, -2.25), Vector3(-2.25, 0.65, -4.55))
	await _shot(cam, "cozy_08_left_auto_workbench", Vector3(1.15, 1.75, -0.35), Vector3(-1.35, 0.95, -2.15))
	await _shot(cam, "cozy_09_right_workbench_clean", Vector3(0.15, 1.75, 0.95), Vector3(2.65, 1.05, -1.55))

	# 5. Open Tab Tech Tree Overlay for visual audit of reordered columns & connectors
	var tech_tree: Control = game.find_child("TechTreeOverlay", true, false) as Control
	if tech_tree != null:
		tech_tree.call("open")
		await _settle(20)
		await RenderingServer.frame_post_draw
		var img_tt: Image = root.get_texture().get_image()
		img_tt.save_png("res://_DevTest/screenshots/cozy_10_tech_tree_tab.png")
		print("SAVED: cozy_10_tech_tree_tab")

	print("COZY HANGAR SCREENSHOTS COMPLETE")
	game.queue_free()
	await _settle(3)
	quit()


func _shot(cam: Camera3D, shot_name: String, pos: Vector3, target: Vector3) -> void:
	cam.position = pos
	cam.look_at(target)
	await _settle(8)
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	img.save_png("res://_DevTest/screenshots/" + shot_name + ".png")
	print("SAVED: " + shot_name)


func _settle(count: int) -> void:
	for _i: int in range(count):
		await physics_frame
		await process_frame
