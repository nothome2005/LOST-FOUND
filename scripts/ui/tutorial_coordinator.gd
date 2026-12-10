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
@export var ramp: Node3D
@export var shelf: Node3D

@onready var _notebook: TutorialNotebook = %TutorialNotebook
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
var _bag_docked: bool = false
var _legal_sorted: int = 0
var _banned_sorted: int = 0
var _archive_ready: bool = false
var _board_done: bool = false
var _bag_in_cage: bool = false
var _lift_used: bool = false
var _dossier_opened: bool = false
var _catalog_hint: bool = false
var _apron_reached: bool = false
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
	red_tube.item_sorted.connect(_on_item_sorted.bind(SortingTube.TubeMode.PROHIBITED))
	green_tube.item_sorted.connect(_on_item_sorted.bind(SortingTube.TubeMode.PERMITTED))
	archive.luggage_detector.body_entered.connect(_on_cage_entered)
	archive.luggage_detector.body_exited.connect(_on_cage_exited)
	archive.cycle_started.connect(_on_lift_started)
	player.interaction.baggage_action_blocked.connect(_on_baggage_action_blocked)


func _process(_delta: float) -> void:
	var blocked: bool = _has_overlay()
	_notebook.set_surface_visible(not blocked)
	_notebook.set_bench_pointer_active(not blocked and not _manual and player.is_inspecting())
	_markers.visible = Settings.show_tutorial_hints and not get_tree().paused and (not blocked or hud.is_tech_tree_open())
	if _markers.visible:
		_update_markers()
	if blocked or _manual or not _markers.visible:
		_board_timer.stop()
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
		_notebook.dismiss()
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
	if _active_step == step:
		_notebook.dismiss()


## Opens the discovered pages for review without pausing the shift.
func toggle_manual() -> void:
	if _manual:
		_notebook.dismiss()
		return
	if _seen_steps().is_empty():
		_mark_step_seen(&"inspection_basics")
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
	return _replay_seen_steps if _notebook.always_restart_tutorial else Settings.seen_tutorial_steps


## Records discoveries in memory during an editor-configured replay.
func _mark_step_seen(step: StringName) -> void:
	if _notebook.always_restart_tutorial:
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
		_on_start_timer()


func _on_notebook_closed() -> void:
	_active_step = &""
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
	discover(&"inspection_basics")


func _on_pickup(body: RigidBody3D) -> void:
	if body.is_in_group(&"tutorial_starter"):
		_guided_case = body


func _on_docked(body: RigidBody3D) -> void:
	if body.is_in_group(&"tutorial_starter"):
		_guided_case = body
		_bag_docked = true
		_board_timer.stop()
	_review_hint = false


func _on_bench_step(step: StringName) -> void:
	if step == &"directives_and_tubes" and not _encountered.has(step) and not _known_at_start.has(step):
		_board_match_timer.start()
	if step == &"archive_lift" and _encountered.has(&"directives_and_tubes") and not _completed_steps.has(&"directives_and_tubes"):
		_archive_ready = true
		return
	discover(step)


func _on_item_sorted(_item_id: StringName, correct_tube: bool, mode: SortingTube.TubeMode) -> void:
	if not _encountered.has(&"directives_and_tubes") or _completed_steps.has(&"directives_and_tubes"):
		return
	if not correct_tube:
		if Settings.show_tutorial_hints:
			var hint: String = "Whoa, that's contraband! Use the red tube." if mode == SortingTube.TubeMode.PERMITTED else "Totally harmless! Toss it in the green tube."
			hud.show_speech(hint, false)
		return
	if mode == SortingTube.TubeMode.PERMITTED:
		_legal_sorted = mini(_legal_sorted + 1, PRACTICE_LEGAL_REQUIRED)
	else:
		_banned_sorted = mini(_banned_sorted + 1, PRACTICE_BANNED_REQUIRED)
	if _legal_sorted >= PRACTICE_LEGAL_REQUIRED and _banned_sorted >= PRACTICE_BANNED_REQUIRED:
		_complete_step(&"directives_and_tubes")
		if _archive_ready:
			_archive_ready = false
			discover(&"archive_lift")
	elif _active_step == &"directives_and_tubes":
		_notebook.set_objective_progress(_sorting_progress_text())


func _sorting_progress_text() -> String:
	return "GREEN %d/%d  ·  RED %d/%d" % [_legal_sorted, PRACTICE_LEGAL_REQUIRED, _banned_sorted, PRACTICE_BANNED_REQUIRED]


func _on_board_done() -> void:
	_board_done = true


func _on_baggage_action_blocked(reason: StringName) -> void:
	if not Settings.show_tutorial_hints:
		return
	if reason == &"zipper_locked" and _active_step == &"inspection_basics":
		hud.show_speech("HOLD ON — UNZIP IT ALL THE WAY FIRST!", false)
	elif reason == &"lid_open" and _encountered.has(&"archive_lift") and not _lift_used:
		hud.show_speech("CLOSE THE LID TO PICK UP", false)


func _on_cage_entered(body: Node3D) -> void:
	if _is_archive_case(body):
		_bag_in_cage = true


func _on_cage_exited(exiting: Node3D) -> void:
	_bag_in_cage = false
	for body: Node3D in archive.luggage_detector.get_overlapping_bodies():
		if _is_archive_case(body) and body != exiting:
			_bag_in_cage = true


func _is_archive_case(body: Node3D) -> bool:
	return body is Suitcase and (not is_instance_valid(_guided_case) or body == _guided_case)


func _on_lift_started() -> void:
	if _encountered.has(&"archive_lift") and _bag_in_cage:
		_lift_used = true
		_complete_step(&"archive_lift")


func _on_arrival() -> void:
	discover(&"dossier_and_shop")


func _on_dossier_opened() -> void:
	_catalog_hint = _encountered.has(&"dossier_and_shop") and not _dossier_opened
	_dossier_opened = _encountered.has(&"dossier_and_shop")
	if _dossier_opened:
		_complete_step(&"dossier_and_shop")


func _on_ramp_entered(body: Node3D) -> void:
	if body == player and _encountered.has(&"dossier_and_shop"):
		_apron_reached = true


func _on_equipment_purchased(id: StringName) -> void:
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
	var camera: Camera3D = get_viewport().get_camera_3d()
	_update_world_marker(camera)
	var tool: StringName = _bench_hints.get_tool_hint()
	_update_detail_marker(camera, tool)
	_update_hud_spotlight(tool)


func _update_hud_spotlight(tool: StringName) -> void:
	var target: Control
	var caption: String
	if hud.is_tech_tree_open():
		if tool != &"" and not Directives.owns_equipment(tool):
			var product: EquipmentProduct = DirectiveEconomy.EQUIPMENT_CATALOG.find_product(tool)
			if product != null:
				target = hud.get_tutorial_target(tool)
				caption = "%s · %d CR" % [product.display_name.to_upper(), product.price]
		elif _catalog_hint:
			target = hud.get_tutorial_target(&"catalog")
			caption = "CATALOG"
			_catalog_hint = _catalog_hint and target != null
	elif tool != &"":
		var product: EquipmentProduct = DirectiveEconomy.EQUIPMENT_CATALOG.find_product(tool)
		if product != null and not Directives.owns_equipment(tool):
			target = hud.get_tutorial_target(&"dossier")
			var label: String = "UV LAMP" if tool == &"uv_light" else product.display_name.to_upper()
			caption = "NEED: %s (%d CR)" % [label, product.price]
		elif Directives.is_equipment_active(tool):
			target = hud.get_tutorial_target(tool)
			caption = "FLASH UV LAMP [V] / [1]" if tool == &"uv_light" else ("SNIPPERS READY [2]" if tool == &"seal_cutters" else "LOCKPICK READY [3]")
	elif _encountered.has(&"dossier_and_shop") and not _dossier_opened:
		target = hud.get_tutorial_target(&"dossier")
		caption = "OPEN DOSSIER [TAB]"
	_markers.show_spotlight(target, caption)


func _update_world_marker(camera: Camera3D) -> void:
	var target: Node3D
	var caption: String
	var height: float = 0.8
	if not hud.is_tech_tree_open():
		if _start_ready and not _bag_docked and not _known_at_start.has(&"directives_and_tubes"):
			var carrying_starter: bool = is_instance_valid(_guided_case) and player.interaction.held_item == _guided_case
			if carrying_starter:
				_update_board_focus(camera)
				target = workbench if _board_done else board
				caption = "DROP ON BENCH [E]" if _board_done else "READ SECURITY BOARD"
				height = 0.8 if _board_done else BOARD_MARKER_HEIGHT
			else:
				_board_timer.stop()
				target = _guided_case if is_instance_valid(_guided_case) else null
				caption = "GRAB BLUE CASE [E]"
		elif _review_hint:
			target = workbench
			caption = "INSPECT SUSPECT CASE!"
		elif not _shelf_timer.is_stopped():
			target = shelf
			caption = "SHOW OFF ON SHELF [E]"
		elif _encountered.has(&"archive_lift") and not _lift_used and _active_step != &"directives_and_tubes":
			if _bag_in_cage:
				target = lift_button
				caption = "LAUNCH LIFT! [E]"
				height = 0.18
			elif not is_instance_valid(_guided_case) or player.interaction.held_item == _guided_case:
				target = archive.archive_cage
				caption = "CHUCK IN CAGE [RMB]"
				height = 1.0
			elif not player.is_inspecting():
				target = _guided_case
				var luggage: Suitcase = _guided_case as Suitcase
				caption = "INSPECT [F]" if luggage != null and luggage.opening.get_lid_progress() > 0.0 else "GRAB CASE [E]"
		elif _encountered.has(&"dossier_and_shop") and not _apron_reached:
			target = ramp
			caption = "CHECK OUT THE AN-225!"
		elif _summon_hint and not is_instance_valid(workbench.get("item")):
			target = workbench
			caption = "SUMMON NEXT BAG [E]"
	_markers.show_waypoint(camera, target, caption, height)


func _update_detail_marker(camera: Camera3D, tool: StringName) -> void:
	_markers.show_anchor(camera, null, "", 0.0)
	if _has_overlay() or camera == null:
		return
	if _start_ready and not _board_done and not _bag_docked and is_instance_valid(_guided_case) and player.interaction.held_item == _guided_case:
		_markers.show_focus(camera, board.get_tutorial_portrait(), "WANTED! MATCH THIS", 0.0, 0.11)
		return
	if _encountered.has(&"directives_and_tubes") and not _completed_steps.has(&"directives_and_tubes"):
		_show_sorting_focus(camera)
		return
	if not player.is_inspecting():
		return
	var luggage: Suitcase = _guided_case as Suitcase if is_instance_valid(_guided_case) else null
	if luggage != null and player.interaction.get_inspection_item() == luggage:
		if _encountered.has(&"archive_lift") and not _lift_used:
			if luggage.opening.get_lid_progress() > 0.0:
				_markers.show_focus(camera, luggage.opening.lid_grip, "DRAG IT SHUT [LMB]", 0.0, 0.075)
			else:
				_markers.show_focus(camera, luggage, "STEP BACK [F]", 0.15, 0.12)
			return
		if _encountered.has(&"inspection_basics") and not _completed_steps.has(&"inspection_basics"):
			var zipper: Node3D = _bench_hints.get_starter_zipper()
			if zipper != null:
				_markers.show_focus(camera, zipper, "UNZIP! [LMB] + DRAG", 0.0, 0.025)
			else:
				_markers.show_focus(camera, luggage.opening.lid_grip, "POP THE LID! [LMB]", 0.0, 0.075)
			return
	if tool != &"" and Directives.is_equipment_active(tool):
		var hint: String = "SHINE UV ON CLUE [V]" if tool == &"uv_light" else "CRACK LOCK! [LMB]"
		_markers.show_focus(camera, _bench_hints.get_tool_focus(tool), hint, 0.03, 0.08)


func _show_sorting_focus(camera: Camera3D) -> void:
	var find: FindItem = player.interaction.get_active_find() as FindItem
	if is_instance_valid(find) and not find.is_in_group(&"intake_bin"):
		var banned: bool = Directives.is_item_prohibited(find.item_id)
		var tube: SortingTube = red_tube if banned else green_tube
		var caption: String = "BANNED! RED TUBE" if banned else "SAFE! GREEN TUBE"
		_markers.show_focus(camera, tube, caption + "  " + _sorting_progress_text(), 0.27, 0.13)
	elif player.is_inspecting():
		var match_item: FindItem = _bench_hints.get_board_match()
		if not _board_match_timer.is_stopped() and is_instance_valid(match_item):
			_markers.show_focus(camera, match_item, "BUSTED! ON THE BOARD", 0.05, 0.07)
		else:
			var target: SortingTube = green_tube if _banned_sorted >= PRACTICE_BANNED_REQUIRED else red_tube
			_markers.show_anchor(camera, target, _sorting_progress_text(), 0.35)


## Advances the early board waypoint once the player has faced it long enough to read it.
func _update_board_focus(camera: Camera3D) -> void:
	if _board_done or camera == null:
		return
	var board_offset: Vector3 = board.global_position + Vector3.UP * BOARD_MARKER_HEIGHT - camera.global_position
	var in_reading_range: bool = board_offset.length_squared() <= 16.0
	var facing_board: bool = in_reading_range and -camera.global_basis.z.dot(board_offset.normalized()) >= 0.97
	if not facing_board:
		_board_timer.stop()
	elif _board_timer.is_stopped():
		_board_timer.start()
