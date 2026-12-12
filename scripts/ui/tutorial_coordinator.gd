extends CanvasLayer

## Queues first encounters and keeps the visible objective tied to its gameplay event.

## Lets the player use the field manual without sending page keys to movement.
signal manual_open_changed(active: bool)

const BOARD_MARKER_HEIGHT: float = 1.6
const PRACTICE_LEGAL_REQUIRED: int = 2
const PRACTICE_BANNED_REQUIRED: int = 1

@export_group("Scene links")
@export var player: CharacterBody3D
@export var hud: CanvasLayer
## The authored suitcase shown in the introductory footage.
@export var starter_case: PileBag
@export var workbench: Node3D
@export var board: ClaimsBoard
@export var red_tube: SortingTube
@export var green_tube: SortingTube
@export var archive: ArchiveLiftSystem
@export var lift_button: Node3D
@export var shelf: Node3D

@onready var _notebook: TutorialNotebook = %TutorialNotebook
@onready var _replaying_in_editor: bool = OS.has_feature("editor") and _notebook.always_restart_tutorial
@onready var _markers: TutorialObjectives = %TutorialMarkers
@onready var _bench_hints: TutorialBenchHints = %BenchHints
@onready var _board_timer: Timer = %BoardTimer
@onready var _shelf_timer: Timer = %ShelfTimer
@onready var _board_match_timer: Timer = %BoardMatchTimer

var _queue: Array[StringName] = []
var _encountered: Array[StringName] = []
var _completed_steps: Array[StringName] = []
var _active_step: StringName = &""
var _known_at_start: Array[StringName] = []
var _replay_seen_steps: Array[StringName] = []
var _manual: bool = false
var _start_ready: bool = false
var _intro_active: bool = false
var _guided_case: RigidBody3D
var _starter_picked_up: bool = false
var _bag_docked: bool = false
var _legal_sorted: int = 0
var _banned_sorted: int = 0
var _total_starter_sorts: int = 0
var _sorting_confirmed: bool = false
var _archive_ready: bool = false
var _board_done: bool = false
var _bag_in_cage: bool = false
var _lift_used: bool = false
var _dossier_opened: bool = false
var _catalog_hint: bool = false
var _dossier_ordered_tool: StringName = &""
var _fine_caption: String
var _shopping_tool: StringName = &""
var _summon_hint: bool = false
var _review_hint: bool = false
var _review_seen: bool = false
var _has_shown_shelf: bool = false


func _ready() -> void:
	_guided_case = starter_case
	_known_at_start.assign(_seen_steps())
	Settings.tutorial_hints_changed.connect(_on_preference_changed)
	Directives.equipment_purchased.connect(_on_equipment_purchased)
	Directives.luggage_archived.connect(_on_luggage_archived)
	Directives.penalty_incurred.connect(_on_penalty_incurred)
	red_tube.find_sorted.connect(_on_item_sorted.bind(SortingTube.TubeMode.PROHIBITED))
	green_tube.find_sorted.connect(_on_item_sorted.bind(SortingTube.TubeMode.PERMITTED))
	archive.luggage_detector.body_entered.connect(_on_cage_entered)
	archive.luggage_detector.body_exited.connect(_on_cage_exited)
	archive.cycle_started.connect(_on_lift_started)
	player.interaction.baggage_action_blocked.connect(_on_baggage_action_blocked)
	player.inspection_changed.connect(_on_inspection_changed)


func _process(_delta: float) -> void:
	var blocked: bool = _has_overlay()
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
	var skill_check: Node = get_tree().get_first_node_in_group(&"lockpick_skill_check")
	if skill_check != null and bool(skill_check.call(&"is_active")):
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


## Unlocks a card on first encounter and queues it behind the currently displayed card.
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


## Removes completed popups while keeping their pages available in the field manual.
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


## Opens the discovered pages for review without pausing the shift.
func toggle_manual() -> void:
	if _manual:
		_notebook.dismiss()
		return
	if _seen_steps().is_empty():
		return
	if _notebook.open_steps(_seen_steps()):
		_manual = true
		_active_step = &""
		manual_open_changed.emit(true)
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _show_next_card() -> void:
	if _queue.is_empty() or _notebook.visible or _has_overlay() or not Settings.show_tutorial_hints:
		return
	var step: StringName = _queue.pop_front()
	if _notebook.open_steps([step]):
		_active_step = step
		if step == &"directives_and_tubes":
			_notebook.set_objective_progress(_sorting_progress_text())
		_mark_step_seen(step)


## Returns the pages discovered in the active profile or the current replay.
func _seen_steps() -> Array[StringName]:
	return _replay_seen_steps if _replaying_in_editor else Settings.seen_tutorial_steps


## Records discoveries in memory during an editor-configured replay.
func _mark_step_seen(step: StringName) -> void:
	if _replaying_in_editor:
		if not _replay_seen_steps.has(step):
			_replay_seen_steps.append(step)
	else:
		Settings.mark_tutorial_step_seen(step)


func _has_overlay() -> bool:
	return _intro_active or get_tree().paused or player.is_terminal_open()


## Starts the tutorial after the intro returns movement to the player.
func set_intro_active(active: bool) -> void:
	_intro_active = active
	if active:
		%StartupTimer.stop()
	else:
		%StartupTimer.start()


func _on_notebook_confirmed() -> void:
	_sorting_confirmed = not _manual and _active_step == &"directives_and_tubes"


func _on_notebook_closed() -> void:
	_active_step = &""
	if _sorting_confirmed:
		_sorting_confirmed = false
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
	if body.is_in_group(&"tutorial_starter"):
		_guided_case = body
		_starter_picked_up = true
		var luggage: Suitcase = body as Suitcase
		if luggage != null and luggage.is_empty_for_archive() and _encountered.has(&"directives_and_tubes"):
			_on_starter_ready_for_archive()
			_finish_starter_sorting()


func _on_docked(body: RigidBody3D) -> void:
	if body.is_in_group(&"tutorial_starter"):
		_guided_case = body
		_bag_docked = true
		_board_timer.stop()
	_review_hint = false


func _on_bench_step(step: StringName) -> void:
	if step == &"directives_and_tubes":
		# The lid can be opened before reading the board. Keep the completed lesson in the manual.
		discover(&"inspection_basics")
		if not _encountered.has(step) and not _known_at_start.has(step):
			_board_match_timer.start()
	discover(step)


## Begins the archive sequence when the starter is empty or in the cage.
func _on_starter_ready_for_archive() -> void:
	if _lift_used:
		return
	_archive_ready = true
	_advance_archive_lesson()


## Every exit from practice uses the same handoff to the lift lesson.
func _finish_starter_sorting() -> void:
	_complete_step(&"directives_and_tubes")
	_advance_archive_lesson()


func _on_inspection_changed(_active: bool) -> void:
	_advance_archive_lesson()


## Presents only the next archive action the player actually needs.
func _advance_archive_lesson() -> void:
	if not _archive_ready or _lift_used or not is_instance_valid(_guided_case):
		return
	if not _completed_steps.has(&"directives_and_tubes") and not _known_at_start.has(&"directives_and_tubes"):
		return
	var luggage: Suitcase = _guided_case as Suitcase
	if not _bag_in_cage and luggage != null and luggage.opening.get_lid_progress() > 0.0:
		discover(&"close_case")
		return
	_complete_step(&"close_case")
	if not _bag_in_cage and player.is_inspecting():
		discover(&"leave_bench")
		return
	_complete_step(&"leave_bench")
	if _bag_in_cage:
		_complete_step(&"archive_lift")
		discover(&"launch_lift")
	else:
		discover(&"archive_lift")


func _on_item_sorted(item: FindItem, correct_tube: bool, mode: SortingTube.TubeMode) -> void:
	if not _encountered.has(&"directives_and_tubes") or _completed_steps.has(&"directives_and_tubes"):
		return
	if not is_instance_valid(item.source_baggage) or not item.source_baggage.is_in_group(&"tutorial_starter"):
		return
	_total_starter_sorts += 1
	if not correct_tube:
		if Settings.show_tutorial_hints:
			var hint: String = "Whoa, that's contraband! Use the red tube." if mode == SortingTube.TubeMode.PERMITTED else "Totally harmless! Toss it in the green tube."
			hud.show_speech(hint, false)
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
	_board_done = true
	discover(&"inspection_basics")


func _on_baggage_action_blocked(reason: StringName) -> void:
	if not Settings.show_tutorial_hints:
		return
	if reason == &"zipper_locked" and _active_step == &"inspection_basics":
		hud.show_speech("HOLD ON — UNZIP IT ALL THE WAY FIRST!", false)
	elif reason == &"lid_open" and _archive_ready and not _lift_used:
		hud.show_speech("CLOSE THE LID TO PICK UP", false)


func _on_cage_entered(body: Node3D) -> void:
	if _is_archive_case(body):
		_bag_in_cage = true
		_on_starter_ready_for_archive()
		_finish_starter_sorting()


func _on_cage_exited(exiting: Node3D) -> void:
	_bag_in_cage = false
	for body: Node3D in archive.luggage_detector.get_overlapping_bodies():
		if _is_archive_case(body) and body != exiting:
			_bag_in_cage = true


func _is_archive_case(body: Node3D) -> bool:
	return is_instance_valid(body) and body.is_in_group(&"tutorial_starter")


func _on_lift_started() -> void:
	if not _bag_in_cage:
		return
	_lift_used = true
	_archive_ready = false
	for step: StringName in [&"inspection_basics", &"directives_and_tubes", &"close_case", &"leave_bench", &"archive_lift", &"launch_lift"]:
		_complete_step(step)
		discover(step)
	discover(&"dossier_and_shop")


func _on_penalty_incurred(reason: StringName, amount: int, _was_prohibited: bool) -> void:
	var cause: String = "WRONG TUBE" if reason == &"wrong_tube" else "CONTRABAND ARCHIVED"
	_fine_caption = "%s · -%d CR · STREAK RESET" % [cause, amount]
	discover(&"jit_fines_and_streaks")


func _on_dossier_opened() -> void:
	_dossier_ordered_tool = &""
	var tool: StringName = _bench_hints.get_tool_hint()
	if tool != &"" and not Directives.owns_equipment(tool):
		_shopping_tool = tool
	if not _dossier_opened:
		_dossier_opened = true
		_catalog_hint = not _known_at_start.has(&"dossier_and_shop") or Directives.owned_equipment.is_empty()
		_complete_step(&"dossier_and_shop")
		discover(&"dossier_and_shop")


func _on_equipment_purchased(id: StringName) -> void:
	var guided_selection: bool = _shopping_tool != &"" and hud.get_dossier_browse_product(false) == id
	if _catalog_hint or id == _shopping_tool or guided_selection:
		_catalog_hint = false
		if id in InspectionTools.TOOL_ORDER:
			_dossier_ordered_tool = id
	if id == &"turtle" or id == &"conveyor":
		discover(&"jit_automation")
		if id == &"conveyor":
			_summon_hint = not _known_at_start.has(&"jit_automation")


func _on_review_requested() -> void:
	if not _review_seen:
		_review_seen = true
		_review_hint = true
		if Settings.show_tutorial_hints:
			hud.show_tutorial_review_alert()


func _on_summoned(body: RigidBody3D) -> void:
	_summon_hint = false
	_review_hint = false
	_complete_step(&"jit_automation")
	_bench_hints.watch_case(body)


## Verifies a working Turtle delivery when the shift has not installed a conveyor.
func _on_turtle_collected_bag(_body: RigidBody3D) -> void:
	if not Directives.is_equipment_active(&"conveyor"):
		_complete_step(&"jit_automation")


func _on_luggage_archived(total: int) -> void:
	if total >= 3:
		discover(&"jit_shelf_comfort")


func _on_secret_found(_item: FindItem) -> void:
	if not _has_shown_shelf:
		_has_shown_shelf = true
		_shelf_timer.start()


func _on_find_exhibited(_item: FindItem) -> void:
	_shelf_timer.stop()
	if _encountered.has(&"jit_shelf_comfort"):
		_complete_step(&"jit_shelf_comfort")


func _update_markers() -> void:
	_markers.caption_right_edge = _notebook.get_visible_dock_left()
	var camera: Camera3D = get_viewport().get_camera_3d()
	var tool: StringName = _bench_hints.get_tool_hint()
	if not hud.is_tech_tree_open() and tool != &"" and not Directives.owns_equipment(tool):
		_shopping_tool = tool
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
			var recommendation: StringName = _shopping_tool if selected == &"" else selected
			target = hud.get_tutorial_target(recommendation)
			caption = _shop_caption(recommendation, target)
		elif _catalog_hint:
			var selected: StringName = hud.get_dossier_browse_product()
			if selected == &"":
				target = hud.get_tutorial_target(&"catalog")
				caption = "OPEN TOOLS & AMENITIES"
			else:
				target = hud.get_tutorial_target(selected)
				caption = _shop_caption(selected, target)
	elif _active_step == &"jit_fines_and_streaks":
		target = hud.get_tutorial_target(&"balance")
		caption = _fine_caption
	elif _dossier_ordered_tool != &"":
		if hud.get_equipped_tool() == _dossier_ordered_tool:
			_dossier_ordered_tool = &""
		else:
			target = hud.get_tutorial_target(_dossier_ordered_tool)
			caption = _tool_slot_caption(_dossier_ordered_tool)
	elif tool != &"":
		if not Directives.owns_equipment(tool):
			target = hud.get_tutorial_target(&"dossier")
			caption = _shop_caption(tool, null)
		elif Directives.is_equipment_active(tool):
			target = hud.get_tutorial_target(tool)
			caption = _tool_slot_caption(tool)
	elif _encountered.has(&"dossier_and_shop") and not _dossier_opened:
		target = hud.get_tutorial_target(&"dossier")
		caption = "PRESS [TAB] TO BUY UPGRADES"
	_markers.show_spotlight(target, caption, hud.is_tech_tree_open())


func _shop_caption(tool: StringName, target: Control) -> String:
	var product: EquipmentProduct = DirectiveEconomy.EQUIPMENT_CATALOG.find_product(tool)
	var label: String = "UV LAMP" if tool == &"uv_light" else product.display_name.to_upper()
	if not hud.is_tech_tree_open():
		if Directives.balance < product.price:
			return "[TAB] %s · %d CR · HAVE %d CR" % [label, product.price, Directives.balance]
		return "[TAB] BUY %s · %d CR" % [label, product.price]
	if target == hud.get_tutorial_target(&"catalog"):
		return "OPEN TOOLS & AMENITIES FOR %s" % label
	if hud.is_tutorial_order_target(target):
		return "CLICK INSTALL · %d CR" % product.price
	if hud.is_tutorial_requirement_target(target):
		return "REQUIREMENTS FOR %s" % label
	if Directives.owns_equipment(tool):
		return "INSTALLED · CHOOSE ANOTHER CARD"
	if Directives.balance < product.price:
		return "%s · NEED %d MORE CR" % [label, product.price - Directives.balance]
	return "CLICK %s · %d CR" % [label, product.price]


func _tool_slot_caption(tool: StringName) -> String:
	match tool:
		&"uv_light": return "UV LAMP [1] / [V]"
		&"seal_cutters": return "SEAL CUTTERS [2] / [Q]"
		&"lockpick": return "LOCKPICK [3] / [Q]"
		&"decoder": return "DIAL DECODER [4] / [Q]"
	return ""


func _update_world_marker(camera: Camera3D) -> void:
	var target: Node3D
	var caption: String
	var height: float = 0.8
	if not hud.is_tech_tree_open():
		if _needs_board_review():
			target = board
			caption = "READ SECURITY BOARD"
			height = BOARD_MARKER_HEIGHT
		elif _start_ready and is_instance_valid(_guided_case) and not _bag_docked and not _bag_in_cage and not _lift_used and not _known_at_start.has(&"directives_and_tubes"):
			var carrying_starter: bool = player.interaction.held_item == _guided_case
			target = workbench if carrying_starter else _guided_case
			caption = "DROP ON BENCH [E]" if carrying_starter else "GRAB BLUE CASE [E]"
		elif _review_hint:
			target = workbench
			caption = "INSPECT SUSPECT CASE!"
		elif not _shelf_timer.is_stopped():
			target = shelf
			caption = "SHOW OFF ON SHELF [E]"
		elif _archive_ready and not _lift_used and is_instance_valid(_guided_case) and (
			_completed_steps.has(&"directives_and_tubes") or _known_at_start.has(&"directives_and_tubes")
		):
			if _bag_in_cage:
				target = lift_button
				caption = "LAUNCH [E] (OR ADD MORE BAGS)"
				height = 0.18
			elif player.interaction.held_item == _guided_case:
				target = archive.archive_cage
				caption = "TOSS IN CAGE [RMB] (1+ BAGS)"
				height = 1.0
			elif not player.is_inspecting():
				target = _guided_case
				var luggage: Suitcase = _guided_case as Suitcase
				caption = "INSPECT [F]" if luggage != null and luggage.opening.get_lid_progress() > 0.0 else "GRAB CASE [E]"
		elif _summon_hint and not is_instance_valid(workbench.get("item")):
			target = workbench
			caption = "SUMMON NEXT BAG [E]"
	_markers.show_waypoint(camera, null if _markers.has_detail_marker() else target, caption, height)


func _update_detail_marker(camera: Camera3D, tool: StringName) -> void:
	_markers.show_anchor(camera, null, "", 0.0)
	if _has_overlay() or camera == null:
		return
	if _needs_board_review():
		_markers.show_focus(camera, board.get_tutorial_portrait(), "WANTED! MATCH THIS", 0.0, 0.11)
		return
	if _encountered.has(&"directives_and_tubes") and not _completed_steps.has(&"directives_and_tubes"):
		_show_sorting_focus(camera)
		return
	if not player.is_inspecting():
		return
	var luggage: Suitcase = _guided_case as Suitcase if is_instance_valid(_guided_case) else null
	if luggage != null and workbench.get("item") == luggage:
		if _archive_ready and not _lift_used:
			if luggage.opening.get_lid_progress() > 0.0:
				_markers.show_focus(camera, luggage.opening.lid_grip, "DRAG IT SHUT [LMB]", 0.0, 0.075)
			else:
				_markers.show_focus(camera, luggage, "EXIT BENCH VIEW [F]", 0.15, 0.12)
			return
		if _encountered.has(&"inspection_basics") and not _completed_steps.has(&"inspection_basics"):
			var zipper: Node3D = _bench_hints.get_starter_zipper()
			if zipper != null:
				_markers.show_focus(camera, zipper, "UNZIP! [LMB] + DRAG", 0.0, 0.025)
			else:
				_markers.show_focus(camera, luggage.opening.lid_grip, "POP THE LID! [LMB]", 0.0, 0.075)
			return
	if tool == &"uv_light" and Directives.is_equipment_active(tool):
		var clue: Node3D = _bench_hints.get_tool_focus(tool)
		if clue != null:
			_markers.show_focus(camera, clue, "SHINE UV ON CLUE [V]", 0.03, 0.08)
			return
	if tool == &"seal_cutters" or tool == &"lockpick":
		if Directives.is_equipment_active(tool):
			var hint: String = "CUT SEAL [LMB]" if tool == &"seal_cutters" else "PICK LOCK [LMB] · HIT ZONE [SPACE]"
			_markers.show_focus(camera, _bench_hints.get_tool_focus(tool), hint, 0.03, 0.065)
		return
	var dial: Node3D = _bench_hints.get_active_dial_target()
	if dial != null:
		if tool != &"uv_light" or Directives.is_equipment_active(tool):
			var caption: String = "USE DECODER [LMB]" if tool == &"decoder" and hud.get_equipped_tool() == tool else "SPIN DIALS [LMB]"
			_markers.show_focus(camera, dial, caption, 0.015, 0.12)
		return
	_markers.show_focus(camera, _bench_hints.get_active_latch_target(), "RELEASE LATCH [LMB]", 0.0, 0.045)


func _show_sorting_focus(camera: Camera3D) -> void:
	var find: FindItem = player.interaction.get_active_find() as FindItem
	if is_instance_valid(find) and find.source_baggage == _guided_case:
		var banned: bool = Directives.is_item_prohibited(find.item_id)
		var tube: SortingTube = red_tube if banned else green_tube
		var caption: String = "BANNED! RED TUBE" if banned else "SAFE! GREEN TUBE"
		_markers.show_focus(camera, tube.get_intake_target(), caption + "  " + _sorting_progress_text(), 0.0, 0.13)
	elif player.is_inspecting():
		if _archive_ready and is_instance_valid(_guided_case) and workbench.get("item") == _guided_case:
			var luggage: Suitcase = _guided_case as Suitcase
			_markers.show_focus(camera, luggage.opening.lid_grip, "DRAG LID SHUT [LMB]", 0.0, 0.075)
			return
		var match_item: FindItem = _bench_hints.get_board_match()
		if not _board_match_timer.is_stopped() and is_instance_valid(match_item):
			_markers.show_focus(camera, match_item, "BUSTED! ON THE BOARD", 0.05, 0.07)
		else:
			var target: SortingTube = green_tube if _banned_sorted >= PRACTICE_BANNED_REQUIRED else red_tube
			_markers.show_anchor(camera, target.get_intake_target(), _sorting_progress_text(), 0.08)


## Keeps the board objective available after the starter has been picked up.
func _needs_board_review() -> bool:
	return _starter_picked_up and is_instance_valid(_guided_case) and not _board_done and not _bag_in_cage and not _lift_used \
		and not _known_at_start.has(&"directives_and_tubes") and not _completed_steps.has(&"inspection_basics")


## Starts the reading timer while the player faces the nearby board.
func _update_board_focus(camera: Camera3D) -> void:
	if camera == null:
		_board_timer.stop()
		return
	var board_offset: Vector3 = board.global_position + Vector3.UP * BOARD_MARKER_HEIGHT - camera.global_position
	var in_reading_range: bool = board_offset.length_squared() <= 16.0
	var gaze: Vector3 = -camera.global_basis.z
	var alignment: float = gaze.dot(board_offset.normalized())
	var portrait: Marker3D = board.get_tutorial_portrait()
	if portrait != null:
		alignment = maxf(alignment, gaze.dot(camera.global_position.direction_to(portrait.global_position)))
	var facing_board: bool = in_reading_range and alignment >= 0.97
	if not facing_board:
		_board_timer.stop()
	elif _board_timer.is_stopped():
		_board_timer.start()
