extends SceneTree

## Visual verification script: captures screenshots of Ending 2 (Stowaway Flight) and Ending 1 (Manifest Cleared Report).

const OUT_DIR: String = "res://_DevTest/screenshots"


func _init() -> void:
	call_deferred(&"_run")


func _run() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))

	# 1. Capture Ending 2: Stowaway Flight among volumetric clouds (2 timestamps to verify motion & strobes)
	var flight_scene: PackedScene = load("res://scenes/endings/stowaway_flight_ending.tscn") as PackedScene
	var flight_inst: Node = flight_scene.instantiate()
	root.add_child(flight_inst)
	await create_timer(4.4).timeout
	await RenderingServer.frame_post_draw
	var img2: Image = root.get_viewport().get_texture().get_image()
	img2.save_png(ProjectSettings.globalize_path(OUT_DIR + "/ending2_stowaway_flight.png"))
	print("[SHOT] Saved ending2_stowaway_flight.png")
	await create_timer(1.5).timeout
	await RenderingServer.frame_post_draw
	var img2b: Image = root.get_viewport().get_texture().get_image()
	img2b.save_png(ProjectSettings.globalize_path(OUT_DIR + "/ending2_stowaway_flight_t2.png"))
	print("[SHOT] Saved ending2_stowaway_flight_t2.png")
	flight_inst.queue_free()
	await create_timer(0.2).timeout

	# 2. Capture Ending 1 directly from its standalone scene (F6-runnable!)
	var ending1_scene: PackedScene = load("res://scenes/endings/manifest_cleared_ending.tscn") as PackedScene
	var ending1_inst: ManifestClearedEnding = ending1_scene.instantiate() as ManifestClearedEnding
	ending1_inst.takeoff_preview_duration = 2.0
	root.add_child(ending1_inst)

	await create_timer(1.5).timeout
	await RenderingServer.frame_post_draw
	var img1a: Image = root.get_viewport().get_texture().get_image()
	img1a.save_png(ProjectSettings.globalize_path(OUT_DIR + "/ending1_apron_takeoff.png"))
	print("[SHOT] Saved ending1_apron_takeoff.png")

	await create_timer(1.5).timeout
	await RenderingServer.frame_post_draw
	var img1b: Image = root.get_viewport().get_texture().get_image()
	img1b.save_png(ProjectSettings.globalize_path(OUT_DIR + "/ending1_manifest_report.png"))
	print("[SHOT] Saved ending1_manifest_report.png")

	ending1_inst.queue_free()
	await process_frame
	quit(0)
