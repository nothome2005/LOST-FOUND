extends SceneTree

## Records staged tutorials using the hangar, its props, and the production interaction effects.
## Run with --write-movie <path.avi> --fixed-fps 30 -- <clip number 1–16>.

const FIND: PackedScene = preload("res://scenes/items/find_item.tscn")
const METAL_CASE: PackedScene = preload("res://scenes/items/metal_case.tscn")
const SPINNER: PackedScene = preload("res://scenes/items/spinner_suitcase.tscn")
const TRUNK: PackedScene = preload("res://scenes/items/leather_trunk.tscn")
const DUFFEL: PackedScene = preload("res://scenes/items/travel_duffel.tscn")
const CUES: PackedScene = preload("res://_DevTest/tutorial_capture_cues.tscn")

var _world: Node3D
var _bench: StaticBody3D
var _economy: DirectiveEconomy
var _hud: CanvasLayer
var _camera: Camera3D
var _tools: InspectionTools
var _operation: Node3D
var _cursor: Sprite2D
var _cursor_target: Node3D
var _ui_target: Control
var _input_cues: CanvasLayer
var _target_frame: Panel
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
	_economy.achievement_unlocked.disconnect(Callable(_hud, &"_on_achievement_unlocked"))
	_economy.notification_posted.disconnect(Callable(_hud, &"_on_directives_notification"))
	var interaction: RayCast3D = _world.get_node("Player/%Interaction")
	interaction.disconnect(&"context_changed", Callable(_hud, &"show_context"))
	_hud.hide()
	_input_cursor()
	await _wait(0.20)
	match clip:
		1: await _inspection()
		2: await _sorting()
		3: await _archive()
		4: await _dossier()
		5: await _fines()
		6: await _latches()
		7: await _dials()
		8: await _uv()
		9: await _seal()
		10: await _padlock()
		11: await _defer_bag()
		12: await _automation()
		13: await _comfort()
		14: await _close_case()
		15: await _leave_bench()
		16: await _launch_lift()
		_: _check(false, "Clip number must be 1 through 16.")
	quit(1 if _failed else 0)


func _inspection() -> void:
	var luggage: Suitcase = _starter_luggage()
	var slot: Marker3D = _bench.get("slot")
	var approach: Vector3 = Vector3(1.15, 1.56, 0.50)
	luggage.global_transform = Transform3D(slot.global_basis, Vector3(1.65, 1.08, 0.33))
	_view(approach, slot.global_position + Vector3.UP * 0.08, 53.0)
	_cue("E", "SET CASE ON BENCH")
	_point_at(slot)
	await _wait(0.54)
	await _move(luggage, slot.global_position, 0.65)
	_dock(luggage)
	var inspection: Marker3D = luggage.inspection_view
	var settle: Tween = _world.create_tween().set_parallel()
	var inspection_pose: Transform3D = inspection.global_transform.looking_at(luggage.global_position + Vector3.UP * 0.16)
	settle.tween_property(_camera, "global_transform", inspection_pose, 0.42).set_trans(Tween.TRANS_SINE)
	settle.tween_property(_camera, "fov", 31.0, 0.42)
	await settle.finished
	var zipper: BaggageLock = luggage.opening.locks[0]
	_cue("LMB", "DRAG ZIPPER")
	_point_at(zipper.slider, &"zipper_held")
	var unzip: Tween = _world.create_tween()
	unzip.tween_method(zipper._set_zipper_progress, 0.0, 1.0, 1.21).set_trans(Tween.TRANS_SINE)
	await unzip.finished
	zipper.force_release()
	await _wait(0.22)
	var grip: Area3D = luggage.opening._get_all_lid_grips()[0]
	_cue("LMB", "LIFT THE LID")
	_point_at(grip, &"lid_held")
	var lift: Tween = _world.create_tween()
	lift.tween_method(luggage.opening._set_lid_progress, luggage.opening.get_lid_progress(), 1.0, 0.81)
	await lift.finished
	_point_at(null)
	_badge("✓ CASE OPEN", Color.PALE_GREEN)
	await _wait(0.70)


func _sorting() -> void:
	var luggage: Suitcase = _starter_luggage()
	_dock(luggage)
	luggage.opening.auto_open(0.01, true)
	var board: ClaimsBoard = _world.get_node("Hangar/Equipment/ClaimsBoard")
	var red: SortingTube = _bench.get_node("RedSortingTube")
	var green: SortingTube = _bench.get_node("GreenSortingTube")
	var eyes: Vector3 = Vector3(1.17, 1.65, 0.66)
	_view(eyes, board.global_position + Vector3.UP * 1.51, 37.0)
	_point_at(board.get_tutorial_portrait())
	_cue("E", "MATCH THE BOARD")
	await _wait(0.62)
	var finds: Array = luggage.get_compartment().live_items.values()
	_check(finds.size() == 3, "The sorting clip starts with all three starter items.")
	var sorting_view: Vector3 = (red.global_position + luggage.global_position) * 0.5 + Vector3.UP * 0.20
	var widen: Tween = _world.create_tween()
	widen.tween_property(_camera, "fov", 55.0, 0.42)
	await _pan(eyes, sorting_view, 0.42)
	finds.sort_custom(func(a: FindItem, b: FindItem) -> bool:
		return _economy.is_item_prohibited(a.item_id) and not _economy.is_item_prohibited(b.item_id))
	for item: FindItem in finds:
		var banned: bool = _economy.is_item_prohibited(item.item_id)
		var tube: SortingTube = red if banned else green
		_cue("E", "BANNED → RED TUBE" if banned else "LEGAL → GREEN TUBE")
		var balance_before: int = _economy.balance
		await _sort_find(item, tube)
		_point_at(tube.get_intake_target())
		_badge("✓ +%d CR" % (_economy.balance - balance_before), Color.PALE_GREEN)
		await _wait(0.18)
	_point_at(null)
	await _wait(1.05)


func _archive() -> void:
	var archive: ArchiveLiftSystem = _archive_lift()
	var cage: Vector3 = archive.archive_cage.global_position
	var luggage: Suitcase = _starter_luggage()
	var eyes: Vector3 = cage + Vector3(-0.28, 1.54, 2.40)
	_view(eyes, cage + Vector3.UP * 0.46, 53.0)
	var cases: Array[Suitcase] = [luggage, _new_case(METAL_CASE), _new_case(DUFFEL)]
	var offsets: Array[float] = [-0.38, 0.31, -0.02]
	for i: int in range(cases.size()):
		var bag: Suitcase = cases[i]
		bag.get_compartment().contents_data.is_generated = true
		bag.global_transform = Transform3D(Basis(Vector3.UP, i * 0.35), cage + Vector3(offsets[i], 0.76 + i * 0.12, 1.48))
		var landing: Vector3 = cage + Vector3(offsets[i], 0.40 + i * 0.10, 0.0)
		_point_at(bag)
		_cue("RMB", "TOSS IN CAGE")
		await _wait(0.65)
		bag.throw((landing - bag.global_position) / 0.34 + Vector3.UP * 1.7, Vector3(0.1, 0.4, 0.0))
		await _wait(0.85)
		_badge("1 BAG IN CAGE" if i == 0 else "%d BAGS · ONE CYCLE" % (i + 1), Color.WHEAT)
	for bag: Suitcase in cases:
		_check(archive.luggage_detector.overlaps_body(bag), "Each thrown case landed in the same cage.")
	_point_at(null)
	_badge("✓ 3 BAGS IN ONE CAGE", Color.PALE_GREEN)
	await _wait(1.6)


func _close_case() -> void:
	var luggage: Suitcase = _starter_luggage()
	luggage.get_compartment().contents_data.is_generated = true
	_dock(luggage)
	var opened: bool = await luggage.opening.auto_open(0.01, true)
	_check(opened, "The empty starter opens on the real bench.")
	_view(Vector3(1.30, 1.60, 0.34), luggage.global_position + Vector3.UP * 0.12, 56.0)
	var opening: BaggageOpening = luggage.opening
	var grip: Area3D = opening.lid_grip
	_cue("LMB", "HOLD THE EDGE OF THE LID")
	_point_at(grip, &"lid")
	await _wait(1.40)
	_check(opening.begin_lid_drag(grip, grip.global_position), "The empty lid can be grabbed.")
	_point_at(grip, &"lid_held")
	_cue("LMB", "DRAG ALL THE WAY DOWN")
	var drag: Tween = _world.create_tween().set_trans(Tween.TRANS_SINE)
	drag.tween_method(_aim_lid_drag.bind(opening), 1.0, 0.0, 2.0)
	await drag.finished
	await opening.end_lid_drag()
	_check(opening.can_carry(), "The lid is shut and the case can be picked up.")
	_point_at(null)
	_hide_cue()
	_badge("✓ LID CLOSED", Color.PALE_GREEN)
	await _wait(1.9)


func _leave_bench() -> void:
	var luggage: Suitcase = _starter_luggage()
	_dock(luggage)
	var player: CharacterBody3D = _world.get_node("%Player")
	player.global_position = Vector3(1.25, 0.05, 0.40)
	var eyes: Vector3 = player.global_position + Vector3.UP * 1.55
	_view(eyes, luggage.global_position + Vector3.UP * 0.13, 65.0)
	player.inspection_transition = 0.95
	player._begin_inspection(luggage)
	await player.get("_view_tween").finished
	_cue("F", "EXIT BENCH VIEW")
	_badge("BENCH CLOSE-UP")
	await _wait(1.6)
	_badge("")
	var leave: InputEventAction = InputEventAction.new()
	leave.action = &"inspect_baggage"
	leave.pressed = true
	root.push_input(leave)
	_check(not player.is_inspecting(), "F leaves the close-up.")
	await _wait(1.05)
	_badge("✓ WALKING VIEW", Color.PALE_GREEN)
	_cue("F", "PRESS AGAIN TO INSPECT")
	await _wait(2.7)


func _launch_lift() -> void:
	var archive: ArchiveLiftSystem = _archive_lift()
	var cage: Vector3 = archive.archive_cage.global_position
	var button: RedButton = archive.trigger_button
	var luggage: Suitcase = _starter_luggage()
	luggage.get_compartment().contents_data.is_generated = true
	luggage.place(Transform3D(Basis.IDENTITY, cage + Vector3.UP * 0.35))
	var eyes: Vector3 = cage + Vector3(-0.28, 1.54, 2.40)
	_view(eyes, cage + Vector3.UP * 0.40, 53.0)
	_badge("BAGS READY TO SEND")
	await _wait(0.9)
	_view(button.global_position + Vector3(0.15, 0.1, 1.16), button.global_position, 38.0)
	_point_at(button)
	_badge("")
	_cue("E", "PRESS THE RED LIFT BUTTON")
	await _wait(1.3)
	archive.animation_player.speed_scale = 3.5
	button.interact()
	_check(archive.is_active, "The red button starts the loaded lift.")
	await _wait(0.25)
	_point_at(null)
	_hide_cue()
	_view(eyes, cage + Vector3.UP * 0.14, 53.0)
	_badge("✓ LIFT STARTED", Color.PALE_GREEN)
	await _wait(3.2)



func _archive_lift() -> ArchiveLiftSystem:
	return _world.get_node("Hangar/Equipment/ArchiveLiftSystem") as ArchiveLiftSystem


func _aim_lid_drag(progress: float, opening: BaggageOpening) -> void:
	var position_on_arc: float = progress * (opening._grip_arc.size() - 1)
	var segment: int = mini(floori(position_on_arc), opening._grip_arc.size() - 2)
	var point: Vector3 = opening._grip_arc[segment].lerp(opening._grip_arc[segment + 1], position_on_arc - segment)
	opening.aim_held_lid(_camera.global_position, point)


func _cue(key: String, action: String) -> void:
	_input_cues.get_node("%InputKey").text = key
	_input_cues.get_node("%InputAction").text = action
	_input_cues.get_node("%Position").show()


func _hide_cue() -> void:
	_input_cues.get_node("%Position").hide()


func _badge(caption: String, color: Color = Color.WHEAT) -> void:
	var label: Label = _input_cues.get_node("%OutcomeText")
	label.text = caption
	label.add_theme_color_override(&"font_color", color)
	_input_cues.get_node("%Outcome").visible = not caption.is_empty()


func _dossier() -> void:
	_economy.balance = 840
	_economy.balance_changed.emit(_economy.balance)
	_view(Vector3(1.0, 1.61, 2.3), Vector3(3.2, 1.1, 0.25), 60.0)
	await _shop_order(&"uv_light", true)
	_tools.select_slot(0)
	_focus_ui(_hud.get_tutorial_target(&"uv_light"))
	_cue("1 / Q", "EQUIP YOUR TOOL")
	await _wait(1.45)


func _shop_order(tool: StringName, explain_tabs: bool = false) -> void:
	var product: EquipmentProduct = DirectiveEconomy.EQUIPMENT_CATALOG.find_product(tool)
	_economy.set_equipment_available(true)
	_hud.show()
	_point_at(null)
	_focus_ui(_hud.get_tutorial_target(&"dossier"))
	_cue("TAB", "OPEN THE UPGRADE SHOP")
	await _wait(0.96 if explain_tabs else 0.28)
	_hud.open_tech_tree()
	var overlay: TechTreeOverlay = _hud.get("tech_tree_overlay")
	var tab: Button = overlay.get_node("%TabCatalogButton")
	_focus_ui(tab)
	_cue("02", "TOOLS & AMENITIES")
	if explain_tabs:
		_badge("01 · AUTOMATION TREE")
	await _wait(1.12 if explain_tabs else 0.34)
	_badge("")
	tab.pressed.emit()
	_focus_ui(overlay.get_tutorial_product_target(tool))
	_cue("LMB", "SELECT " + _tool_short_name(tool))
	await _wait(1.25 if explain_tabs else 0.25)
	overlay._on_node_selected(tool)
	var order: Button = overlay.get_node("%BuyButton")
	_focus_ui(order)
	_cue("LMB", "CLICK INSTALL · %d CR" % product.price)
	await _wait(1.17 if explain_tabs else 0.24)
	order.pressed.emit()
	_check(_economy.owns_equipment(tool), "Dossier ordered " + String(tool))
	_badge("✓ INSTALLED", Color.PALE_GREEN)
	await _wait(1.05 if explain_tabs else 0.23)
	_focus_ui(null)
	_hud.close_tech_tree()
	await overlay.closed
	_badge("")


func _tool_short_name(tool: StringName) -> String:
	match tool:
		&"uv_light": return "UV LAMP"
		&"seal_cutters": return "SEAL CUTTERS"
		&"lockpick": return "LOCKPICK"
	return "DIAL DECODER"


func _fines() -> void:
	_hud.show()
	_economy.balance = 180
	_economy.balance_changed.emit(_economy.balance)
	_economy.sorting_streak = 25
	_economy.sorting_streak_changed.emit(25, 2.0)
	var green: SortingTube = _bench.get_node("GreenSortingTube")
	var eyes: Vector3 = green.global_position + Vector3(-0.22, 0.73, 1.36)
	_view(eyes, green.global_position + Vector3.UP * 0.23, 43.0)
	var banned: FindItem = _new_find(&"wristwatch")
	banned.global_position = green.global_position + Vector3(0.0, 0.48, 0.32)
	_cue("E", "WRONG TUBE")
	var before: int = _economy.balance
	await _sort_find(banned, green, 0.29)
	_badge("✗ -%d CR · STREAK RESET" % (before - _economy.balance), Color.LIGHT_SALMON)
	await _wait(0.48)
	before = _economy.balance
	var again: FindItem = _new_find(&"wristwatch")
	again.global_position = green.global_position + Vector3(0.0, 0.43, 0.24)
	await _sort_find(again, green, 0.21)
	_badge("✗ -%d CR · REPEAT FINE" % (before - _economy.balance), Color.LIGHT_SALMON)
	await _wait(0.37)
	var archive: ArchiveLiftSystem = _archive_lift()
	var cage: Vector3 = archive.archive_cage.global_position
	var leaking: Suitcase = _starter_luggage()
	leaking.global_position = cage + Vector3.UP * 0.42
	leaking.freeze = false
	leaking.get_manifest()
	_view(cage + Vector3(-0.28, 1.54, 2.40), cage + Vector3.UP * 0.31, 48.0)
	_point_at(leaking)
	_cue("E", "CHECK BAGS BEFORE ARCHIVING")
	await _wait(0.21)
	before = _economy.balance
	archive.animation_player.speed_scale = 18.0
	archive.trigger_button.interact()
	for frame: int in range(20):
		if _economy.balance < before:
			break
		await process_frame
	_check(before - _economy.balance == 40, "The lift fined the leaked starter contraband.")
	_badge("✗ -%d CR · ARCHIVE FINE" % (before - _economy.balance), Color.LIGHT_SALMON)
	await _wait(0.35)
	_economy.sorting_streak = 11
	_view(eyes, green.global_position + Vector3.UP * 0.23, 43.0)
	var legal: FindItem = _new_find(&"travel_mug")
	legal.global_position = green.global_position + Vector3(0.0, 0.48, 0.28)
	_cue("E", "REBUILD WITH CLEAN SORTS")
	_badge("")
	await _sort_find(legal, green, 0.24)
	_badge("✓ ×%.1f STREAK" % _economy.get_sorting_streak_multiplier(), Color.PALE_GREEN)
	_point_at(green.get_intake_target())
	await _wait(0.65)


func _latches() -> void:
	var luggage: Suitcase = _new_case(METAL_CASE)
	_dock(luggage)
	var locks: Array[BaggageLock] = luggage.opening.locks
	var eyes: Vector3 = luggage.inspection_view.global_position
	_view(eyes, luggage.global_position + Vector3.UP * 0.21, 29.0)
	for lock: BaggageLock in locks:
		_point_at(lock.targets[0], &"latch")
		_cue("LMB", "RELEASE LEFT LATCH" if lock == locks[0] else "RELEASE RIGHT LATCH")
		await _wait(0.63)
		lock.operate(lock.targets[0])
		await _wait(0.54)
	var grip: Area3D = luggage.opening.lid_grip
	_point_at(grip, &"lid_held")
	_cue("LMB", "PULL LID OPEN")
	var lift: Tween = _world.create_tween()
	lift.tween_method(luggage.opening._set_lid_progress, luggage.opening.get_lid_progress(), 1.0, 0.64)
	await lift.finished
	_badge("✓ BOTH LATCHES RELEASED", Color.PALE_GREEN)
	await _wait(1.31)


func _dials() -> void:
	var puzzles: Array[StringName] = [&"tag", &"math", &"wear"]
	var labels: Array[String] = ["READ THE TAG", "SOLVE THE MATH", "LOOK FOR WORN DIGITS"]
	for i: int in range(puzzles.size()):
		var luggage: Suitcase = _find_case(TRUNK, puzzles[i])
		_dock(luggage)
		var lock: BaggageLock = _dial_lock(luggage)
		var clue: Label3D = luggage.puzzle.get_node("%Clue")
		var focus: Node3D = lock if i == 2 else clue
		_view(luggage.inspection_view.global_position, focus.global_position, 24.0)
		_point_at(focus)
		_cue("LMB", labels[i])
		_badge(clue.text.replace("\n", " · ") if i < 2 else "")
		await _wait(0.73)
		if i < 2:
			luggage.picked_up.emit()
			luggage.free()
			continue
		await _enter_dials(lock)
		_badge("✓ CODE ACCEPTED", Color.PALE_GREEN)
		await _wait(0.31)
		_install([&"decoder"])
		_tools.select_slot(3)
		_hud.show()
		_focus_ui(_hud.get_tutorial_target(&"decoder"))
		_cue("4", "DIAL DECODER · 420 CR")
		await _wait(1.02)


func _uv() -> void:
	_economy.balance = 360
	var luggage: Suitcase = _find_case(TRUNK, &"uv")
	_dock(luggage)
	var lock: BaggageLock = _dial_lock(luggage)
	var clue: Node3D = luggage.puzzle.get_uv_clue_target()
	var eyes: Vector3 = luggage.inspection_view.global_position
	_view(eyes, clue.global_position, 27.0)
	_cue("TAB", "UV LAMP · 160 CR")
	await _wait(0.24)
	await _shop_order(&"uv_light")
	_point_at(clue)
	_cue("V / 1", "REVEAL THE HIDDEN CODE")
	_tools.toggle_uv()
	_tools.aim_uv_at(clue.global_position)
	await _wait(0.66)
	_check(luggage.puzzle.has_revealed_uv_clue(), "The UV beam made the clue visible.")
	await _pan(eyes, lock.global_position, 0.18)
	await _enter_dials(lock)
	_badge("✓ LOCK OPEN", Color.PALE_GREEN)
	await _wait(0.55)


func _enter_dials(lock: BaggageLock) -> void:
	_cue("LMB", "SPIN EACH DIAL")
	for i: int in range(3):
		var previous: int = posmod(lock.combination[i] - 1, 10)
		lock._dial_steps[i] = previous
		lock.dials[i].rotation.x = previous * TAU / 10.0
	for i: int in range(3):
		_point_at(lock.targets[i], &"dial_held")
		lock.operate(lock.targets[i])
		await _wait(0.20)
	await _wait(0.20)
	_check(lock.is_released() or lock.is_releasing(), "The entered combination unlocked the case.")


func _dial_lock(luggage: Suitcase) -> BaggageLock:
	for lock: BaggageLock in luggage.opening.locks:
		if not lock.dials.is_empty():
			return lock
	return null


func _seal() -> void:
	_economy.balance = 360
	var luggage: Suitcase = _find_case(METAL_CASE, &"seal")
	_dock(luggage)
	var seal: BaggageLock = luggage.puzzle.get_node("%Seal")
	_view(luggage.inspection_view.global_position, seal.global_position, 25.0)
	_point_at(seal.targets[0], &"latch")
	_cue("TAB", "SEAL CUTTERS · 120 CR")
	await _wait(0.32)
	await _shop_order(&"seal_cutters")
	_tools.select_slot(1)
	_tools.aim_uv_at(seal.global_position)
	_point_at(seal.targets[0], &"latch")
	_cue("2 / Q", "EQUIP SEAL CUTTERS")
	await _wait(0.45)
	_cue("LMB", "CUT THE SEAL")
	_check(seal.apply_inspection_tool(&"seal_cutters", seal.targets[0]), "Seal cutters accepted.")
	_tools.play_tool_action(&"seal_cutters")
	await _wait(0.47)
	_badge("✓ SEAL CUT", Color.PALE_GREEN)
	_point_at(null)
	await _wait(1.10)


func _padlock() -> void:
	_economy.balance = 360
	var luggage: Suitcase = _find_case(METAL_CASE, &"padlock")
	_dock(luggage)
	var lock: BaggageLock = luggage.puzzle.get_node("%Padlock")
	_view(luggage.inspection_view.global_position, lock.global_position, 25.0)
	_point_at(lock.targets[0], &"latch")
	_cue("TAB", "LOCKPICK · 200 CR")
	await _wait(0.29)
	await _shop_order(&"lockpick")
	await _pick_lock(lock)
	await _wait(0.67)


func _pick_lock(lock: BaggageLock) -> void:
	_tools.select_slot(2)
	_tools.aim_uv_at(lock.global_position)
	_point_at(lock.targets[0], &"latch")
	_cue("3", "EQUIP LOCKPICK · CLICK LOCK")
	await _wait(0.31)
	_point_at(null)
	var check: LockpickSkillCheck = get_first_node_in_group(&"lockpick_skill_check")
	check.ring_radius = 118.0
	var panel: Control = check.get_node("%DialPanel")
	panel.custom_minimum_size = Vector2(285.0, 285.0)
	check.min_sweep_speed_deg = 215.0
	check.max_sweep_speed_deg = 215.0
	check.min_checks = 1
	check.max_checks = 1
	check.reverse_direction_chance = 0.0
	check.mid_sweep_change_chance = 0.0
	_check(lock.apply_inspection_tool(&"lockpick", lock.targets[0]), "Lockpick check started.")
	check._zone_start_deg = fposmod(check._needle_deg + 172.0, 360.0)
	_cue("SPACE", "HIT THE BRIGHT SECTOR")
	for frame: int in range(38):
		if not check.is_active():
			break
		await process_frame
		if check._armed and fposmod(check._needle_deg - check._zone_start_deg, 360.0) <= check._current_zone_span_deg:
			check.attempt_hit()
	await _wait(0.25)
	_check(lock.is_released() or lock.is_releasing(), "The reaction check released the padlock.")
	_badge("✓ PADLOCK RELEASED", Color.PALE_GREEN)


func _defer_bag() -> void:
	_economy.set_equipment_available(true)
	_economy.balance = 40
	_economy.balance_changed.emit(40)
	_hud.show()
	var luggage: Suitcase = _find_case(METAL_CASE, &"padlock")
	var slot: Marker3D = _bench.get("slot")
	var eyes: Vector3 = Vector3(1.14, 1.66, 0.58)
	var aside: Vector3 = Vector3(0.80, 0.17, -0.15)
	_view(eyes, aside + Vector3.UP * 0.41, 48.0)
	luggage.global_position = eyes.lerp(aside, 0.53)
	var lock: BaggageLock = luggage.puzzle.get_node("%Padlock")
	var interaction: RayCast3D = _world.get_node("Player/%Interaction")
	interaction.pick_up_direct(luggage)
	luggage.cancel_pickup_tween()
	luggage.global_transform = Transform3D(Basis.IDENTITY, eyes.lerp(aside, 0.56) - Vector3.BACK * 0.24)
	_view(eyes, lock.global_position, 50.0)
	_point_at(lock)
	_badge("NEED 200 CR · HAVE 40 CR", Color.LIGHT_SALMON)
	_cue("RMB", "SET THE LOCKED BAG ASIDE")
	await _wait(0.64)
	interaction.carry_component.release_held_item()
	luggage.throw((aside - luggage.global_position) / 0.35 + Vector3.UP, Vector3.ZERO)
	await _pan(eyes, aside, 0.35)
	var simple: Suitcase = _starter_luggage()
	_dock(simple)
	await simple.opening.auto_open(0.01, true)
	var green: SortingTube = _bench.get_node("GreenSortingTube")
	_view(eyes, slot.global_position.lerp(green.global_position, 0.5) + Vector3.UP * 0.19, 53.0)
	_badge("")
	_cue("E", "SORT EASY BAGS FOR CR")
	var legal: FindItem = simple.get_compartment().live_items.get(&"travel_mug")
	await _sort_find(legal, green, 0.31)
	_badge("✓ +%d CR" % (_economy.balance - 40), Color.PALE_GREEN)
	await _wait(0.20)
	# Jump ahead to the same shift after several more easy bags.
	_economy.balance = 215
	_economy.balance_changed.emit(215)
	await _shop_order(&"lockpick")
	_view(eyes, luggage.global_position + Vector3.UP * 0.14, 47.0)
	_point_at(lock)
	_badge("✓ LOCKPICK READY", Color.PALE_GREEN)
	_cue("E", "RETURN TO THE SAME BAG")
	await _wait(0.67)


func _automation() -> void:
	_install([&"turtle", &"conveyor", &"scanner", &"fast_motor"])
	_operation.get_node("DispatchTimer").stop()
	var turtle: BaggageTurtle = _operation.get_node("%BaggageTurtle")
	var drop: Marker3D = _operation.get_node("%TurtleConveyorDrop")
	var bag: Suitcase = _new_case(SPINNER)
	turtle.global_position = drop.global_position
	bag.global_position = turtle.global_position + Vector3.UP * 0.70
	turtle.load_bag(bag)
	var eyes: Vector3 = Vector3(0.65, 1.85, 2.40)
	_view(eyes, Vector3(-1.50, 0.66, 1.25), 63.0)
	_point_at(turtle)
	_cue("01", "TURTLE LOADS THE CONVEYOR")
	await _wait(0.63)
	_operation._on_turtle_unload()
	await _wait(0.29)
	_point_at(bag)
	_cue("01", "ANALYZER SCANS BAGS")
	await _pan(eyes, Vector3(-2.18, 0.98, -0.88), 0.55)
	await _wait(0.65)
	var slot: Marker3D = _bench.get("slot")
	_view(Vector3(1.12, 1.65, 0.28), slot.global_position, 58.0)
	var tray: IntakeTray = get_first_node_in_group(&"intake_tray")
	var staged: Suitcase = _new_case(METAL_CASE)
	tray.enqueue(staged)
	_point_at(slot)
	_cue("E", "SUMMON TO EMPTY BENCH")
	await _wait(0.36)
	_check(_operation.summon_next_bag_to_workbench(), "A staged conveyor bag was summoned.")
	await _wait(0.61)
	_operation._review(staged, "Suspect shipment")
	_badge("! MANUAL REVIEW", Color.LIGHT_SALMON)
	_cue("F", "INSPECT THE SUSPECT BAG")
	await _wait(1.25)


func _comfort() -> void:
	_install([&"coffee_maker", &"tape_player"])
	var shelf: DisplayShelf = _world.get_node("Hangar/Equipment/DisplayShelf")
	var item: FindItem = _new_find(&"anomaly_detector")
	var eyes: Vector3 = shelf.global_position + Vector3(0.20, 1.50, 1.46)
	var target: Vector3 = shelf.global_position + Vector3(0.02, 1.07, 0.11)
	_view(eyes, target, 52.0)
	item.global_position = eyes + Vector3(0.0, -0.33, -0.53)
	_point_at(item)
	_cue("E", "EXHIBIT RARE FINDS")
	await _wait(0.45)
	await _move(item, target, 0.75)
	_check(shelf.place_item(item, Transform3D(Basis.IDENTITY, target)), "The rare find fit on the shelf.")
	_badge("✓ ON DISPLAY", Color.PALE_GREEN)
	await _wait(0.45)
	_hud.show()
	_hud.open_tech_tree()
	var dossier: TechTreeOverlay = _hud.get("tech_tree_overlay")
	dossier._switch_tab(&"bestiary", false)
	_focus_ui(dossier.get_node("%TabBestiaryButton"))
	_cue("TAB", "FIRST LEGAL SORT · +20 CR")
	_badge("BESTIARY")
	await _wait(0.78)
	_hud.close_tech_tree()
	await dossier.closed
	_hud.hide()
	var coffee: AutomationStation = _operation.get_node("CoffeeMaker")
	var tape: AutomationStation = _operation.get_node("TapeDeck")
	_view(coffee.global_position + Vector3(-1.12, 1.32, 0.65), coffee.global_position + Vector3.UP * 0.65, 51.0)
	_point_at(coffee)
	_cue("E", "BREW A COFFEE")
	_badge("✓ +30% SPEED", Color.PALE_GREEN)
	coffee.toggle_door()
	await _wait(0.70)
	_view(tape.global_position + Vector3(-0.81, 0.55, 0.47), tape.global_position + Vector3.UP * 0.07, 47.0)
	_point_at(tape)
	_cue("E", "PLAY A CASSETTE")
	_badge("")
	tape.toggle_door()
	await _wait(0.68)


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
	for sample: int in range(0, 100):
		var luggage: Suitcase = _new_case(scene, sample)
		var clue: Label3D = luggage.puzzle.get_node("%Clue")
		var matched: bool = false
		match puzzle:
			&"uv": matched = luggage.puzzle.has_uv_clue()
			&"seal": matched = luggage.puzzle.get_node("%Seal").visible
			&"padlock": matched = luggage.puzzle.get_node("%Padlock").visible
			&"tag": matched = clue.visible and clue.text.begins_with("GATE TAG")
			&"math": matched = clue.visible and clue.text.contains("+")
			&"wear": matched = not clue.visible and not luggage.puzzle.has_uv_clue()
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


func _sort_find(item: FindItem, tube: SortingTube, movement: float = 0.54) -> void:
	_point_at(item, &"pointer")
	if is_instance_valid(item.source_baggage):
		var luggage: Suitcase = item.source_baggage as Suitcase
		luggage.get_compartment().put_item_outside(item, _world, item.global_transform)
	item.freeze = true
	await _move(item, tube.get_intake_target().global_position + Vector3.UP * 0.12, movement)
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
	_input_cues = CUES.instantiate() as CanvasLayer
	root.add_child(_input_cues)
	_cursor = _input_cues.get_node("%Cursor")
	_target_frame = _input_cues.get_node("%TargetFrame")
	process_frame.connect(_update_cursor)


func _point_at(target: Node3D, icon: StringName = &"pointer") -> void:
	_ui_target = null
	_cursor_target = target
	_cursor.texture = load("res://assets/textures/cursors/%s.svg" % icon) if target != null else null


func _focus_ui(target: Control) -> void:
	_point_at(null)
	_ui_target = target
	_cursor.texture = load("res://assets/textures/cursors/pointer.svg")


func _update_cursor() -> void:
	if paused:
		_world.set_paused(false)
		_hud.pause_overlay.hide()
	var frame: Rect2
	if is_instance_valid(_ui_target) and _ui_target.is_visible_in_tree():
		frame = (_ui_target.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, _ui_target.size)).grow(5.0)
	elif is_instance_valid(_cursor_target) and not _camera.is_position_behind(_cursor_target.global_position):
		var point: Vector2 = _camera.unproject_position(_cursor_target.global_position)
		frame = Rect2(point - Vector2(48.0, 42.0), Vector2(96.0, 84.0))
	_target_frame.visible = frame.has_area()
	_cursor.visible = frame.has_area()
	if frame.has_area():
		_target_frame.position = frame.position
		_target_frame.size = frame.size
		_cursor.position = frame.get_center()


func _wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failed = true
		printerr("CAPTURE: " + message)
