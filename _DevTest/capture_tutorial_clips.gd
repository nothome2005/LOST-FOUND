extends SceneTree

## Records staged tutorials using the hangar, its props, and the production interaction effects.
## Run with --write-movie <path.avi> --fixed-fps 30 -- <clip number 1–8>.

const FIND: PackedScene = preload("res://scenes/items/find_item.tscn")
const METAL_CASE: PackedScene = preload("res://scenes/items/metal_case.tscn")
const SPINNER: PackedScene = preload("res://scenes/items/spinner_suitcase.tscn")
const TRUNK: PackedScene = preload("res://scenes/items/leather_trunk.tscn")

var _world: Node3D
var _bench: StaticBody3D
var _economy: DirectiveEconomy
var _hud: CanvasLayer
var _camera: Camera3D
var _tools: InspectionTools
var _operation: Node3D
var _cursor: Sprite2D
var _cursor_target: Node3D
var _input_cues: CanvasLayer
var _failed: bool = false


func _initialize() -> void:
	_record.call_deferred()


func _record() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var clip: int = int(args[0]) if not args.is_empty() else 1
	seed(842)
	_economy = root.get_node("Directives")
	var settings: GameSettings = root.get_node("Settings")
	settings.show_tutorial_hints = false
	settings.set_visual_style(&"original")
	var world_scene: PackedScene = load("res://scenes/world/main.tscn") as PackedScene
	_world = world_scene.instantiate() as Node3D
	root.add_child(_world)
	current_scene = _world
	_hud = _world.get_node("%HUD")
	_bench = _world.get_node("Hangar/%Workbench")
	_operation = _world.get_node("%SortingOperation")
	_camera = _world.get_node("Player/%Camera3D")
	_tools = _world.get_node("Player/%InspectionTools")
	_world.get_node("Player").set_physics_process(false)
	_world.get_node("Player/%Interaction").set_physics_process(false)
	_world.get_node("TutorialCoordinator").process_mode = Node.PROCESS_MODE_DISABLED
	_hud.set_process(false)
	_hud.set_debug_hud(false)
	_hud.hide()
	_input_cursor()
	await _wait(0.20)
	match clip:
		1: await _inspection()
		2: await _sorting()
		3: await _archive()
		4: await _dossier()
		5: await _uv()
		6: await _attachments()
		7: await _automation()
		8: await _comfort()
		_: _check(false, "Clip number must be 1 through 8.")
	quit(1 if _failed else 0)


func _inspection() -> void:
	var luggage: Suitcase = _starter_luggage()
	var slot: Marker3D = _bench.get("slot")
	var approach: Vector3 = Vector3(1.15, 1.56, 0.50)
	var board: Node3D = _world.get_node("Hangar/Equipment/ClaimsBoard")
	_view(approach, board.global_position + Vector3.UP * 1.6, 53.0)
	luggage.global_transform = Transform3D(slot.global_basis, Vector3(1.65, 1.08, 0.33))
	await _wait(0.44)
	await _pan(approach, slot.global_position + Vector3.UP * 0.08, 0.23)
	await _move(luggage, slot.global_position, 0.65)
	_dock(luggage)
	var inspection: Marker3D = luggage.inspection_view
	var settle: Tween = _world.create_tween().set_parallel()
	var inspection_pose: Transform3D = inspection.global_transform.looking_at(luggage.global_position + Vector3.UP * 0.16)
	settle.tween_property(_camera, "global_transform", inspection_pose, 0.42).set_trans(Tween.TRANS_SINE)
	settle.tween_property(_camera, "fov", 31.0, 0.42)
	await settle.finished
	var zipper: BaggageLock = luggage.opening.locks[0]
	_point_at(zipper.slider, &"zipper_held")
	var unzip: Tween = _world.create_tween()
	unzip.tween_method(zipper._set_zipper_progress, 0.0, 1.0, 1.21).set_trans(Tween.TRANS_SINE)
	await unzip.finished
	zipper.force_release()
	await _wait(0.22)
	var grip: Area3D = luggage.opening._get_all_lid_grips()[0]
	_point_at(grip, &"lid_held")
	var lift: Tween = _world.create_tween()
	lift.tween_method(luggage.opening._set_lid_progress, luggage.opening.get_lid_progress(), 1.0, 0.81)
	await lift.finished
	_point_at(null)
	await _wait(0.70)


func _sorting() -> void:
	var luggage: Suitcase = _starter_luggage()
	_dock(luggage)
	luggage.opening.auto_open(0.01, true)
	var board: StaticBody3D = _world.get_node("Hangar/Equipment/ClaimsBoard")
	var red: SortingTube = _bench.get_node("RedSortingTube")
	var green: SortingTube = _bench.get_node("GreenSortingTube")
	var eyes: Vector3 = Vector3(1.17, 1.65, 0.66)
	_view(eyes, board.global_position + Vector3.UP * 1.51, 37.0)
	await _wait(0.62)
	var finds: Array = luggage.get_compartment().live_items.values()
	_check(finds.size() == 3, "The sorting clip starts with all three starter items.")
	var sorting_view: Vector3 = (red.global_position + luggage.global_position) * 0.5 + Vector3.UP * 0.20
	var widen: Tween = _world.create_tween()
	widen.tween_property(_camera, "fov", 55.0, 0.42)
	await _pan(eyes, sorting_view, 0.42)
	for item: FindItem in finds:
		var tube: SortingTube = red if _economy.is_item_prohibited(item.item_id) else green
		await _sort_find(item, tube)
	_point_at(null)
	await _wait(1.05)


func _archive() -> void:
	var archive: ArchiveLiftSystem = _world.get_node("Hangar/Equipment/ArchiveLiftSystem")
	var cage: Vector3 = archive.archive_cage.global_position
	var button: RedButton = archive.trigger_button
	var luggage: Suitcase = _starter_luggage()
	luggage.get_compartment().contents_data.is_generated = true
	_dock(luggage)
	_check(luggage.opening.auto_open(0.01, true), "The empty suitcase opens on the real bench.")
	var player: CharacterBody3D = _world.get_node("%Player")
	var interaction: RayCast3D = player.get_node("%Interaction")
	_view(Vector3(1.30, 1.60, 0.34), luggage.global_position + Vector3.UP * 0.12, 56.0)
	player._begin_inspection(luggage)
	await _wait(0.34)
	_cue("LMB", "Hold and drag the lid shut")
	var grip: Area3D = luggage.opening.lid_grip
	_point_at(grip, &"lid")
	await _wait(0.40)
	var opening: BaggageOpening = luggage.opening
	_check(opening.begin_lid_drag(grip, grip.global_position), "The empty case lid can be grabbed.")
	_point_at(grip, &"lid_held")
	var drag: Tween = _world.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	drag.tween_method(_aim_lid_drag.bind(opening), 1.0, 0.0, 1.08)
	await drag.finished
	opening.end_lid_drag()
	_point_at(null)
	await _wait(0.40)
	_check(opening.can_carry(), "The case can be picked up after the lid shuts.")
	_cue("F", "Exit close-up")
	player._end_inspection(true)
	await _wait(0.60)
	_cue("E", "Pick up the closed case")
	await _wait(0.18)
	interaction.pick_up_direct(luggage)
	_check(interaction.held_item == luggage, "The player picked up the closed case.")
	await _wait(0.55)
	var eyes: Vector3 = cage + Vector3(-0.28, 1.54, 2.40)
	_view(eyes, cage + Vector3.UP * 0.50, 57.0)
	luggage.global_position = eyes + Vector3(0.0, -0.48, -0.91)
	_cue("RMB", "Toss the case into the cage")
	await _wait(0.32)
	var landing: Vector3 = cage + Vector3.UP * 0.22
	var toss: Vector3 = (landing - luggage.global_position) / 0.35 + Vector3.UP * 1.72
	interaction.carry_component.release_held_item()
	luggage.throw(toss, Vector3(0.0, 0.7, 0.0))
	await _wait(0.65)
	_check(archive.luggage_detector.overlaps_body(luggage), "The thrown case landed inside the lift cage.")
	_input_cues.hide()
	await _pan(eyes, button.global_position, 0.32)
	_view(button.global_position + Vector3(0.15, 0.10, 1.16), button.global_position, 37.0)
	_point_at(button, &"pointer")
	_cue("E", "Press the red button")
	await _wait(0.32)
	archive.animation_player.speed_scale = 4.0
	button.interact()
	await _wait(0.38)
	_point_at(null)
	_input_cues.hide()
	_view(eyes, cage + Vector3.UP * 0.27, 57.0)
	await _wait(1.78)


func _aim_lid_drag(progress: float, opening: BaggageOpening) -> void:
	var position_on_arc: float = progress * (opening._grip_arc.size() - 1)
	var segment: int = mini(floori(position_on_arc), opening._grip_arc.size() - 2)
	var point: Vector3 = opening._grip_arc[segment].lerp(opening._grip_arc[segment + 1], position_on_arc - segment)
	opening.aim_held_lid(_camera.global_position, point)


func _cue(key: String, action: String) -> void:
	if _input_cues == null:
		var cue_scene: PackedScene = load("res://_DevTest/tutorial_capture_cues.tscn")
		_input_cues = cue_scene.instantiate() as CanvasLayer
		root.add_child(_input_cues)
	_input_cues.get_node("%InputKey").text = key
	_input_cues.get_node("%InputAction").text = action
	_input_cues.show()


func _dossier() -> void:
	_economy.balance = 840
	_world.get_node("LandingSequence").emit_signal(&"sequence_finished")
	_hud.show()
	_view(Vector3(1.0, 1.61, 2.3), Vector3(3.2, 1.1, 0.25), 60.0)
	await _wait(0.55)
	_hud.open_tech_tree()
	var overlay: TechTreeOverlay = _hud.get("tech_tree_overlay")
	await _wait(0.62)
	overlay.get_node("%TabCatalogButton").emit_signal(&"pressed")
	await _wait(0.35)
	overlay._on_node_selected(&"uv_light")
	await _wait(0.45)
	overlay.get_node("%BuyButton").emit_signal(&"pressed")
	_check(_economy.owns_equipment(&"uv_light"), "Dossier purchase completed.")
	await _wait(0.82)
	_hud.close_tech_tree()
	await _wait(0.54)
	_tools.select_slot(0)
	await _wait(1.22)


func _uv() -> void:
	_install([&"uv_light"])
	var luggage: Suitcase = _find_case(TRUNK, &"uv")
	_dock(luggage)
	var lock: BaggageLock = luggage.opening.locks[0]
	for candidate: BaggageLock in luggage.opening.locks:
		if not candidate.dials.is_empty():
			lock = candidate
			break
	var clue: Node3D = luggage.puzzle.get_node("%Clue")
	var eyes: Vector3 = luggage.inspection_view.global_position
	_view(eyes, clue.global_position, 28.0)
	await _wait(0.24)
	_tools.toggle_uv()
	_tools.aim_uv_at(clue.global_position)
	await _wait(1.55)
	_tools.toggle_uv()
	await _pan(eyes, lock.global_position, 0.35)
	for i: int in range(3):
		var previous: int = posmod(lock.combination[i] - 1, 10)
		lock._dial_steps[i] = previous
		lock.dials[i].rotation.x = previous * TAU / 10.0
	for i: int in range(3):
		_point_at(lock.targets[i], &"dial_held")
		lock.operate(lock.targets[i])
		await _wait(0.44)
	_point_at(null)
	_check(lock.is_released(), "The dials released the actual lock.")
	await _wait(1.08)


func _attachments() -> void:
	_install([&"seal_cutters", &"lockpick"])
	_hud.show()
	var sealed: Suitcase = _find_case(METAL_CASE, &"seal")
	_dock(sealed)
	var seal: BaggageLock = sealed.puzzle.get_node("%Seal")
	_view(sealed.inspection_view.global_position, seal.global_position, 33.0)
	_tools.select_slot(1)
	_tools.aim_uv_at(seal.global_position)
	_point_at(seal.targets[0], &"latch")
	await _wait(0.95)
	_check(seal.apply_inspection_tool(&"seal_cutters", seal.targets[0]), "Seal cutters accepted.")
	_tools.play_tool_action(&"seal_cutters")
	await _wait(1.05)
	sealed.free()
	var padlocked: Suitcase = _find_case(METAL_CASE, &"padlock")
	_dock(padlocked)
	var lock: BaggageLock = padlocked.puzzle.get_node("%Padlock")
	_view(padlocked.inspection_view.global_position, lock.global_position, 33.0)
	_tools.select_slot(2)
	_tools.aim_uv_at(lock.global_position)
	_point_at(lock.targets[0], &"latch")
	await _wait(0.48)
	_point_at(null)
	var check: LockpickSkillCheck = get_first_node_in_group(&"lockpick_skill_check")
	check.min_sweep_speed_deg = 380.0
	check.max_sweep_speed_deg = 380.0
	check.min_checks = 1
	check.max_checks = 1
	check.mid_sweep_change_chance = 0.0
	_check(lock.apply_inspection_tool(&"lockpick", lock.targets[0]), "Lockpick check started.")
	var deadline: int = 32
	while check.is_active() and deadline > 0:
		await process_frame
		deadline -= 1
		if check._armed and fposmod(check._needle_deg - check._zone_start_deg, 360.0) <= check._current_zone_span_deg:
			check.attempt_hit()
	await _wait(1.07)
	_check(lock.is_released(), "The reaction check released the padlock.")


func _automation() -> void:
	_install([&"turtle", &"conveyor", &"scanner", &"fast_motor"])
	_operation.get_node("DispatchTimer").stop()
	var line: SortingConveyor = _operation.get_node("%Conveyor")
	var turtle: BaggageTurtle = _operation.get_node("%BaggageTurtle")
	var drop: Marker3D = _operation.get_node("%TurtleConveyorDrop")
	var bag: Suitcase = _new_case(SPINNER)
	turtle.global_position = drop.global_position
	bag.global_position = turtle.global_position + Vector3.UP * 0.70
	turtle.load_bag(bag)
	var eyes: Vector3 = Vector3(0.65, 1.85, 2.40)
	_view(eyes, Vector3(-1.50, 0.66, 1.25), 63.0)
	await _wait(1.22)
	_operation._on_turtle_unload()
	await _wait(0.29)
	await _pan(eyes, Vector3(-2.18, 0.98, -0.88), 0.55)
	await _wait(0.95)
	var slot: Marker3D = _bench.get("slot")
	_view(Vector3(1.12, 1.65, 0.28), slot.global_position, 58.0)
	var tray: IntakeTray = get_first_node_in_group(&"intake_tray")
	var staged: Suitcase = _new_case(METAL_CASE)
	tray.enqueue(staged)
	await _wait(0.36)
	_check(_operation.summon_next_bag_to_workbench(), "A staged conveyor bag was summoned.")
	await _wait(1.15)


func _comfort() -> void:
	_install([&"coffee_maker", &"tape_player"])
	var shelf: DisplayShelf = _world.get_node("Hangar/Equipment/DisplayShelf")
	var item: FindItem = _new_find(&"anomaly_detector")
	var eyes: Vector3 = shelf.global_position + Vector3(0.20, 1.50, 1.46)
	var target: Vector3 = shelf.global_position + Vector3(0.02, 1.07, 0.11)
	_view(eyes, target, 52.0)
	item.global_position = eyes + Vector3(0.0, -0.33, -0.53)
	await _wait(0.45)
	await _move(item, target, 0.75)
	_check(shelf.place_item(item, Transform3D(Basis.IDENTITY, target)), "The rare find fit on the shelf.")
	await _wait(0.80)
	var coffee: AutomationStation = _operation.get_node("CoffeeMaker")
	var tape: AutomationStation = _operation.get_node("TapeDeck")
	_view(coffee.global_position + Vector3(-1.12, 1.32, 0.65), coffee.global_position + Vector3.UP * 0.65, 51.0)
	coffee.toggle_door()
	await _wait(0.72)
	_view(tape.global_position + Vector3(-0.81, 0.55, 0.47), tape.global_position + Vector3.UP * 0.07, 47.0)
	tape.toggle_door()
	await _wait(1.30)


func _starter_luggage() -> Suitcase:
	var pile_case: PileBag = _world.get_node("Baggage/StarterCase")
	var luggage: Suitcase = pile_case.prepare_live() as Suitcase
	pile_case.queue_free()
	luggage.freeze = true
	return luggage


func _new_case(scene: PackedScene, shipment_seed: int = 0) -> Suitcase:
	var luggage: Suitcase = scene.instantiate() as Suitcase
	luggage.shipment_seed = shipment_seed
	_world.add_child(luggage)
	luggage.freeze = true
	return luggage


func _find_case(scene: PackedScene, puzzle: StringName) -> Suitcase:
	for sample: int in range(1, 100):
		var luggage: Suitcase = _new_case(scene, sample)
		var matched: bool = false
		match puzzle:
			&"uv": matched = luggage.puzzle.has_uv_clue()
			&"seal": matched = luggage.puzzle.get_node("%Seal").visible
			&"padlock": matched = luggage.puzzle.get_node("%Padlock").visible
		if matched:
			return luggage
		luggage.free()
	_check(false, "A shipment seed was required for " + String(puzzle))
	return null


func _dock(luggage: Suitcase) -> void:
	_check(_bench.place_item(luggage), "The real workbench accepted the bag.")


func _new_find(id: StringName) -> FindItem:
	var item: FindItem = FIND.instantiate() as FindItem
	_world.add_child(item)
	item.setup_item(FindItemRegistry.get_item_data(id))
	item.freeze = true
	return item


func _sort_find(item: FindItem, tube: SortingTube) -> void:
	_point_at(item, &"pointer")
	await _move(item, tube.global_position + Vector3.UP * 0.39, 0.54)
	_check(tube.suck_item(item), "The actual sorting tube accepted the find.")
	await _wait(0.30)


func _install(ids: Array[StringName]) -> void:
	_economy.set_equipment_available(true)
	_economy.balance = 20000
	for id: StringName in ids:
		_check(_economy.purchase_equipment(id), "Installed " + String(id))


func _view(eyes: Vector3, target: Vector3, fov: float) -> void:
	_camera.global_transform = Transform3D(Basis.IDENTITY, eyes).looking_at(target)
	_camera.fov = fov


func _pan(eyes: Vector3, target: Vector3, duration: float) -> void:
	var tween: Tween = _world.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(_camera, "global_transform", Transform3D(Basis.IDENTITY, eyes).looking_at(target), duration)
	await tween.finished


func _move(object: Node3D, target: Vector3, duration: float) -> void:
	var tween: Tween = _world.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(object, "global_position", target, duration)
	await tween.finished


func _input_cursor() -> void:
	var overlay: CanvasLayer = CanvasLayer.new()
	overlay.layer = 5
	root.add_child(overlay)
	_cursor = Sprite2D.new()
	_cursor.hide()
	overlay.add_child(_cursor)
	process_frame.connect(_update_cursor)


func _point_at(target: Node3D, icon: StringName = &"pointer") -> void:
	_cursor_target = target
	_cursor.texture = load("res://assets/textures/cursors/%s.svg" % icon) if target != null else null
	_cursor.visible = target != null


func _update_cursor() -> void:
	if paused:
		_world.set_paused(false)
		_hud.pause_overlay.hide()
	if is_instance_valid(_cursor_target):
		var point: Vector2 = _camera.unproject_position(_cursor_target.global_position)
		_cursor.position = point


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failed = true
		printerr("CAPTURE: " + message)
