extends CanvasLayer

## Queues first encounters and keeps the visible objective tied to its gameplay event.

signal manual_open_changed(active: bool)

const PRACTICE_LEGAL_REQUIRED: int = 2
const PRACTICE_BANNED_REQUIRED: int = 1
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
@export var landing_sequence: LandingSequence
@export var exit_door: HangarDoor
@export var aircraft: An225Mriya
@export var outside_waypoint: Marker3D
@export var gate_waypoint: Marker3D
@export var airside_cart: TerminalBaggageCart
## Distance from the bench at which conveyor guidance becomes relevant.
@export_range(1.0, 6.0, 0.25, "suffix:m") var bench_hint_distance: float = 3.0

@onready var _notebook: TutorialNotebook = %TutorialNotebook
@onready var _markers: TutorialObjectives = %TutorialMarkers
@onready var _bench_hints: TutorialBenchHints = %BenchHints
@onready var _marker_director: TutorialMarkerDirector = %MarkerDirector
@onready var _board_timer: Timer = %BoardTimer
@onready var _board_match_timer: Timer = %BoardMatchTimer
@onready var _context_timer: Timer = %ContextTimer
@onready var _mission_banner_timer: Timer = %MissionBannerTimer
@onready var _skill_check: LockpickSkillCheck = get_tree().get_first_node_in_group(&"lockpick_skill_check") as LockpickSkillCheck

var _progress: TutorialProgress = TutorialProgress.new()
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
var _landing_unlocked: bool = false
var _mission_announced: bool = false
var _cinematic_hidden: bool = false


func _ready() -> void:
	_guided_case = starter_case
	_progress.configure(OS.has_feature("editor") and _notebook.always_restart_tutorial)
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
	if landing_sequence != null:
		landing_sequence.approach_started.connect(_on_landing_approach_started)
		landing_sequence.door_unlocked.connect(_on_landing_door_unlocked)
	if airside_cart != null:
		airside_cart.push_state_changed.connect(_on_airside_cart_push_changed)


func _flag(key: StringName) -> bool:
	return _flags.get(key, false)


func _process(_delta: float) -> void:
	var blocked: bool = _has_overlay()
	if not _manual and _active_step != &"" and not _active_contextual and not _is_queued_step_current(_active_step):
		_notebook.dismiss()
	_update_contextual_card(blocked)
	_notebook.set_surface_visible(not blocked)
	_notebook.set_bench_pointer_active(not blocked and not _manual and player.is_inspecting())
	_check_go_outside_progress()
	_markers.visible = not _cinematic_hidden and Settings.show_tutorial_hints and not get_tree().paused and (not blocked or hud.is_tech_tree_open())
	var camera: Camera3D = get_viewport().get_camera_3d()
	if _markers.visible:
		_marker_director.update_all(_build_marker_context(camera, blocked))
	if blocked or _manual or not _needs_board_review():
		_board_timer.stop()
	else:
		_marker_director.update_board_focus(camera, board, _board_timer)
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
	if _progress.discover(step):
		_show_next_card()


func _complete_step(step: StringName) -> void:
	if not _progress.complete(step):
		return
	if step == &"directives_and_tubes":
		_board_match_timer.stop()
	if _active_step == step:
		_notebook.dismiss()


func toggle_manual() -> void:
	if _manual:
		_notebook.dismiss()
		return
	var seen: Array[StringName] = _progress.seen_steps()
	if not seen.is_empty() and _notebook.open_steps(seen):
		_manual = true
		_active_step = &""
		manual_open_changed.emit(true)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func set_intro_active(active: bool) -> void:
	_intro_active = active
	if active: %StartupTimer.stop()
	else: %StartupTimer.start()


## Hides and dismisses all tutorial UI during dramatic landing shock beats.
func set_cinematic_hidden(hidden: bool) -> void:
	_cinematic_hidden = hidden
	visible = not hidden
	if hidden:
		_context_timer.stop()
		_board_timer.stop()
		_markers.show_trail_beacons(null, [])
		_markers.show_waypoint(null, null, "", 0.0)
		_markers.show_anchor(null, null, "", 0.0)
		_markers.show_spotlight(null, "")
		_markers.hide()
		if _notebook.visible:
			_notebook.dismiss()
	elif landing_sequence != null and landing_sequence.has_started() and not landing_sequence.is_door_unlocked():
		hud.show_speech("AIRSIDE LOCKDOWN ACTIVE — AN-225 ON FINAL APPROACH!", false)


func _show_next_card() -> void:
	if _progress.queue.is_empty() or _notebook.visible or _has_overlay() or hud.is_mission_banner_active() or not Settings.show_tutorial_hints:
		return
	for step: StringName in _progress.queue.duplicate():
		_progress.queue.erase(step)
		if not _is_queued_step_current(step):
			_progress.mark_seen(step)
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
		_progress.mark_seen(step)


func _update_contextual_card(blocked: bool) -> void:
	if _manual:
		return
	var step: StringName = _get_contextual_step()
	if _active_contextual and step != _active_step:
		_notebook.dismiss()
	if step != &"" and not Settings.show_tutorial_hints:
		_progress.mark_seen(step)
	if blocked or _notebook.visible or _progress.is_seen(step):
		step = &""
	var luggage: Suitcase = workbench.get("item") as Suitcase
	var case_id: int = luggage.get_instance_id() if is_instance_valid(luggage) else 0
	if step == _pending_context and case_id == _pending_case_id:
		return
	_pending_context = step
	_pending_case_id = case_id
	if step == &"": _context_timer.stop()
	else: _context_timer.start()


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
	if _active_contextual:
		_progress.mark_encountered(step)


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
	if _flag(&"go_outside_active"):
		return &""
	if player.global_position.distance_squared_to(workbench.global_position) > bench_hint_distance * bench_hint_distance:
		return &""
	if _needs_manual_review():
		return &"jit_manual_review"
	return &"jit_automation" if _can_summon_bag() else &""


func _has_overlay() -> bool:
	return _cinematic_hidden or _intro_active or get_tree().paused or player.is_terminal_open() or (is_instance_valid(_skill_check) and _skill_check.is_active())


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
	_progress.flush_queue_as_seen()
	_markers.hide()
	if not _manual:
		_notebook.dismiss()


func _on_start_timer() -> void:
	_start_ready = true


func _on_pickup(body: RigidBody3D) -> void:
	if _flag(&"go_outside_active") and is_instance_valid(aircraft) and aircraft.is_ancestor_of(body):
		_flags[&"boarded_aircraft"] = true
		_flags[&"go_outside_active"] = false
	if not body.is_in_group(&"tutorial_starter"):
		return
	_guided_case = body
	_flags[&"starter_picked_up"] = true
	var luggage: Suitcase = body as Suitcase
	if luggage != null and luggage.is_empty_for_archive() and _progress.is_encountered(&"directives_and_tubes"):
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
		if not _progress.is_encountered(step) and not _progress.is_known_at_start(step):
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
	if not _progress.is_completed(&"directives_and_tubes") and not _progress.is_known_at_start(&"directives_and_tubes"):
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
	if not _progress.is_encountered(&"directives_and_tubes") or _progress.is_completed(&"directives_and_tubes"):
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
		_progress.mark_seen(&"jit_fines_and_streaks")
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


func _on_airside_cart_push_changed(pushing: bool) -> void:
	if pushing:
		_complete_step(&"jit_baggage_cart")


func _on_landing_approach_started() -> void:
	_flags[&"review_hint"] = false
	if not _cinematic_hidden:
		hud.show_speech("AIRSIDE LOCKDOWN ACTIVE — AN-225 ON FINAL APPROACH!", false)


func _on_landing_door_unlocked() -> void:
	_landing_unlocked = true
	if not _flag(&"boarded_aircraft"):
		_flags[&"go_outside_active"] = true
	hud.show_speech("AN-225 LANDED — FOLLOW THE BEACONS OUTSIDE TO THE RAMP!", false)
	if not _mission_announced and player.global_position.x > 4.2:
		_trigger_outdoor_mission_banner()


func _on_interior_changed(inside: bool) -> void:
	if not is_inside_tree() or is_queued_for_deletion() or not is_instance_valid(player) or not player.is_inside_tree() or player.is_queued_for_deletion():
		return
	if inside or not _landing_unlocked or _mission_announced or _intro_active:
		return
	_trigger_outdoor_mission_banner()


func _trigger_outdoor_mission_banner() -> void:
	if not is_inside_tree() or is_queued_for_deletion():
		return
	_mission_announced = true
	if is_instance_valid(_mission_banner_timer):
		_mission_banner_timer.start()


func _on_mission_banner_timeout() -> void:
	if not is_inside_tree() or is_queued_for_deletion():
		return
	hud.show_mission_banner()


func _check_go_outside_progress() -> void:
	if not _landing_unlocked:
		return
	if not _mission_announced and not _intro_active and player.global_position.x > 4.35:
		_trigger_outdoor_mission_banner()
	if not _flag(&"exited_gate_once") and not _intro_active and player.global_position.x >= 18.2:
		_flags[&"exited_gate_once"] = true
		discover(&"jit_baggage_cart")
	if not _flag(&"go_outside_active") or _flag(&"boarded_aircraft"):
		return
	if player.global_position.x >= 45.5 and player.global_position.y >= 1.6:
		_flags[&"boarded_aircraft"] = true
		_flags[&"go_outside_active"] = false


func _has_secret_in_hand() -> bool:
	return is_instance_valid(_secret_find) and player.interaction.get_active_find() == _secret_find


func _can_summon_bag() -> bool:
	return not is_instance_valid(workbench.get("item")) and sorting_operation.has_workbench_summon_bag()


func _needs_manual_review() -> bool:
	var luggage: Suitcase = workbench.get("item") as Suitcase
	return _flag(&"review_hint") and (_can_summon_bag() or (is_instance_valid(luggage) and luggage.has_meta(&"manual_review")))


func _get_current_tool() -> StringName:
	var luggage: Suitcase = workbench.get("item") as Suitcase
	if is_instance_valid(luggage) and player.is_inspecting(luggage):
		return _bench_hints.get_tool_hint(hud.get_equipped_tool())
	return &""


func _needs_board_review() -> bool:
	return _flag(&"starter_picked_up") and is_instance_valid(_guided_case) and player.interaction.held_item == _guided_case and not _flag(&"board_done") and not _flag(&"bag_in_cage") and not _flag(&"lift_used") and not _progress.is_known_at_start(&"directives_and_tubes") and not _progress.is_completed(&"inspection_basics")


func _build_marker_context(camera: Camera3D, blocked: bool) -> Dictionary:
	return {
		"markers": _markers, "notebook": _notebook, "bench_hints": _bench_hints,
		"camera": camera, "blocked": blocked, "tool": _get_current_tool(),
		"hud": hud, "player": player, "workbench": workbench, "board": board,
		"red_tube": red_tube, "green_tube": green_tube, "archive": archive,
		"lift_button": lift_button, "shelf": shelf, "guided_case": _guided_case,
		"exit_door": exit_door, "aircraft": aircraft,
		"outside_waypoint": outside_waypoint, "gate_waypoint": gate_waypoint,
		"progress": _progress, "flags": _flags, "active_step": _active_step,
		"dossier_ordered_tool": _dossier_ordered_tool, "shopping_tool": _shopping_tool,
		"fine_caption": _fine_caption, "start_ready": _start_ready,
		"needs_board_review": _needs_board_review(), "needs_manual_review": _needs_manual_review(),
		"can_summon_bag": _can_summon_bag(), "has_secret_in_hand": _has_secret_in_hand(),
		"sorting_progress": _sorting_progress_text(), "banned_quota_met": _banned_sorted >= PRACTICE_BANNED_REQUIRED,
		"board_match_timer": _board_match_timer,
	}
