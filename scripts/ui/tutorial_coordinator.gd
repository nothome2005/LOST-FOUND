extends CanvasLayer

## Queues first encounters and keeps the visible objective tied to its gameplay event.

signal manual_open_changed(active: bool)

const BOARD_MARKER_HEIGHT: float = 1.6
const PRACTICE_LEGAL_REQUIRED: int = 2
const PRACTICE_BANNED_REQUIRED: int = 1
const TOOL_CAPTIONS: Dictionary[StringName, String] = {
	&"uv_light": "UV LAMP [1] / [V]",
	&"seal_cutters": "SEAL CUTTERS [2] / [Q]",
	&"lockpick": "LOCKPICK [3] / [Q]",
	&"decoder": "DIAL DECODER [4] / [Q]",
}
const ARCHIVE_STEPS: Array[StringName] = [&"inspection_basics", &"directives_and_tubes", &"close_case", &"leave_bench", &"archive_lift", &"launch_lift"]

@export_group("Scene links")
@export var player: CharacterBody3D
@export var hud: CanvasLayer
@export var starter_case: PileBag
@export var workbench: Node3D
@export var board: ClaimsBoard
@export var red_tube: SortingTube
@export var green_tube: SortingTube
@export var archive: ArchiveLiftSystem
@export var lift_button: Node3D
@export var shelf: Node3D
@export var sorting_operation: Node3D
## Distance from the bench at which conveyor guidance becomes relevant.
@export_range(1.0, 6.0, 0.25, "suffix:m") var bench_hint_distance: float = 3.0

@onready var _notebook: TutorialNotebook = %TutorialNotebook
@onready var _replaying_in_editor: bool = OS.has_feature("editor") and _notebook.always_restart_tutorial
@onready var _markers: TutorialObjectives = %TutorialMarkers
@onready var _bench_hints: TutorialBenchHints = %BenchHints
@onready var _board_timer: Timer = %BoardTimer
@onready var _board_match_timer: Timer = %BoardMatchTimer
@onready var _context_timer: Timer = %ContextTimer
@onready var _skill_check: LockpickSkillCheck = get_tree().get_first_node_in_group(&"lockpick_skill_check") as LockpickSkillCheck

var _queue: Array[StringName] = []
var _encountered: Array[StringName] = []
var _completed_steps: Array[StringName] = []
var _known_at_start: Array[StringName] = []
var _replay_seen_steps: Array[StringName] = []
var _active_step: StringName = &""
var _pending_context: StringName = &""
var _pending_case_id: int = 0
var _active_contextual: bool = false
var _manual: bool = false
var _start_ready: bool = false
var _intro_active: bool = false
var _guided_case: RigidBody3D
var _flags: Dictionary[StringName, bool] = {}
var _legal_sorted: int = 0
var _banned_sorted: int = 0
var _total_starter_sorts: int = 0
var _dossier_ordered_tool: StringName = &""
var _shopping_tool: StringName = &""
var _fine_caption: String
var _secret_find: FindItem


func _ready() -> void:
	_guided_case = starter_case
	_known_at_start.assign(_seen_steps())
	Settings.tutorial_hints_changed.connect(_on_preference_changed)
	Directives.equipment_purchased.connect(_on_equipment_purchased)
	Directives.penalty_incurred.connect(_on_penalty_incurred)
	red_tube.find_sorted.connect(_on_item_sorted.bind(SortingTube.TubeMode.PROHIBITED))
	green_tube.find_sorted.connect(_on_item_sorted.bind(SortingTube.TubeMode.PERMITTED))
	archive.luggage_detector.body_entered.connect(_on_cage_entered)
	archive.luggage_detector.body_exited.connect(_on_cage_exited)
	archive.cycle_started.connect(_on_lift_started)
	player.interaction.baggage_action_blocked.connect(_on_baggage_action_blocked)
	player.inspection_changed.connect(_on_inspection_changed)


func _flag(key: StringName) -> bool:
	return _flags.get(key, false)


func _process(_delta: float) -> void:
	var blocked: bool = _has_overlay()
	if not _manual and _active_step != &"" and not _active_contextual and not _is_queued_step_current(_active_step):
		_notebook.dismiss()
	_update_contextual_card(blocked)
	_notebook.set_surface_visible(not blocked)
	_notebook.set_bench_pointer_active(not blocked and not _manual and player.is_inspecting())
	_markers.visible = Settings.show_tutorial_hints and not get_tree().paused and (not blocked or hud.is_tech_tree_open())
	if _markers.visible:
		_update_markers()
	if blocked or _manual or not _needs_board_review():
		_board_timer.stop()
	else:
		_update_board_focus(get_viewport().get_camera_3d())
	_show_next_card()


func _input(event: InputEvent) -> void:
	if _has_overlay():
		return
	if event.is_action_pressed(&"tutorial_manual"):
		toggle_manual()
	elif _notebook.visible and event.is_action_pressed(&"tutorial_confirm"):
		_notebook.confirm()
	elif _manual and event.is_action_pressed(&"tutorial_previous"):
		_notebook.prev_page()
	elif _manual and event.is_action_pressed(&"tutorial_next"):
		_notebook.next_page()
	elif _manual and event.is_action_pressed(&"pause"):
		_notebook.dismiss()
	elif _manual and event.is_action_pressed(&"toggle_tech_tree"):
		_notebook.dismiss()
		return
	else:
		return
	get_viewport().set_input_as_handled()


func discover(step: StringName) -> void:
	if _encountered.has(step) or _known_at_start.has(step):
		return
	_encountered.append(step)
	if _seen_steps().has(step):
		return
	if _completed_steps.has(step) or not Settings.show_tutorial_hints:
		_mark_step_seen(step)
		return
	_queue.append(step)
	_show_next_card()


func _complete_step(step: StringName) -> void:
	if _completed_steps.has(step):
		return
	_completed_steps.append(step)
	if _queue.has(step):
		_queue.erase(step)
		_mark_step_seen(step)
	if step == &"directives_and_tubes":
		_board_match_timer.stop()
	if _active_step == step:
		_notebook.dismiss()


func toggle_manual() -> void:
	if _manual:
		_notebook.dismiss()
		return
	if not _seen_steps().is_empty() and _notebook.open_steps(_seen_steps()):
		_manual = true
		_active_step = &""
		manual_open_changed.emit(true)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _show_next_card() -> void:
	if _queue.is_empty() or _notebook.visible or _has_overlay() or not Settings.show_tutorial_hints:
		return
	for step: StringName in _queue.duplicate():
		_queue.erase(step)
		if not _is_queued_step_current(step):
			_mark_step_seen(step)
			continue
		_open_card(step)
		return


func _is_queued_step_current(step: StringName) -> bool:
	match step:
		&"inspection_basics": return not _flag(&"bag_docked") and player.interaction.held_item == _guided_case
		&"directives_and_tubes": return workbench.get("item") == _guided_case
		&"close_case", &"leave_bench", &"archive_lift", &"launch_lift": return step == _get_archive_step()
	return true


func _open_card(step: StringName) -> void:
	if _notebook.open_steps([step]):
		_active_step = step
		if step == &"directives_and_tubes":
			_notebook.set_objective_progress(_sorting_progress_text())
		_mark_step_seen(step)


func _update_contextual_card(blocked: bool) -> void:
	if _manual:
		return
	var step: StringName = _get_contextual_step()
	if _active_contextual and step != _active_step:
		_notebook.dismiss()
	if step != &"" and not Settings.show_tutorial_hints:
		_mark_step_seen(step)
	if blocked or _notebook.visible or _seen_steps().has(step):
		step = &""
	var luggage: Suitcase = workbench.get("item") as Suitcase
	var case_id: int = luggage.get_instance_id() if is_instance_valid(luggage) else 0
	if step == _pending_context and case_id == _pending_case_id:
		return
	_pending_context = step
	_pending_case_id = case_id
	if step == &"":
		_context_timer.stop()
	else:
		_context_timer.start()


func _on_context_timeout() -> void:
	if _has_overlay() or _notebook.visible or not Settings.show_tutorial_hints:
		return
	var step: StringName = _get_contextual_step()
	var luggage: Suitcase = workbench.get("item") as Suitcase
	var case_id: int = luggage.get_instance_id() if is_instance_valid(luggage) else 0
	if step != _pending_context or case_id != _pending_case_id or step == &"":
		return
	_open_card(step)
	_active_contextual = _active_step == step
	if _active_contextual and not _encountered.has(step):
		_encountered.append(step)


func _get_contextual_step() -> StringName:
	var luggage: Suitcase = workbench.get("item") as Suitcase
	if is_instance_valid(luggage) and player.is_inspecting(luggage):
		var step: StringName = _bench_hints.get_lock_step(hud.get_equipped_tool())
		if step != &"":
			return step
		if _bench_hints.get_active_lock() == null and luggage.opening.get_lid_progress() < TutorialBenchHints.LID_ACCESS_PROGRESS and not (_flag(&"archive_ready") and luggage == _guided_case):
			return &"open_case"
		return &""
	if _has_secret_in_hand():
		return &"jit_shelf_comfort"
	if is_instance_valid(player.interaction.held_item):
		return &""
	if player.global_position.distance_squared_to(workbench.global_position) > bench_hint_distance * bench_hint_distance:
		return &""
	if _needs_manual_review():
		return &"jit_manual_review"
	return &"jit_automation" if _can_summon_bag() else &""


func _seen_steps() -> Array[StringName]:
	return _replay_seen_steps if _replaying_in_editor else Settings.seen_tutorial_steps


func _mark_step_seen(step: StringName) -> void:
	if _replaying_in_editor:
		if not _replay_seen_steps.has(step):
			_replay_seen_steps.append(step)
	else:
		Settings.mark_tutorial_step_seen(step)


func _has_overlay() -> bool:
	return _intro_active or get_tree().paused or player.is_terminal_open() or (is_instance_valid(_skill_check) and _skill_check.is_active())


func set_intro_active(active: bool) -> void:
	_intro_active = active
	if active:
		%StartupTimer.stop()
	else:
		%StartupTimer.start()


func _on_notebook_confirmed() -> void:
	_flags[&"sorting_confirmed"] = not _manual and _active_step == &"directives_and_tubes"


func _on_notebook_closed() -> void:
	_active_step = &""
	_active_contextual = false
	if _flag(&"sorting_confirmed"):
		_flags[&"sorting_confirmed"] = false
		_finish_starter_sorting()
	if _manual:
		_manual = false
		manual_open_changed.emit(false)
		if not _has_overlay() and not player.is_inspecting():
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_show_next_card()


func _on_preference_changed(enabled: bool) -> void:
	if enabled:
		return
	for step: StringName in _queue:
		_mark_step_seen(step)
	_queue.clear()
	_markers.hide()
	if not _manual:
		_notebook.dismiss()


func _on_start_timer() -> void:
	_start_ready = true


func _on_pickup(body: RigidBody3D) -> void:
	if not body.is_in_group(&"tutorial_starter"):
		return
	_guided_case = body
	_flags[&"starter_picked_up"] = true
	var luggage: Suitcase = body as Suitcase
	if luggage != null and luggage.is_empty_for_archive() and _encountered.has(&"directives_and_tubes"):
		_on_starter_ready_for_archive()
		_finish_starter_sorting()


func _on_docked(body: RigidBody3D) -> void:
	if body.has_meta(&"manual_review"):
		_flags[&"review_hint"] = false
	if body.is_in_group(&"tutorial_starter"):
		_guided_case = body
		_flags[&"bag_docked"] = true
		_board_timer.stop()
		_complete_step(&"inspection_basics")
		discover(&"inspection_basics")


func _on_bench_step(step: StringName) -> void:
	if step == &"directives_and_tubes":
		discover(&"inspection_basics")
		if not _encountered.has(step) and not _known_at_start.has(step):
			_board_match_timer.start()
	discover(step)


func _on_starter_ready_for_archive() -> void:
	if _flag(&"lift_used"):
		return
	_flags[&"archive_ready"] = true
	_advance_archive_lesson()


func _finish_starter_sorting() -> void:
	_complete_step(&"directives_and_tubes")
	_advance_archive_lesson()


func _on_inspection_changed(active: bool) -> void:
	var luggage: RigidBody3D = workbench.get("item") as RigidBody3D
	if active and is_instance_valid(luggage) and luggage.has_meta(&"manual_review"):
		_flags[&"review_hint"] = false
	_advance_archive_lesson()


func _advance_archive_lesson() -> void:
	if not _flag(&"archive_ready") or _flag(&"lift_used") or not is_instance_valid(_guided_case):
		return
	if not _completed_steps.has(&"directives_and_tubes") and not _known_at_start.has(&"directives_and_tubes"):
		return
	var step: StringName = _get_archive_step()
	for prev: StringName in [&"close_case", &"leave_bench", &"archive_lift"]:
		if step == prev:
			break
		_complete_step(prev)
	discover(step)


func _get_archive_step() -> StringName:
	if _flag(&"bag_in_cage"):
		return &"launch_lift"
	var luggage: Suitcase = _guided_case as Suitcase if is_instance_valid(_guided_case) else null
	if luggage != null and luggage.opening.get_lid_progress() > 0.0:
		return &"close_case"
	return &"leave_bench" if (player.is_inspecting() and workbench.get("item") == _guided_case) else &"archive_lift"


func _on_item_sorted(item: FindItem, correct_tube: bool, mode: SortingTube.TubeMode) -> void:
	if not _encountered.has(&"directives_and_tubes") or _completed_steps.has(&"directives_and_tubes"):
		return
	if not is_instance_valid(item.source_baggage) or not item.source_baggage.is_in_group(&"tutorial_starter"):
		return
	_total_starter_sorts += 1
	if not correct_tube:
		if Settings.show_tutorial_hints:
			hud.show_speech("Whoa, that's contraband! Use the red tube." if mode == SortingTube.TubeMode.PERMITTED else "Totally harmless! Toss it in the green tube.", false)
	elif mode == SortingTube.TubeMode.PERMITTED:
		_legal_sorted = mini(_legal_sorted + 1, PRACTICE_LEGAL_REQUIRED)
	else:
		_banned_sorted = mini(_banned_sorted + 1, PRACTICE_BANNED_REQUIRED)
	if _total_starter_sorts >= PRACTICE_LEGAL_REQUIRED + PRACTICE_BANNED_REQUIRED:
		_finish_starter_sorting()
	elif _active_step == &"directives_and_tubes":
		_notebook.set_objective_progress(_sorting_progress_text())


func _sorting_progress_text() -> String:
	return "GREEN %d/%d  ·  RED %d/%d" % [_legal_sorted, PRACTICE_LEGAL_REQUIRED, _banned_sorted, PRACTICE_BANNED_REQUIRED]


func _on_board_done() -> void:
	_flags[&"board_done"] = true
	discover(&"inspection_basics")


func _on_baggage_action_blocked(reason: StringName) -> void:
	if not Settings.show_tutorial_hints:
		return
	if reason == &"zipper_locked" and _active_step == &"unzip_case":
		hud.show_speech("HOLD ON — UNZIP IT ALL THE WAY FIRST!", false)
	elif reason == &"lid_open" and _flag(&"archive_ready") and not _flag(&"lift_used"):
		hud.show_speech("CLOSE THE LID TO PICK UP", false)


func _on_cage_entered(body: Node3D) -> void:
	if is_instance_valid(body) and body.is_in_group(&"tutorial_starter"):
		_flags[&"bag_in_cage"] = true
		_on_starter_ready_for_archive()
		_finish_starter_sorting()


func _on_cage_exited(exiting: Node3D) -> void:
	_flags[&"bag_in_cage"] = false
	for body: Node3D in archive.luggage_detector.get_overlapping_bodies():
		if is_instance_valid(body) and body.is_in_group(&"tutorial_starter") and body != exiting:
			_flags[&"bag_in_cage"] = true


func _on_lift_started() -> void:
	if not _flag(&"bag_in_cage"):
		return
	_flags[&"lift_used"] = true
	_flags[&"archive_ready"] = false
	for step: StringName in ARCHIVE_STEPS:
		_complete_step(step)
		discover(step)


func _on_penalty_incurred(reason: StringName, amount: int, _was_prohibited: bool) -> void:
	_fine_caption = "%s · -%d CR · STREAK RESET" % ["WRONG TUBE" if reason == &"wrong_tube" else "CONTRABAND ARCHIVED", amount]
	if _has_overlay() or _notebook.visible:
		_mark_step_seen(&"jit_fines_and_streaks")
		return
	discover(&"jit_fines_and_streaks")


func _on_dossier_opened() -> void:
	_dossier_ordered_tool = &""
	var tool: StringName = _get_current_tool()
	_shopping_tool = tool if tool != &"" and not Directives.owns_equipment(tool) else &""
	_complete_step(&"dossier_and_shop")
	discover(&"dossier_and_shop")


func _on_equipment_purchased(id: StringName) -> void:
	if id == _shopping_tool and id in InspectionTools.TOOL_ORDER:
		_dossier_ordered_tool = id


func _on_review_requested() -> void:
	_flags[&"review_hint"] = true
	if not _flag(&"review_seen"):
		_flags[&"review_seen"] = true
		if Settings.show_tutorial_hints:
			hud.show_tutorial_review_alert()


func _on_summoned(body: RigidBody3D) -> void:
	_complete_step(&"jit_automation")
	_bench_hints.watch_case(body)


func _on_secret_found(item: FindItem) -> void:
	_secret_find = item


func _on_find_exhibited(item: FindItem) -> void:
	if item == _secret_find:
		_secret_find = null
		_complete_step(&"jit_shelf_comfort")


func _has_secret_in_hand() -> bool:
	return is_instance_valid(_secret_find) and player.interaction.get_active_find() == _secret_find


func _can_summon_bag() -> bool:
	return not is_instance_valid(workbench.get("item")) and sorting_operation.has_workbench_summon_bag()


## Follows a flagged shipment waiting at the bench or in the review queue.
func _needs_manual_review() -> bool:
	var luggage: Suitcase = workbench.get("item") as Suitcase
	return _flag(&"review_hint") and (_can_summon_bag() or (is_instance_valid(luggage) and luggage.has_meta(&"manual_review")))


## Guides tool selection while the player is inspecting the bench occupant.
func _get_current_tool() -> StringName:
	var luggage: Suitcase = workbench.get("item") as Suitcase
	if is_instance_valid(luggage) and player.is_inspecting(luggage):
		return _bench_hints.get_tool_hint(hud.get_equipped_tool())
	return &""


func _update_markers() -> void:
	_markers.caption_right_edge = _notebook.get_visible_dock_left()
	var camera: Camera3D = get_viewport().get_camera_3d()
	var tool: StringName = _get_current_tool()
	_update_detail_marker(camera, tool)
	_update_world_marker(camera)
	_update_hud_spotlight(tool)


func _update_hud_spotlight(tool: StringName) -> void:
	var target: Control
	var caption: String
	if hud.is_tech_tree_open():
		if _dossier_ordered_tool != &"":
			target = hud.get_tutorial_target(&"close_dossier")
			caption = "INSTALLED · CLOSE [TAB]"
		elif _shopping_tool != &"" and not Directives.owns_equipment(_shopping_tool):
			var selected: StringName = hud.get_dossier_browse_product(false)
			var rec: StringName = _shopping_tool if selected == &"" else selected
			target = hud.get_tutorial_target(rec)
			caption = _shop_caption(rec, target)
	elif _active_step == &"jit_fines_and_streaks":
		target = hud.get_tutorial_target(&"balance")
		caption = _fine_caption
	elif tool != &"":
		if not Directives.owns_equipment(tool):
			target = hud.get_tutorial_target(&"dossier")
			caption = _shop_caption(tool, null)
		elif Directives.is_equipment_active(tool) and hud.get_equipped_tool() != tool:
			target = hud.get_tutorial_target(tool)
			caption = TOOL_CAPTIONS.get(tool, "")
	_markers.show_spotlight(target, caption, hud.is_tech_tree_open())


func _shop_caption(tool: StringName, target: Control) -> String:
	var product: EquipmentProduct = DirectiveEconomy.EQUIPMENT_CATALOG.find_product(tool)
	var label: String = "UV LAMP" if tool == &"uv_light" else product.display_name.to_upper()
	if not hud.is_tech_tree_open():
		return "[TAB] %s · %d CR · HAVE %d CR" % [label, product.price, Directives.balance] if Directives.balance < product.price else "[TAB] BUY %s · %d CR" % [label, product.price]
	if target == hud.get_tutorial_target(&"catalog"): return "OPEN TOOLS & AMENITIES FOR %s" % label
	if hud.is_tutorial_order_target(target): return "CLICK INSTALL · %d CR" % product.price
	if hud.is_tutorial_requirement_target(target): return "REQUIREMENTS FOR %s" % label
	if Directives.owns_equipment(tool): return "INSTALLED · CHOOSE ANOTHER CARD"
	return "%s · NEED %d MORE CR" % [label, product.price - Directives.balance] if Directives.balance < product.price else "CLICK %s · %d CR" % [label, product.price]


func _update_world_marker(camera: Camera3D) -> void:
	var target: Node3D
	var caption: String
	var height: float = 0.8
	var hands_available: bool = not is_instance_valid(player.interaction.held_item) or player.interaction.held_item == _guided_case
	if not hud.is_tech_tree_open():
		if _needs_board_review():
			target = board; caption = "READ SECURITY BOARD"; height = BOARD_MARKER_HEIGHT
		elif _start_ready and hands_available and not player.is_inspecting() and is_instance_valid(_guided_case) and not _flag(&"bag_docked") and not _flag(&"bag_in_cage") and not _flag(&"lift_used") and not _known_at_start.has(&"directives_and_tubes"):
			var carrying: bool = player.interaction.held_item == _guided_case
			target = workbench if carrying else _guided_case
			caption = "DROP ON BENCH [E]" if carrying else "GRAB BLUE CASE [E]"
		elif _needs_manual_review():
			target = workbench; caption = "SUMMON FLAGGED CASE [E]" if _can_summon_bag() else "INSPECT SUSPECT CASE [F]"
		elif _has_secret_in_hand():
			target = shelf; caption = "SHOW OFF ON SHELF [E]"
		elif _flag(&"archive_ready") and hands_available and not _flag(&"lift_used") and is_instance_valid(_guided_case) and (_completed_steps.has(&"directives_and_tubes") or _known_at_start.has(&"directives_and_tubes")):
			if _flag(&"bag_in_cage"):
				target = lift_button; caption = "LAUNCH [E] (OR ADD MORE BAGS)"; height = 0.18
			elif player.interaction.held_item == _guided_case:
				target = archive.archive_cage; caption = "TOSS IN CAGE [RMB] (1+ BAGS)"; height = 1.0
			elif not player.is_inspecting():
				target = _guided_case
				var luggage: Suitcase = _guided_case as Suitcase
				caption = "INSPECT [F]" if luggage != null and luggage.opening.get_lid_progress() > 0.0 else "GRAB CASE [E]"
		elif _can_summon_bag() and not _completed_steps.has(&"jit_automation") and not _known_at_start.has(&"jit_automation"):
			target = workbench; caption = "SUMMON NEXT BAG [E]"
	_markers.show_waypoint(camera, null if _markers.has_detail_marker() else target, caption, height)


func _update_detail_marker(camera: Camera3D, tool: StringName) -> void:
	_markers.show_anchor(camera, null, "", 0.0)
	if _has_overlay() or camera == null:
		return
	if _needs_board_review():
		_markers.show_focus(camera, board.get_tutorial_portrait(), "WANTED! MATCH THIS", 0.0, 0.11); return
	if workbench.get("item") == _guided_case and _encountered.has(&"directives_and_tubes") and not _completed_steps.has(&"directives_and_tubes"):
		_show_sorting_focus(camera); return
	var current: Suitcase = workbench.get("item") as Suitcase
	if not is_instance_valid(current) or not player.is_inspecting(current):
		return
	var luggage: Suitcase = _guided_case as Suitcase if is_instance_valid(_guided_case) else null
	if luggage != null and workbench.get("item") == luggage and _flag(&"archive_ready") and not _flag(&"lift_used"):
		if luggage.opening.get_lid_progress() > 0.0:
			_markers.show_focus(camera, luggage.opening.lid_grip, "DRAG IT SHUT [LMB]", 0.0, 0.075)
		else:
			_markers.show_focus(camera, luggage, "EXIT BENCH VIEW [F]", 0.15, 0.12)
		return
	if tool == &"uv_light" and Directives.is_equipment_active(tool):
		var clue: Node3D = _bench_hints.get_tool_focus(tool)
		if clue != null:
			_markers.show_focus(camera, clue, "SHINE UV ON CLUE [V]", 0.03, 0.08); return
	if tool in [&"seal_cutters", &"lockpick"]:
		if Directives.is_equipment_active(tool):
			_markers.show_focus(camera, _bench_hints.get_tool_focus(tool), "CUT SEAL [LMB]" if tool == &"seal_cutters" else "PICK LOCK [LMB]", 0.03, 0.065)
		return
	var dial: Node3D = _bench_hints.get_active_dial_target()
	if dial != null:
		if tool != &"uv_light":
			_markers.show_focus(camera, dial, "USE DECODER [LMB]" if tool == &"decoder" else "SPIN DIALS [LMB]", 0.015, 0.12)
		return
	var lock: BaggageLock = _bench_hints.get_active_lock()
	var teaching_starter: bool = current == _guided_case and not _flag(&"archive_ready") and not _known_at_start.has(&"directives_and_tubes")
	if lock != null and lock.slider != null and (_active_step == &"unzip_case" or teaching_starter):
		_markers.show_focus(camera, lock.slider, "DRAG ZIPPER [LMB]", 0.0, 0.025)
	elif lock == null and (_active_step == &"open_case" or teaching_starter):
		_markers.show_focus(camera, current.opening.lid_grip, "LIFT THE LID [LMB]", 0.0, 0.075)
	else:
		_markers.show_focus(camera, _bench_hints.get_active_latch_target(), "RELEASE LATCH [LMB]", 0.0, 0.045)


func _show_sorting_focus(camera: Camera3D) -> void:
	var find: FindItem = player.interaction.get_active_find() as FindItem
	if is_instance_valid(find) and find.source_baggage == _guided_case:
		var banned: bool = Directives.is_item_prohibited(find.item_id)
		var tube: SortingTube = red_tube if banned else green_tube
		_markers.show_focus(camera, tube.get_intake_target(), ("BANNED! RED TUBE  " if banned else "SAFE! GREEN TUBE  ") + _sorting_progress_text(), 0.0, 0.13)
	elif player.is_inspecting():
		if _flag(&"archive_ready") and is_instance_valid(_guided_case) and workbench.get("item") == _guided_case:
			_markers.show_focus(camera, (_guided_case as Suitcase).opening.lid_grip, "DRAG LID SHUT [LMB]", 0.0, 0.075); return
		var match_item: FindItem = _bench_hints.get_board_match()
		if not _board_match_timer.is_stopped() and is_instance_valid(match_item):
			_markers.show_focus(camera, match_item, "BUSTED! ON THE BOARD", 0.05, 0.07)
		else:
			var target: SortingTube = green_tube if _banned_sorted >= PRACTICE_BANNED_REQUIRED else red_tube
			_markers.show_anchor(camera, target.get_intake_target(), _sorting_progress_text(), 0.08)


func _needs_board_review() -> bool:
	return _flag(&"starter_picked_up") and is_instance_valid(_guided_case) and player.interaction.held_item == _guided_case and not _flag(&"board_done") and not _flag(&"bag_in_cage") and not _flag(&"lift_used") and not _known_at_start.has(&"directives_and_tubes") and not _completed_steps.has(&"inspection_basics")


func _update_board_focus(camera: Camera3D) -> void:
	if camera == null:
		_board_timer.stop(); return
	var board_offset: Vector3 = board.global_position + Vector3.UP * BOARD_MARKER_HEIGHT - camera.global_position
	var gaze: Vector3 = -camera.global_basis.z
	var alignment: float = gaze.dot(board_offset.normalized())
	var portrait: Marker3D = board.get_tutorial_portrait()
	if portrait != null:
		alignment = maxf(alignment, gaze.dot(camera.global_position.direction_to(portrait.global_position)))
	if board_offset.length_squared() > 16.0 or alignment < 0.97:
		_board_timer.stop()
	elif _board_timer.is_stopped():
		_board_timer.start()
