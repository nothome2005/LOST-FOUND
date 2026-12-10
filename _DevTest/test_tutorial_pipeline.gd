extends SceneTree

var _failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var visual_check: bool = OS.get_cmdline_user_args().has("--capture-notebook")
	if visual_check:
		root.mode = Window.MODE_WINDOWED
	root.size = Vector2i(1280, 800)
	var main_scene: PackedScene = load("res://scenes/world/main.tscn")
	await _check_arrival_intro(main_scene, visual_check)
	var main: Node = main_scene.instantiate()
	var notebook: TutorialNotebook = main.get_node("TutorialCoordinator/TutorialNotebook")
	notebook.always_restart_tutorial = false
	root.add_child(main)
	current_scene = main
	main.get_node("Player/%Interaction").set_physics_process(false)
	var resume_visual_check: Callable = func() -> void:
		if paused:
			main.set_paused(false)
	if visual_check:
		process_frame.connect(resume_visual_check)
	await process_frame
	var director: Node = main.get_node_or_null("TutorialCoordinator")
	_check(director != null, "The hangar runs the tutorial coordinator")
	var pages_path: String = "res://resources/ui/tutorial_pages_en.tres"
	_check(ResourceLoader.exists(pages_path), "The hangar has an English field manual")
	if director != null and ResourceLoader.exists(pages_path):
		var manual: TutorialNotebookData = load(pages_path) as TutorialNotebookData
		_check(manual.pages.size() == 8, "The manual contains eight steps")
		var settings: GameSettings = root.get_node("Settings")
		var economy: DirectiveEconomy = root.get_node("Directives")
		var old_seen: Array[StringName] = settings.seen_tutorial_steps.duplicate()
		var old_enabled: bool = settings.show_tutorial_hints
		var old_secrets: bool = settings.secrets_enabled
		settings.secrets_enabled = false
		settings.seen_tutorial_steps.clear()
		settings.set_show_tutorial_hints(true)
		_check(not economy.equipment_available, "First shift starts with the Dossier shop locked")
		economy.balance = 200
		var dossier: TechTreeOverlay = main.get_node("HUD/%TechTreeOverlay")
		dossier._on_node_selected(&"seal_cutters")
		var order_button: Button = dossier.get_node("%BuyButton")
		_check(order_button.disabled, "The Dossier visibly locks the order control before arrival")
		_check(not economy.purchase_equipment(&"seal_cutters") and economy.balance == 200,
			"The Dossier cannot accept an order before arrival")
		director.get_node("StartupTimer").timeout.emit()
		_check(notebook.visible, "The startup timer shows the first card")
		_check(notebook.get_node("%InstructionsRichText").text.contains("Security Board"),
			"The first card explains the board before any bag is opened")
		var starter_case: PileBag = main.get_node("Baggage/StarterCase")
		var decoy_bag: PileBag = main.get_node("Baggage/PinkBag")
		main.get_node("Player/%Interaction").item_picked_up.emit(decoy_bag)
		_check(director.get("_guided_case") == starter_case,
			"Picking up a different bag does not redirect the introductory waypoint")
		if visual_check:
			await _check_waypoint_motion(main, starter_case)
		_check(not notebook.get_node("%NextPageButton").is_visible_in_tree(), "A popup has no page-turn button")
		main.get_node("LandingSequence").sequence_finished.emit()
		_check(economy.equipment_available, "Arrival unlocks the Dossier shop")
		_check(not order_button.disabled, "The affordable order becomes available after arrival")
		_check(notebook.get_node("%StepTitleLabel").text == "BAGGAGE INSPECTION", "Arrival queues its own card")
		_press_key(KEY_ENTER)
		_check(notebook.get_node("%StepTitleLabel").text == "DOSSIER & SHOP", "Enter dismisses the first card and advances the queue")
		var hud: CanvasLayer = main.get_node("HUD")
		hud.open_tech_tree()
		_check(not notebook.visible, "Opening the Dossier dismisses its tutorial")
		_check(is_instance_valid(dossier.get_tutorial_product_target(&"seal_cutters")),
			"The Dossier can point the player to the exact tool or its tab")
		hud.close_tech_tree()
		await dossier.closed
		director.discover(&"inspection_basics")
		_check(not notebook.visible, "Repeated encounters do not show a popup")
		var bench: StaticBody3D = main.get_node("Hangar/%Workbench")
		var starter: RigidBody3D = main.get_node("Baggage/StarterCase")
		_check(bench.place_item(starter), "The production bench accepts the starter case")
		var docked_case: Suitcase = bench.get("item") as Suitcase
		_check(docked_case.is_in_group(&"tutorial_starter") and docked_case.bag_color.is_equal_approx(Color(0.16, 0.39, 0.56)),
			"The fixed blue starter suitcase keeps its identity and color after docking")
		main.get_node("Player/%Interaction").baggage_docked_on_workbench.emit(docked_case)
		_check(is_instance_valid(director.get_node("BenchHints").get_starter_zipper()),
			"The inspection hint targets the actual zipper slider")
		docked_case.opening.auto_open(0.08, true)
		await docked_case.opening.opened
		_check(not notebook.visible, "The lid cracking open does not skip the opening action")
		while docked_case.opening.get_lid_progress() < 0.45:
			await docked_case.opening.lid_progress_changed
		_check(notebook.get_node("%StepTitleLabel").text == "SORTING & CONTRABAND", "An opened lid introduces sorting")
		var matching_find: FindItem = director.get_node("BenchHints").get_board_match() as FindItem
		_check(is_instance_valid(matching_find) and economy.is_item_prohibited(matching_find.item_id),
			"The board match highlights the real find inside the open case")
		var green_tube: SortingTube = bench.get_node("GreenSortingTube")
		var red_tube: SortingTube = bench.get_node("RedSortingTube")
		var compartment: BaggageCompartment = docked_case.get_compartment()
		_check(compartment.live_items.size() == 3 and compartment.live_items.has(&"wristwatch"),
			"The starter contains the board-listed item and two more finds")
		green_tube.item_sorted.emit(&"travel_mug", false)
		_check(notebook.visible, "An incorrect sort keeps the current tutorial visible")
		_check(hud.get_node("%SpeechLabel").text.contains("Use the red tube"),
			"An item rejected by the green tube explains the red route")
		for item: FindItem in compartment.live_items.values():
			var removed_pose: Transform3D = item.global_transform
			removed_pose.origin += Vector3.BACK * 3.0
			compartment.put_item_outside(item, main, removed_pose)
		_check(not director.get("_encountered").has(&"archive_lift"),
			"An empty case alone does not advance to the lift tutorial")
		red_tube.item_sorted.emit(&"wristwatch", true)
		_check(notebook.get_node("%StepTitleLabel").text == "SORTING & CONTRABAND", "A red sort alone does not complete practice")
		green_tube.item_sorted.emit(&"travel_mug", true)
		_check(notebook.get_node("%StepTitleLabel").text == "SORTING & CONTRABAND", "One green and one red still leave a green sort")
		green_tube.item_sorted.emit(&"folded_scarf", true)
		_check(notebook.get_node("%StepTitleLabel").text == "ARCHIVE LIFT", "Two green sorts and one red advance to the lift")
		main.get_node("Player/%Interaction").report_lid_blocks_pickup(docked_case)
		_check(hud.get_node("%SpeechLabel").text == "CLOSE THE LID TO PICK UP",
			"An open case explains why it cannot be picked up")
		if visual_check:
			await _check_lid_under_card(main, notebook, docked_case)
		settings.set_show_tutorial_hints(false)
		_check(not notebook.visible, "Disabling hints immediately hides a popup")
		_press_key(KEY_F1)
		_check(notebook.visible, "Disabling tips preserves access to the manual")
		_check(not notebook.get_node("%NextPageButton").disabled, "The manual can page through unlocked cards")
		await notebook.opened
		_press_key(KEY_D)
		await notebook.page_changed
		_check(notebook.get_node("%StepTitleLabel").text == "SORTING & CONTRABAND", "D advances the manual in chapter order")
		var stored: ConfigFile = ConfigFile.new()
		var load_error: Error = stored.load("user://settings.cfg")
		var seen: Array = stored.get_value("tutorial", "seen_steps", [])
		_check(load_error == OK and seen.has(&"inspection_basics") and seen.has(&"archive_lift"),
			"Seen steps are persisted (load %s, disk %s, memory %s)" % [load_error, seen, settings.seen_tutorial_steps])
		_check_media(manual)
		if visual_check:
			await _capture_pages(notebook, manual)
		notebook.dismiss()
		settings.seen_tutorial_steps.assign(old_seen)
		settings.secrets_enabled = old_secrets
		settings.set_show_tutorial_hints(old_enabled)
		settings.save_settings()
		economy.balance = 200
		_check(economy.purchase_equipment(&"seal_cutters"), "Tools are purchasable after arrival")
	if visual_check:
		process_frame.disconnect(resume_visual_check)
	main.queue_free()
	await process_frame
	await process_frame
	var next_shift: Node = main_scene.instantiate()
	var next_notebook: TutorialNotebook = next_shift.get_node("TutorialCoordinator/TutorialNotebook")
	next_notebook.always_restart_tutorial = true
	var profile: GameSettings = root.get_node("Settings")
	var previous_steps: Array[StringName] = profile.seen_tutorial_steps.duplicate()
	var previous_hints: bool = profile.show_tutorial_hints
	profile.seen_tutorial_steps.assign([&"inspection_basics", &"dossier_and_shop"])
	profile.set_show_tutorial_hints(true)
	root.add_child(next_shift)
	var shift_economy: DirectiveEconomy = root.get_node("Directives")
	_check(shift_economy.owns_equipment(&"seal_cutters") and not shift_economy.is_equipment_active(&"seal_cutters"),
		"A new shift keeps owned tools inactive until arrival")
	next_shift.get_node("TutorialCoordinator/StartupTimer").timeout.emit()
	_check(next_notebook.visible and next_notebook.get_node("%StepTitleLabel").text == "BAGGAGE INSPECTION",
		"Replay starts at the first card even when it is already in the profile")
	next_shift.get_node("TutorialCoordinator/BenchHints").step_completed.emit(&"inspection_basics")
	_check(not next_notebook.visible, "Opening the first bag dismisses the inspection tutorial")
	next_shift.get_node("LandingSequence").sequence_finished.emit()
	_check(next_notebook.visible and next_notebook.get_node("%StepTitleLabel").text == "DOSSIER & SHOP",
		"Replay also shows later cards when their gameplay events occur")
	next_notebook.dismiss()
	next_shift.get_node("TutorialCoordinator").discover(&"archive_lift")
	_check(not profile.seen_tutorial_steps.has(&"archive_lift"), "Replay progress stays out of the profile")
	profile.seen_tutorial_steps.assign(previous_steps)
	profile.set_show_tutorial_hints(previous_hints)
	profile.save_settings()
	next_shift.free()
	if _failures == 0:
		print("PASS: Tutorial triggers, queue, key bindings, profile and media")
	quit(_failures)


func _press_key(key: Key) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = key
	event.pressed = true
	root.push_input(event)


func _check_arrival_intro(main_scene: PackedScene, visual_check: bool) -> void:
	var world: Node3D
	if visual_check:
		var menu_scene: PackedScene = load("res://scenes/ui/main_menu.tscn")
		var menu: Node = menu_scene.instantiate()
		root.add_child(menu)
		current_scene = menu
		menu.get_node("%StartButton").pressed.emit()
		await scene_changed
		await process_frame
		world = current_scene as Node3D
	else:
		world = main_scene.instantiate()
		root.add_child(world)
	_check(world.has_method(&"start_arrival_intro"), "The game entry provides the hangar intro")
	if world.has_method(&"start_arrival_intro"):
		var actor: CharacterBody3D = world.get_node("%Player")
		var door: HangarDoor = world.get_node("Hangar/Architecture/Walls/RightFront")
		var intro: Node = world.get_node("%ArrivalIntro")
		if not visual_check:
			world.start_arrival_intro()
		_check(actor.global_position.x > door.global_position.x and not actor.is_physics_processing(),
			"The intro starts outside with movement disabled")
		var crossed_open_door: bool = false
		var outside_captured: bool = false
		while intro.is_running():
			await process_frame
			if visual_check and not outside_captured:
				outside_captured = true
				await _capture_visual_frame("arrival_outside")
			if not crossed_open_door and door.is_fully_open() and actor.global_position.x < door.global_position.x:
				crossed_open_door = true
				if visual_check:
					await _capture_visual_frame("arrival_crossing")
		_check(crossed_open_door and not door.is_open and actor.is_physics_processing(),
			"The player crosses the open door and regains controls once it shuts")
		var camera: Camera3D = actor.get_node("%Camera3D")
		var case: PileBag = world.get_node("Baggage/StarterCase")
		_check((-camera.global_basis.z).dot(camera.global_position.direction_to(case.global_position)) > 0.9,
			"The intro finishes facing the blue suitcase")
		if visual_check:
			await _capture_visual_frame("arrival_handoff")
	world.queue_free()
	await process_frame


func _capture_visual_frame(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var out_dir: String = args[args.find("--capture-notebook") + 1]
	var result: Error = root.get_texture().get_image().save_png(out_dir.path_join(filename + ".png"))
	_check(result == OK, "Saves a frame of the arrival intro")


func _check_media(manual: TutorialNotebookData) -> void:
	for page: TutorialPageData in manual.pages:
		_check(page.preview_video is VideoStreamTheora, "%s has a playable clip" % page.step_id)
		_check(page.preview_texture != null, "%s has a poster" % page.step_id)


func _check_waypoint_motion(main: Node, starter: PileBag) -> void:
	await process_frame
	await process_frame
	var arrow: Node2D = main.get_node("TutorialCoordinator/TutorialMarkers/%WaypointDirection")
	var bounce: Node2D = arrow.get_node("Bounce")
	var edge_rotation: float = arrow.rotation
	var camera: Camera3D = main.get_node("Player/%Camera3D")
	var original_pose: Transform3D = camera.global_transform
	camera.look_at(starter.global_position + Vector3.UP * 0.8)
	await process_frame
	await process_frame
	_check(arrow.visible and absf(angle_difference(edge_rotation, arrow.rotation)) > 0.2,
		"The waypoint arrow turns toward the visible suitcase")
	var first_offset: float = bounce.position.x
	await create_timer(0.16).timeout
	_check(not is_equal_approx(bounce.position.x, first_offset), "The waypoint arrow bounces")
	await RenderingServer.frame_post_draw
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var out_dir: String = args[args.find("--capture-notebook") + 1]
	root.get_texture().get_image().save_png(out_dir.path_join("waypoint.png"))
	camera.global_transform = original_pose


func _check_lid_under_card(main: Node, notebook: TutorialNotebook, luggage: Suitcase) -> void:
	await notebook.opened
	var player: CharacterBody3D = main.get_node("Player")
	var camera: Camera3D = player.get_node("%Camera3D")
	var interaction: RayCast3D = player.get_node("%Interaction")
	var grip: Area3D = luggage.opening.lid_grip
	var open_point: Vector2 = camera.unproject_position(grip.global_position)
	_check(notebook.get_node("%RightDock").get_global_rect().has_point(open_point),
		"The archive card overlaps the lid grip in the test")
	_push_lid_button(open_point, true)
	_check(interaction.is_dragging(), "A click through the archive card grabs the lid")
	if not interaction.is_dragging():
		return
	var shut_point: Vector2 = camera.unproject_position(luggage.opening._grip_arc[0])
	var drag: InputEventMouseMotion = InputEventMouseMotion.new()
	drag.position = shut_point
	drag.relative = shut_point - open_point
	root.push_input(drag)
	_push_lid_button(shut_point, false)
	_check(is_zero_approx(luggage.opening.get_lid_progress()), "Dragging through the notebook can shut the lid")


func _push_lid_button(point: Vector2, pressed: bool) -> void:
	var click: InputEventMouseButton = InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = point
	click.pressed = pressed
	root.push_input(click)


func _capture_pages(notebook: TutorialNotebook, manual: TutorialNotebookData) -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var out_dir: String = args[args.find("--capture-notebook") + 1]
	for page: TutorialPageData in manual.pages:
		notebook.open_steps([page.step_id])
		await notebook.opened
		await RenderingServer.frame_post_draw
		var video: VideoStreamPlayer = notebook.get_node("%PreviewVideo")
		var progress: ProgressBar = notebook.get_node("%VideoProgress")
		var instructions: RichTextLabel = notebook.get_node("%InstructionsRichText")
		_check(video.is_playing() and progress.value > 0.0, "%s advances its video progress" % page.step_id)
		_check(instructions.get_line_count() == 3 and instructions.get_content_height() <= instructions.size.y,
			"%s fits in three lines without scrolling" % page.step_id)
		var result: Error = root.get_texture().get_image().save_png(out_dir.path_join("%s.png" % page.step_id))
		_check(result == OK, "Saves a screenshot of %s" % page.step_id)
	var final_video: VideoStreamPlayer = notebook.get_node("%PreviewVideo")
	var previous_position: float = final_video.stream_position
	var looped: bool = false
	for frame: int in range(300):
		await process_frame
		if final_video.stream_position < previous_position:
			looped = true
			break
		previous_position = final_video.stream_position
	_check(looped and final_video.is_playing(), "Video restarts at the end of its clip")


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: " + message)
