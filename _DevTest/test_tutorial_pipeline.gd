extends SceneTree

const MAIN: String = "res://scenes/world/main.tscn"
const MANUAL: String = "res://resources/ui/tutorial_pages_en.tres"
const METAL_CASE: PackedScene = preload("res://scenes/items/metal_case.tscn")
const TRUNK: PackedScene = preload("res://scenes/items/leather_trunk.tscn")
const FIND: PackedScene = preload("res://scenes/items/find_item.tscn")

var _failures: int = 0
var _settings: GameSettings
var _economy: DirectiveEconomy
var _world: Node3D
var _director: CanvasLayer
var _notebook: TutorialNotebook
var _bench: StaticBody3D
var _hints: TutorialBenchHints
var _interaction: RayCast3D
var _hud: CanvasLayer
var _penalties: Array[Array] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_settings = root.get_node("Settings")
	_economy = root.get_node("Directives")
	if OS.get_cmdline_user_args().has("--capture-shop-guide"):
		root.mode = Window.MODE_WINDOWED
		await process_frame
		root.size = Vector2i(1280, 800)
		await _check_locks_and_shop(true)
		_world.queue_free()
		await process_frame
		quit(1 if _failures else 0)
		return
	if OS.get_cmdline_user_args().has("--capture-zipper-caption"):
		root.mode = Window.MODE_WINDOWED
		await process_frame
		root.size = Vector2i(1280, 800)
		await _check_zipper_caption(true)
		quit(1 if _failures else 0)
		return
	var before: Array[StringName] = _settings.seen_tutorial_steps.duplicate()
	var previous_hints: bool = _settings.show_tutorial_hints
	_economy.penalty_incurred.connect(_remember_penalty)
	await _check_arrival_intro()
	await _check_editor_replay()
	await _check_zipper_caption()
	await _check_starter_sorts()
	await _check_alternative_exits()
	await _check_early_archive()
	await _check_affordability()
	await _check_locks_and_shop()
	await _check_uv_lesson()
	await _check_automation_and_shelf()
	await _check_go_outside_and_mission_banner()
	_check_media()
	_world.queue_free()
	await process_frame
	await process_frame
	_settings.seen_tutorial_steps.assign(before)
	_settings.set_show_tutorial_hints(previous_hints)
	_settings.save_settings()
	if _failures == 0:
		print("PASS: Tutorial V2 triggers, sorting recovery, batch archive, locks, Dossier, profile and media")
	quit(1 if _failures else 0)


func _new_shift(replay: bool = false) -> void:
	if is_instance_valid(_world):
		_world.queue_free()
		await process_frame
	_settings.secrets_enabled = false
	_settings.seen_tutorial_steps.clear()
	if replay:
		_settings.seen_tutorial_steps.assign([&"inspection_basics"])
	_settings.set_show_tutorial_hints(true)
	_economy.owned_equipment.clear()
	_economy.balance = 40
	_economy.sorting_streak = 0
	_economy.consecutive_errors = 0
	_penalties.clear()
	var scene: PackedScene = load(MAIN) as PackedScene
	_world = scene.instantiate() as Node3D
	_director = _world.get_node("%TutorialCoordinator")
	_notebook = _director.get_node("%TutorialNotebook")
	if not replay:
		_notebook.always_restart_tutorial = false
	root.add_child(_world)
	current_scene = _world
	_hints = _director.get_node("%BenchHints")
	_hud = _world.get_node("%HUD")
	_bench = _world.get_node("Hangar/%Workbench")
	_interaction = _world.get_node("Player/%Interaction")
	_interaction.set_physics_process(false)
	_director.get_node("%StartupTimer").stop()


func _check_arrival_intro() -> void:
	await _new_shift()
	_world.start_arrival_intro()
	var actor: CharacterBody3D = _world.get_node("%Player")
	var door: HangarDoor = _world.get_node("Hangar/Architecture/Walls/RightFront")
	var intro: Node = _world.get_node("%ArrivalIntro")
	_check(actor.global_position.x > door.global_position.x and not actor.is_physics_processing(),
		"The intro starts outside with movement disabled")
	var crossed_open_door: bool = false
	var deadline: SceneTreeTimer = create_timer(18.0)
	while intro.is_running() and deadline.time_left > 0.0:
		await process_frame
		if door.is_fully_open() and actor.global_position.x < door.global_position.x:
			crossed_open_door = true
	_check(crossed_open_door and not door.is_open and actor.is_physics_processing(),
		"The player crosses the open door and regains controls once it shuts")
	var camera: Camera3D = actor.get_node("%Camera3D")
	var starter: PileBag = _world.get_node("Baggage/StarterCase")
	_check((-camera.global_basis.z).dot(camera.global_position.direction_to(starter.global_position)) > 0.9,
		"The intro ends facing the starter case")
	_check(not _notebook.visible and not _director.get_node("%StartupTimer").is_stopped(),
		"The 1.5-second startup timer begins when the intro returns control")
	_director.get_node("%StartupTimer").timeout.emit()
	actor.set_physics_process(false)
	await _look_at_security_board()
	_check(not _notebook.visible, "Looking at the board before pickup leaves the notebook closed")
	_pick_up_starter(starter)
	camera.look_at(camera.global_position + Vector3.BACK)
	await create_timer(0.85).timeout
	_check(not _notebook.visible, "Picking up the case and facing away leaves the notebook closed")
	await _look_at_security_board()
	_check(_title() == "DOCK THE CASE", "Reading the board with the starter opens the unpacking card")
	var instructions: RichTextLabel = _notebook.get_node("%InstructionsRichText")
	_check(instructions.text.contains("workbench") and not instructions.text.contains("Security Board"),
		"The card starts with the next action at the bench")
	await process_frame
	await process_frame
	var waypoint: RichTextLabel = _director.get_node("%TutorialMarkers/%WaypointLabel")
	_check(waypoint.text.contains("DROP ON BENCH"), "Reading the board advances the waypoint to the bench")


func _check_editor_replay() -> void:
	await _new_shift(true)
	_check(_notebook.always_restart_tutorial, "The hangar inherits the editor replay option from the notebook scene")
	var startup: Timer = _director.get_node("%StartupTimer")
	startup.start()
	await startup.timeout
	_check(not _notebook.visible, "Editor replay still starts with the world waypoint")
	_pick_up_starter(_world.get_node("Baggage/StarterCase") as PileBag)
	await _look_at_security_board()
	_check(_title() == "DOCK THE CASE", "Editor replay opens the first card after the board even when the profile has seen it")
	_notebook.confirm()
	_director.discover(&"dossier_and_shop")
	_check(_title() == "INSTALL A TOOL" and not _settings.seen_tutorial_steps.has(&"dossier_and_shop"),
		"Editor replay keeps newly encountered pages out of the saved progress")


func _check_zipper_caption(capture: bool = false) -> void:
	await _new_shift()
	var luggage: Suitcase = await _dock_starter_for_test()
	if luggage == null:
		return
	var player: CharacterBody3D = _world.get_node("%Player")
	player.set_physics_process(false)
	await create_timer(0.80).timeout
	_check(_title() == "UNZIP THE CASE", "Docking advances to the zipper lesson")
	if _notebook.visible:
		await _notebook.opened

	var camera: Camera3D = player.get_node("%Camera3D")
	var zipper: Node3D = _hints.get_starter_zipper()
	var markers: TutorialObjectives = _director.get_node("%TutorialMarkers")
	var caption: Control = markers.get_node("%InViewAnchor")
	var frame: Control = markers.get_node("%DetailFrame")
	var dock_left: float = _notebook.get_visible_dock_left()
	var zipper_screen: Vector2 = camera.unproject_position(zipper.global_position)
	var depth: float = -camera.to_local(zipper.global_position).z
	var near_dock: Vector2 = Vector2(dock_left - 24.0, zipper_screen.y)
	camera.global_position += zipper.global_position - camera.project_position(near_dock, depth)
	await process_frame
	await process_frame

	var unshifted_x: float = camera.unproject_position(zipper.global_position + Vector3.UP * 0.025).x
	_check(unshifted_x + caption.size.x * 0.5 > dock_left,
		"The zipper is close enough to the dock to reproduce the overlapping caption")
	_check(caption.visible and caption.get_rect().end.x <= dock_left,
		"The zipper caption stays clear of the open notebook")
	_check(frame.visible and frame.get_rect().get_center().distance_to(near_dock) < 1.0,
		"The highlight frame remains centered on the zipper")

	if capture:
		await RenderingServer.frame_post_draw
		var saved: Error = root.get_texture().get_image().save_png("res://_DevTest/screenshots/verify_notebook_zipper_caption.png")
		_check(saved == OK, "The zipper caption screenshot was saved")

	_notebook.dismiss()
	await process_frame
	await process_frame
	_check(caption.visible and caption.get_rect().end.x > dock_left,
		"The caption can use the full viewport once the notebook closes")


func _check_starter_sorts() -> void:
	await _new_shift()
	_economy.balance = 180
	_economy.sorting_streak = 14
	var luggage: Suitcase = await _open_starter()
	var green: SortingTube = _bench.get_node("GreenSortingTube")
	var red: SortingTube = _bench.get_node("RedSortingTube")
	var other: FindItem = FIND.instantiate() as FindItem
	_world.add_child(other)
	other.setup_item(FindItemRegistry.get_item_data(&"travel_mug"))
	await _sort(green, other)
	_check(int(_director.get("_total_starter_sorts")) == 0, "Other bags cannot advance starter practice")
	var compartment: BaggageCompartment = luggage.get_compartment()
	var watch: FindItem = compartment.live_items.get(&"wristwatch")
	var mug: FindItem = compartment.live_items.get(&"travel_mug")
	var scarf: FindItem = compartment.live_items.get(&"folded_scarf")
	await _sort(green, watch)
	_check(_penalties == [[&"wrong_tube", 35, true]], "Wrong green tube charges the real 35 CR fine")
	_check(_economy.sorting_streak == 0 and _settings.seen_tutorial_steps.has(&"jit_fines_and_streaks"), "First fine resets the streak and records the lesson")
	_check(_title() == "SORTING & CONTRABAND", "The first mistake keeps starter practice active")
	await _sort(red, mug)
	_check(_penalties.size() == 2 and _penalties[1] == [&"wrong_tube", 20, false], "Consecutive errors escalate the charge")
	await _sort(green, scarf)
	_check(int(_director.get("_total_starter_sorts")) == 3 and _completed(&"directives_and_tubes"),
		"All three starter sorts count, including wrong tubes")
	_check(_title() == "CLOSE THE CASE", "The lid lesson follows practice without a queued fine card")
	_settings.set_show_tutorial_hints(false)
	_check(not _notebook.visible, "Disabling hints hides the current card")
	_press_key(KEY_F1)
	_check(_notebook.visible and not _notebook.get_node("%NextPageButton").disabled,
		"The manual remains usable with hints disabled")
	await _notebook.opened
	_press_key(KEY_D)
	await _notebook.page_changed
	_check(_title() == "SORTING & CONTRABAND", "D flips the manual to the next discovered step")
	var stored: ConfigFile = ConfigFile.new()
	var loaded: Error = stored.load("user://settings.cfg")
	var seen: Array = stored.get_value("tutorial", "seen_steps", [])
	_check(loaded == OK and seen.has(&"jit_fines_and_streaks") and seen.has(&"close_case"),
		"Discovered steps are saved in the profile")
	_notebook.dismiss()


func _check_alternative_exits() -> void:
	await _new_shift()
	var luggage: Suitcase = await _open_starter()
	_extract_all(luggage)
	_check(not _encountered(&"close_case"), "Emptying an open case leaves the practice card available")
	_notebook.get_node("%ConfirmButton").pressed.emit()
	_check(_completed(&"directives_and_tubes") and _title() == "CLOSE THE CASE",
		"Clicking the confirm button hands off the pending archive lesson")
	await _new_shift()
	luggage = await _open_starter()
	_press_key(KEY_ENTER)
	_check(_completed(&"directives_and_tubes"), "Enter completes practice even before the bag is empty")
	_extract_all(luggage)
	_check(_title() == "CLOSE THE CASE", "Emptying the starter after Enter still introduces closing the lid")
	await _new_shift()
	luggage = await _open_starter()
	_extract_all(luggage)
	var player: CharacterBody3D = _world.get_node("%Player")
	player._begin_inspection(luggage)
	var closed: bool = await luggage.opening.auto_close(0.04)
	_check(closed and _completed(&"directives_and_tubes") and _title() == "LEAVE THE BENCH",
		"Shutting the lid in inspection introduces the exit key")
	var view_tween: Tween = player.get("_view_tween")
	if view_tween.is_running():
		await view_tween.finished
	_press_key(KEY_F)
	_check(not player.is_inspecting() and _title() == "LOAD THE CAGE",
		"F leaves the close-up and advances to loading")
	_interaction.pick_up_direct(luggage)
	_check(_interaction.held_item == luggage, "The closed empty starter can be carried to the cage")
	await _new_shift()
	luggage = await _dock_starter_for_test(false)
	if luggage != null:
		_check(not _notebook.visible, "Docking the case early does not skip the board requirement")
		var opened: bool = await luggage.opening.auto_open(0.20, true)
		_check(opened and _title() == "SORTING & CONTRABAND", "Opening the case early still leads to sorting")
		_check(_settings.seen_tutorial_steps.has(&"inspection_basics"), "The skipped unpacking card remains available in the manual")


func _check_early_archive() -> void:
	await _new_shift()
	_economy.balance = 210
	_director.get_node("%StartupTimer").timeout.emit()
	var starter: PileBag = _world.get_node("Baggage/StarterCase")
	var luggage: Suitcase = _pick_up_starter(starter)
	_check(is_instance_valid(luggage) and luggage.is_in_group(&"tutorial_starter"),
		"Normal pickup keeps the starter's identity on the real suitcase")
	if not is_instance_valid(luggage):
		return
	_interaction.carry_component.release_held_item()
	var archive: ArchiveLiftSystem = _world.get_node("Hangar/Equipment/ArchiveLiftSystem")
	var cage: Vector3 = archive.archive_cage.global_position
	luggage.get_manifest()
	luggage.place(Transform3D(Basis.IDENTITY, cage + Vector3(-0.38, 0.30, 0.0)))
	var other: Suitcase = _make_case(METAL_CASE, &"latch")
	other.get_compartment().contents_data.is_generated = true
	other.place(Transform3D(Basis.IDENTITY, cage + Vector3(0.38, 0.30, 0.0)))
	for tick: int in range(5):
		await physics_frame
	_check(archive.luggage_detector.overlaps_body(luggage) and archive.luggage_detector.overlaps_body(other),
		"The production cage accepts more than one bag")
	_check(_completed(&"directives_and_tubes"), "Putting the starter in the cage completes practice")
	_check(_title() == "START THE LIFT", "A loaded cage introduces the red start button")
	archive.animation_player.speed_scale = 18.0
	archive.trigger_button.interact()
	_check(not _encountered(&"dossier_and_shop"), "Starting the lift does not advertise upgrades")
	for step: StringName in [&"inspection_basics", &"directives_and_tubes", &"close_case", &"leave_bench", &"archive_lift", &"launch_lift"]:
		_check(_completed(step), "Early launch completes " + String(step))
	await create_timer(1.65).timeout
	_check(not is_instance_valid(luggage) and not is_instance_valid(other), "One lift cycle archives the whole batch")
	_check(_penalties.has([&"contraband_archived", 40, true]) and _settings.seen_tutorial_steps.has(&"jit_fines_and_streaks"),
		"Contraband in the lift triggers the same first-fine lesson")


func _check_affordability() -> void:
	await _new_shift()
	_economy.balance = 120
	var sealed_case: Suitcase = _make_case(METAL_CASE, &"seal")
	_dock_for_lesson(sealed_case)
	await create_timer(0.8).timeout
	_check(not _notebook.visible and _hints.get_tool_hint() == &"seal_cutters",
		"An affordable missing tool points at the shop without playing its operation lesson")
	await _clear_lesson_case(sealed_case)
	_economy.balance = 40
	var padlocked: Suitcase = _make_case(METAL_CASE, &"padlock")
	_dock_for_lesson(padlocked)
	await create_timer(0.8).timeout
	_check(_title() == "SET THE BAG ASIDE" and not _encountered(&"jit_padlock"),
		"An unaffordable tool shows only deferral")
	await _clear_lesson_case(padlocked)
	await process_frame
	await process_frame
	_check(not _notebook.visible, "Leaving the bag dismisses deferral")



func _check_locks_and_shop(capture: bool = false) -> void:
	await _new_shift()
	_economy.balance = 2000
	var latch: Suitcase = _make_case(METAL_CASE, &"latch")
	_dock_for_lesson(latch)
	await create_timer(0.8).timeout
	_check(_title() == "TOGGLE LATCHES", "The bench teaches the live latch mechanism")
	var first_target: Node3D = _hints.get_active_latch_target()
	latch.opening.locks[0].force_release()
	await process_frame
	_check(_hints.get_active_latch_target() != first_target, "The marker follows the second latch")
	await _clear_lesson_case(latch)
	await process_frame
	await process_frame
	_check(not _notebook.visible, "Leaving the latch case removes its card")

	var dial: Suitcase = _make_case(TRUNK, &"dial")
	_interaction.pick_up_direct(dial)
	await create_timer(0.8).timeout
	_check(not _notebook.visible and not _encountered(&"jit_dial_locks"),
		"Carrying a case never plays a lesson for its lock")
	_interaction.carry_component.release_held_item()
	_dock_for_lesson(dial)
	await create_timer(0.8).timeout
	_check(_title() == "ENTER A CODE" and _hints.get_tool_hint() == &"" and not _encountered(&"jit_uv_ink"),
		"A readable combination only teaches code entry")
	await _clear_lesson_case(dial)

	var uv: Suitcase = _make_case(TRUNK, &"uv")
	_dock_for_lesson(uv)
	await create_timer(0.8).timeout
	_check(not _notebook.visible and _hints.get_tool_hint() == &"uv_light",
		"A hidden code points to the UV lamp when no clue-solving tool is owned")
	_check(_economy.purchase_equipment(&"decoder"), "The shift can buy the decoder")
	await create_timer(0.8).timeout
	_check(_title() == "USE THE DIAL DECODER" and _hints.get_tool_hint() == &"decoder" and not _encountered(&"jit_uv_ink"),
		"An active decoder can solve a hidden code without prompting for UV")
	await _clear_lesson_case(uv)

	_economy.balance = 420
	var padlocked: Suitcase = _make_case(METAL_CASE, &"padlock")
	_dock_for_lesson(padlocked)
	await process_frame
	await process_frame
	_press_key(KEY_TAB)
	var dossier: TechTreeOverlay = _hud.get_node("%TechTreeOverlay")
	var tab: Button = dossier.get_node("%TabCatalogButton")
	var order: Button = dossier.get_node("%BuyButton")
	_check(_hud.is_tech_tree_open() and dossier.get_tutorial_product_target(&"lockpick") == tab,
		"The current padlock points at the catalog")
	tab.pressed.emit()
	dossier._on_node_selected(&"lockpick")
	await process_frame
	await process_frame
	_check(dossier.get_tutorial_product_target(&"lockpick") == order and not order.disabled,
		"The Dossier points at the purchase for the current padlock")
	if capture:
		await create_timer(0.5).timeout
		await RenderingServer.frame_post_draw
		var shot: Error = root.get_texture().get_image().save_png("res://_DevTest/screenshots/verify_shop_install.png")
		_check(shot == OK, "Saves a screenshot of the Dossier install step")
	order.pressed.emit()
	_hud.close_tech_tree()
	await dossier.closed
	await create_timer(0.8).timeout
	_check(_economy.owns_equipment(&"lockpick") and _title() == "PADLOCK",
		"The operation lesson starts at the bench after purchase")
	var lock: BaggageLock = padlocked.puzzle.get_node("%Padlock")
	lock.force_release()
	await create_timer(0.8).timeout
	_check(_hints.get_tool_hint() == &"" and _title() != "PADLOCK",
		"Removing the padlock drops its lesson and exposes the closure underneath")
	await _clear_lesson_case(padlocked)


## Docks through the production bench and enters the normal inspection view.
func _dock_for_lesson(luggage: Suitcase) -> void:
	var player: CharacterBody3D = _world.get_node("%Player")
	_check(_bench.place_item(luggage), "The bench accepts the lesson case")
	player._begin_inspection(luggage)
	_interaction.baggage_docked_on_workbench.emit(luggage)


## Leaves inspection and frees the slot between independently authored cases.
func _clear_lesson_case(luggage: Suitcase) -> void:
	var player: CharacterBody3D = _world.get_node("%Player")
	player._end_inspection(false)
	luggage.picked_up.emit()
	luggage.queue_free()
	await process_frame
	await physics_frame
	await physics_frame



## Checks that revealing a clue hands the player directly to the dial lesson.
func _check_uv_lesson() -> void:
	await _new_shift()
	_economy.balance = 160
	_check(_economy.purchase_equipment(&"uv_light"), "The UV lamp is available in an ordinary shift")
	var luggage: Suitcase = _make_case(TRUNK, &"uv")
	_dock_for_lesson(luggage)
	await create_timer(0.8).timeout
	_check(_title() == "UV INVISIBLE INK", "The UV lesson appears for a hidden clue with the lamp available")
	var tools: InspectionTools = _world.get_node("Player/%InspectionTools")
	tools.select_slot(0)
	var clue: Node3D = luggage.puzzle.get_uv_clue_target()
	tools.aim_uv_at(clue.global_position)
	await create_timer(0.95).timeout
	_check(luggage.puzzle.has_revealed_uv_clue() and _title() == "ENTER A CODE" and _hints.get_tool_hint(&"uv_light") == &"",
		"The revealed code replaces the UV lesson with code entry")
	await _clear_lesson_case(luggage)


func _check_automation_and_shelf() -> void:
	await _new_shift()
	_economy.balance = 1000
	_check(_economy.purchase_equipment(&"turtle"), "The turtle can be installed")
	_economy.record_archived_luggage(3, 10)
	await create_timer(0.8).timeout
	_check(not _notebook.visible and not _encountered(&"jit_automation") and not _encountered(&"jit_shelf_comfort"),
		"Buying a turtle or archiving a bag does not play unrelated lessons")
	_economy.balance = 750
	_check(_economy.purchase_equipment(&"conveyor"), "The shift can install a conveyor")
	var tray: IntakeTray = get_first_node_in_group(&"intake_tray")
	var staged: Suitcase = _make_case(METAL_CASE, &"latch")
	tray.enqueue(staged)
	var player: CharacterBody3D = _world.get_node("%Player")
	player.global_position = _bench.global_position + Vector3(0.0, 0.3, 1.5)
	player.set_physics_process(false)
	await create_timer(0.8).timeout
	_check(_title() == "SUMMON A BAG", "A ready shipment near an empty bench introduces summoning")
	var operation: Node3D = _world.get_node("%SortingOperation")
	_check(operation.summon_next_bag_to_workbench(), "The real conveyor summons its staged bag")
	await process_frame
	await process_frame
	_check(_title() != "SUMMON A BAG", "Summoning clears the active lesson")
	var rare: FindItem = FIND.instantiate() as FindItem
	_world.add_child(rare)
	rare.setup_item(FindItemRegistry.get_item_data(&"anomaly_detector"))
	_interaction.pick_up_direct(rare)
	await create_timer(0.8).timeout
	_check(_title() == "DISPLAY A RARE FIND", "The shelf lesson appears while carrying a rare find")
	_release_bag()
	await process_frame
	await process_frame
	_check(not _notebook.visible, "Dropping a rare find dismisses the shelf lesson")



func _open_starter() -> Suitcase:
	var luggage: Suitcase = await _dock_starter_for_test()
	_check(is_instance_valid(_hints.get_starter_zipper()), "The first marker points at the actual zipper")
	var opened: bool = await luggage.opening.auto_open(0.20, true)
	_check(opened and _title() == "SORTING & CONTRABAND", "Opening the starter introduces sorting")
	var matching: FindItem = _hints.get_board_match()
	_check(is_instance_valid(matching) and matching.item_id == &"wristwatch", "The board matches the find in the case")
	return luggage


func _dock_starter_for_test(read_board: bool = true) -> Suitcase:
	_director.get_node("%StartupTimer").timeout.emit()
	var luggage: Suitcase = _pick_up_starter(_world.get_node("Baggage/StarterCase") as PileBag)
	if not is_instance_valid(luggage):
		_check(false, "The first bag is available to pick up")
		return null
	if read_board:
		await _look_at_security_board()
		_check(_title() == "DOCK THE CASE", "The book explains how to unpack after reading the board")
	_interaction.carry_component.release_held_item()
	if not _bench.place_item(luggage):
		_check(false, "The production bench accepts the starter")
		return null
	_interaction.baggage_docked_on_workbench.emit(luggage)
	return luggage


func _look_at_security_board() -> void:
	var player: CharacterBody3D = _world.get_node("%Player")
	player.set_physics_process(false)
	var camera: Camera3D = player.get_node("%Camera3D")
	var board: ClaimsBoard = _world.get_node("Hangar/Equipment/ClaimsBoard")
	var board_target: Vector3 = board.global_position + Vector3.UP * 1.6
	camera.global_position = board_target + Vector3.BACK * 1.5
	camera.look_at(board_target)
	await create_timer(0.85).timeout


func _pick_up_starter(starter: PileBag) -> Suitcase:
	var target: Vector3 = starter.collision.global_position
	_interaction.look_at_from_position(target + Vector3(0.0, 0.42, 1.15), target)
	_interaction.interact()
	return _interaction.held_item as Suitcase


func _make_case(scene: PackedScene, kind: StringName) -> Suitcase:
	for shipment_seed: int in range(96):
		var luggage: Suitcase = scene.instantiate() as Suitcase
		luggage.shipment_seed = shipment_seed
		_world.add_child(luggage)
		luggage.freeze = true
		var padlock: Node3D = luggage.puzzle.get_node("%Padlock")
		var seal: Node3D = luggage.puzzle.get_node("%Seal")
		match kind:
			&"latch":
				if not padlock.visible and not seal.visible:
					return luggage
			&"seal":
				if seal.visible:
					return luggage
			&"padlock":
				if padlock.visible:
					return luggage
			&"dial":
				if not luggage.puzzle.has_uv_clue():
					return luggage
			&"uv":
				if luggage.puzzle.has_uv_clue():
					return luggage
		luggage.free()
	_check(false, "Missing case fixture: " + String(kind))
	return null


func _extract_all(luggage: Suitcase) -> void:
	var compartment: BaggageCompartment = luggage.get_compartment()
	for item: FindItem in compartment.live_items.values():
		compartment.put_item_outside(item, _world, item.global_transform.translated(Vector3.BACK * 2.0))


func _sort(tube: SortingTube, item: FindItem) -> void:
	var source: Suitcase = item.source_baggage as Suitcase
	if is_instance_valid(source):
		source.get_compartment().put_item_outside(item, _world, item.global_transform)
	var accepted: bool = tube.suck_item(item)
	_check(accepted, "The production tube accepts the find")
	if accepted:
		await tube.find_sorted


func _release_bag() -> void:
	var held: RigidBody3D = _interaction.carry_component.release_held_item()
	if is_instance_valid(held):
		held.queue_free()


func _remember_penalty(reason: StringName, amount: int, prohibited: bool) -> void:
	_penalties.append([reason, amount, prohibited])


func _check_media() -> void:
	var manual: TutorialNotebookData = load(MANUAL) as TutorialNotebookData
	_check(manual != null and manual.pages.size() == 21, "The manual contains 21 steps")
	var videos: Array[String] = []
	var posters: Array[String] = []
	for page: TutorialPageData in manual.pages:
		_check(page.instructions_bbcode.split("\n").size() == 3, "%s has exactly three authored lines" % page.step_id)
		var clip: VideoStream = page.get_preview_video()
		_check(clip is VideoStreamTheora and clip.resource_path not in videos, "%s has a unique OGV" % page.step_id)
		if clip != null:
			videos.append(clip.resource_path)
		_check(page.preview_texture != null and page.preview_texture.resource_path not in posters, "%s has a unique WebP" % page.step_id)
		if page.preview_texture != null:
			posters.append(page.preview_texture.resource_path)


func _completed(step: StringName) -> bool:
	return _director.get("_completed_steps").has(step)


func _encountered(step: StringName) -> bool:
	return _director.get("_encountered").has(step)


func _title() -> String:
	return _notebook.get_node("%StepTitleLabel").text if _notebook.visible else ""


func _press_key(key: Key) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = key
	event.pressed = true
	root.push_input(event)


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: " + message)


func _check_go_outside_and_mission_banner() -> void:
	await _new_shift(true)
	_settings.set_show_tutorial_hints(true)
	_director.set_intro_active(false)
	var player: CharacterBody3D = _world.get_node("%Player") as CharacterBody3D
	player.set_physics_process(false)
	var camera: Camera3D = player.get_node("%Camera3D") as Camera3D
	var door: HangarDoor = _world.get_node("Hangar/Architecture/Walls/RightFront") as HangarDoor
	var sequence: LandingSequence = _world.get_node("LandingSequence") as LandingSequence
	_director._on_interior_changed(false)
	_check(not _hud.is_mission_banner_active(), "Stepping outside before landing must not announce mission")
	sequence.lock_duration = 2.0
	sequence._start_landing()
	_check(door.is_locked, "Exit door locks during tense AN-225 approach")
	await create_timer(sequence.lock_duration + 0.35).timeout
	_check(sequence.is_door_unlocked() and not door.is_locked, "LandingSequence unlocks exit door and emits door_unlocked")
	_check(_director.get("_flags").get(&"go_outside_active", false), "go_outside tutorial beacon mode activates on unlock")
	_check(not _notebook.visible, "No tutorial video notebook pops up for opening doors")
	player.global_position = Vector3(1.5, 0.05, 4.0)
	camera.look_at(door.global_position + Vector3(0.0, 1.3, 0.0))
	await process_frame
	var markers: TutorialObjectives = _director.get_node("%TutorialMarkers") as TutorialObjectives
	_check(markers.visible and markers.get_node("%TrailBeacons").visible, "Trail beacons project toward the hangar exit")
	_check(markers.get_node("%Waypoint").visible, "Primary waypoint highlights the exit path")
	player.global_position = Vector3(10.5, 0.1, 6.2)
	_director._on_interior_changed(false)
	await create_timer(0.5).timeout
	_check(not _hud.is_mission_banner_active(), "MissionBanner waits 4 seconds after leaving hangar")
	await create_timer(4.0).timeout
	_check(_hud.is_mission_banner_active(), "Huge outdoor MissionBanner launches 4 seconds after exiting hangar")
	var banner: MissionBanner = _hud.get_mission_banner()
	_check(is_equal_approx(banner.intro_duration * 1.15 + banner.hold_duration + banner.outro_duration, 5.0025), "MissionBanner stays visible for ~5 seconds")
	_check(banner.get_node("%EyebrowLabel").text == "NEW MISSION", "Banner eyebrow reads NEW MISSION")
	_check(banner.get_node("%HeadlineLabel").text == "SORT 5,000 BAGS", "Banner headline announces SORT 5,000 BAGS")
	_check("AN-225" in banner.get_node("%SublineLabel").text, "Banner subline names the AN-225 cargo plane")
	player.global_position = Vector3(47.0, 2.5, 8.0)
	await process_frame
	await process_frame
	_check(_director.get("_flags").get(&"boarded_aircraft", false) and not _director.get("_flags").get(&"go_outside_active", false), "Boarding the AN-225 ramp clears go_outside beacons")
