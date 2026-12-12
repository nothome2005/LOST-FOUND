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
	await _check_automation_and_shelf()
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
	_check(_title() == "BAGGAGE INSPECTION", "Reading the board with the starter opens the unpacking card")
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
	_check(_title() == "BAGGAGE INSPECTION", "Editor replay opens the first card after the board even when the profile has seen it")
	_notebook.confirm()
	_director.discover(&"dossier_and_shop")
	_check(_title() == "DOSSIER & SHOP" and not _settings.seen_tutorial_steps.has(&"dossier_and_shop"),
		"Editor replay keeps newly encountered pages out of the saved progress")


func _check_zipper_caption(capture: bool = false) -> void:
	await _new_shift()
	var luggage: Suitcase = await _dock_starter_for_test()
	if luggage == null or not _notebook.visible:
		return
	var player: CharacterBody3D = _world.get_node("%Player")
	player.set_physics_process(false)
	player._begin_inspection(luggage)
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
	_check(_economy.sorting_streak == 0 and _encountered(&"jit_fines_and_streaks"), "First fine resets streak and queues the lesson")
	_check(_title() == "SORTING & CONTRABAND", "The first mistake keeps starter practice active")
	await _sort(red, mug)
	_check(_penalties.size() == 2 and _penalties[1] == [&"wrong_tube", 20, false], "Consecutive errors escalate the charge")
	await _sort(green, scarf)
	_check(int(_director.get("_total_starter_sorts")) == 3 and _completed(&"directives_and_tubes"),
		"All three starter sorts count, including wrong tubes")
	_check(_title() == "FINES & STREAKS", "The queued fine lesson appears when practice finishes")
	_press_key(KEY_ENTER)
	_check(_title() == "CLOSE THE CASE", "The lid lesson follows the fine lesson")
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
	_check(_encountered(&"dossier_and_shop"), "The first lift cycle introduces the upgrade shop without an arrival event")
	for step: StringName in [&"inspection_basics", &"directives_and_tubes", &"close_case", &"leave_bench", &"archive_lift", &"launch_lift"]:
		_check(_completed(step), "Early launch completes " + String(step))
	await create_timer(1.65).timeout
	_check(not is_instance_valid(luggage) and not is_instance_valid(other), "One lift cycle archives the whole batch")
	_check(_penalties.has([&"contraband_archived", 40, true]) and _encountered(&"jit_fines_and_streaks"),
		"Contraband in the lift triggers the same first-fine lesson")


func _check_affordability() -> void:
	await _new_shift()
	_economy.set_equipment_available(true)
	_economy.balance = 120
	var sealed_case: Suitcase = _make_case(METAL_CASE, &"seal")
	_check(_bench.place_item(sealed_case), "The seal case can be docked")
	_interaction.baggage_docked_on_workbench.emit(sealed_case)
	_check(_encountered(&"jit_security_seal") and not _encountered(&"jit_defer_locked_bag"),
		"A tool at the current balance does not trigger the deferral card")
	_interaction.pick_up_direct(sealed_case)
	_release_bag()
	_economy.balance = 40
	var expensive_case: Suitcase = _make_case(METAL_CASE, &"padlock")
	_check(_bench.place_item(expensive_case), "The padlocked case can be docked")
	_interaction.baggage_docked_on_workbench.emit(expensive_case)
	_check(_encountered(&"jit_defer_locked_bag"), "Docking a case that exceeds the balance triggers deferral with the shop open")


func _check_locks_and_shop(capture: bool = false) -> void:
	await _new_shift()
	if capture:
		await create_timer(0.6).timeout
		if paused:
			_world.set_paused(false)
	var dossier: TechTreeOverlay = _hud.get_node("%TechTreeOverlay")
	var tab: Button = dossier.get_node("%TabCatalogButton")
	var order: Button = dossier.get_node("%BuyButton")
	var latch: Suitcase = _make_case(METAL_CASE, &"latch")
	_check(_bench.place_item(latch), "Places a real latch case on the bench")
	_interaction.baggage_docked_on_workbench.emit(latch)
	_check(_encountered(&"jit_latch_cases") and is_instance_valid(_hints.get_active_latch_target()), "Latch case has its own lesson and target")
	var first_target: Node3D = _hints.get_active_latch_target()
	latch.opening.locks[0].force_release()
	await create_timer(0.55).timeout
	_check(_hints.get_active_latch_target() != first_target and not _completed(&"jit_latch_cases"),
		"The first latch hands off to the second")
	_bench.set("item", null)
	latch.queue_free()
	var dial: Suitcase = _make_case(TRUNK, &"dial")
	_interaction.pick_up_direct(dial)
	_check(_encountered(&"jit_dial_locks") and _hints.get_active_dial_target() != null and _hints.get_tool_hint() == &"",
		"Visible-code locks have their own marker and no mandatory tool")
	_release_bag()
	_economy.balance = 650
	var uv: Suitcase = _make_case(TRUNK, &"uv")
	_interaction.pick_up_direct(uv)
	_check(_encountered(&"jit_uv_ink") and _hints.get_tool_hint() == &"uv_light", "UV locks have their own tool and lesson")
	_check(not _hints.must_defer(&"uv_light"),
		"With enough CR, the open shop does not trigger deferral")
	_release_bag()
	var sealed: Suitcase = _make_case(METAL_CASE, &"seal")
	_interaction.pick_up_direct(sealed)
	_check(_encountered(&"jit_security_seal") and _hints.get_tool_hint() == &"seal_cutters", "Seals use their own lesson and tool")
	_release_bag()
	var padlocked: Suitcase = _make_case(METAL_CASE, &"padlock")
	_interaction.pick_up_direct(padlocked)
	_check(_encountered(&"jit_padlock") and _hints.get_tool_hint() == &"lockpick", "Padlocks use their own lesson and tool")
	_check(_economy.equipment_available and not _encountered(&"dossier_and_shop"), "The shop is available before an arrival or tutorial")
	_economy.balance = 40
	_economy.balance_changed.emit(40)
	_check(_hints.must_defer(&"lockpick"), "40 CR triggers deferral for the 200 CR tool")
	await process_frame
	await process_frame
	var caption: RichTextLabel = _director.get_node("%TutorialMarkers/%SpotlightLabel")
	_check(caption.text.contains("200 CR · HAVE 40"), "The HUD shows cost and balance (%s)" % caption.text)
	_press_key(KEY_TAB)
	_check(_hud.is_tech_tree_open(), "Tab opens the upgrade shop from gameplay")
	_check(_encountered(&"dossier_and_shop"), "The very first Dossier visit adds the shop page to the manual")
	_check(dossier.get_active_tab() == &"tree" and dossier.get_tutorial_product_target(&"lockpick") == tab,
		"The first Dossier target is the tools tab")
	tab.pressed.emit()
	var card: Control = dossier.get_tutorial_product_target(&"lockpick")
	_check(dossier.get_active_tab() == &"catalog" and card not in [tab, order], "The tools tab points at the product card")
	dossier._on_node_selected(&"seal_cutters")
	await process_frame
	await process_frame
	_check(caption.text.contains("SEAL CUTTERS") and caption.text.contains("NEED 80 MORE CR"),
		"Selecting a different product moves the guide to that product and its current price")
	dossier._on_node_selected(&"lockpick")
	_check(order.disabled and dossier.get_tutorial_product_target(&"lockpick") == card, "The disabled order button is never highlighted")
	_economy.balance = 200
	_economy.balance_changed.emit(200)
	_check(not _hints.must_defer(&"lockpick") and dossier.get_tutorial_product_target(&"lockpick") == order,
		"Exact funds change the target to INSTALL")
	await process_frame
	await process_frame
	_check(caption.text.contains("CLICK INSTALL") and _director.get_node("%TutorialMarkers/%SpotlightShade").visible,
		"The live overlay highlights the actionable installation button")
	if capture:
		await create_timer(0.5).timeout
		await RenderingServer.frame_post_draw
		var shot: Error = root.get_texture().get_image().save_png("res://_DevTest/screenshots/verify_shop_install.png")
		_check(shot == OK, "Saves a screenshot of the Dossier install step")
	order.pressed.emit()
	_check(_economy.owns_equipment(&"lockpick") and dossier.get_tutorial_product_target(&"lockpick") != order,
		"An actual order buys the tool and clears the shop action")
	_hud.close_tech_tree()
	await dossier.closed
	await process_frame
	await process_frame
	_check(caption.text.contains("key_3.svg"), "The purchased lockpick highlights slot 3 (%s)" % caption.text)
	_release_bag()
	var second_padlock: Suitcase = _make_case(METAL_CASE, &"padlock")
	_interaction.pick_up_direct(second_padlock)
	_check(_hints.get_tool_focus(&"lockpick") == second_padlock.puzzle.get_node("%Padlock").targets[0],
		"A later bag receives a fresh marker on its own lock")
	var lock: BaggageLock = second_padlock.puzzle.get_node("%Padlock")
	lock.force_release()
	await create_timer(0.75).timeout
	_check(_hints.get_tool_hint() == &"", "The released padlock stops asking for its tool")


func _check_automation_and_shelf() -> void:
	await _new_shift()
	_economy.set_equipment_available(true)
	_economy.balance = 1000
	_check(_economy.purchase_equipment(&"turtle") and _encountered(&"jit_automation"),
		"The first automation purchase introduces the line")
	_economy.record_archived_luggage(3, 10)
	_check(_encountered(&"jit_shelf_comfort"), "The third cleared bag introduces the display shelf")
	await _new_shift()
	var rare: FindItem = FIND.instantiate() as FindItem
	_world.add_child(rare)
	rare.setup_item(FindItemRegistry.get_item_data(&"anomaly_detector"))
	_interaction.pick_up_direct(rare)
	_check(_encountered(&"jit_shelf_comfort") and not _director.get_node("%ShelfTimer").is_stopped(),
		"A secret find can introduce the shelf before the third bag")
	_release_bag()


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
		_check(_title() == "BAGGAGE INSPECTION", "The book explains how to unpack after reading the board")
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
	_check(manual != null and manual.pages.size() == 16, "The manual contains 16 steps")
	var videos: Array[String] = []
	var posters: Array[String] = []
	for page: TutorialPageData in manual.pages:
		_check(page.instructions_bbcode.split("\n").size() == 3, "%s has exactly three authored lines" % page.step_id)
		_check(page.preview_video is VideoStreamTheora and page.preview_video.resource_path not in videos, "%s has a unique OGV" % page.step_id)
		if page.preview_video != null:
			videos.append(page.preview_video.resource_path)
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
