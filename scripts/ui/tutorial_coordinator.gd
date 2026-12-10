extends CanvasLayer

## Queues first encounters and keeps the visible objective tied to its gameplay event.

## Lets the player use the field manual without sending page keys to movement.
signal manual_open_changed(active: bool)

@export_group("Scene links")
@export var player: CharacterBody3D
@export var hud: CanvasLayer
@export var baggage_root: Node3D
@export var workbench: Node3D
@export var board: Node3D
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

var _queue: Array[StringName] = []
var _encountered: Array[StringName] = []
var _completed_steps: Array[StringName] = []
var _active_step: StringName = &""
var _known_at_start: Array[StringName] = []
var _replay_seen_steps: Array[StringName] = []
var _manual: bool = false
var _start_ready: bool = false
var _bag_taken: bool = false
var _bag_docked: bool = false
var _sorted: bool = false
var _sorting_bag_empty: bool = false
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
	_known_at_start.assign(_seen_steps())
	Settings.tutorial_hints_changed.connect(_on_preference_changed)
	Directives.equipment_purchased.connect(_on_equipment_purchased)
	Directives.luggage_archived.connect(_on_luggage_archived)
	red_tube.item_sorted.connect(_on_item_sorted)
	green_tube.item_sorted.connect(_on_item_sorted)
	archive.luggage_detector.body_entered.connect(_on_cage_entered)
	archive.luggage_detector.body_exited.connect(_on_cage_exited)
	archive.cycle_started.connect(_on_lift_started)


func _process(_delta: float) -> void:
	var blocked: bool = _has_overlay()
	_notebook.set_surface_visible(not blocked)
	_notebook.set_bench_pointer_active(not blocked and not _manual and player.is_inspecting())
	_markers.visible = Settings.show_tutorial_hints and not get_tree().paused and (not blocked or hud.is_tech_tree_open())
	if _markers.visible:
		_update_markers()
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
	return get_tree().paused or player.is_terminal_open()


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
	if body is BaggageBase:
		_bag_taken = true


func _on_docked(_body: RigidBody3D) -> void:
	_bag_taken = true
	_bag_docked = true
	_review_hint = false


func _on_bench_step(step: StringName) -> void:
	if step == &"directives_and_tubes" and not _encountered.has(step) and not _known_at_start.has(step):
		_board_timer.start()
	if step == &"archive_lift":
		_sorting_bag_empty = true
		if _sorted:
			_complete_step(&"directives_and_tubes")
	discover(step)


func _on_item_sorted(_item_id: StringName, correct_tube: bool) -> void:
	if correct_tube:
		_sorted = true
		if _sorting_bag_empty:
			_complete_step(&"directives_and_tubes")


func _on_board_done() -> void:
	_board_done = true


func _on_cage_entered(body: Node3D) -> void:
	if body is Suitcase:
		_bag_in_cage = true


func _on_cage_exited(exiting: Node3D) -> void:
	_bag_in_cage = false
	for body: Node3D in archive.luggage_detector.get_overlapping_bodies():
		if body is Suitcase and body != exiting:
			_bag_in_cage = true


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
	_update_sorting_marker(camera)
	var tool: StringName = _bench_hints.get_tool_hint()
	var target: Control
	var caption: String
	if hud.is_tech_tree_open():
		if _catalog_hint or tool != &"" and not Directives.owns_equipment(tool):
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
			caption = "PRESS [V] / [1]" if tool == &"uv_light" else ("EQUIP [2]" if tool == &"seal_cutters" else "EQUIP [3]")
	elif _encountered.has(&"dossier_and_shop") and not _dossier_opened:
		target = hud.get_tutorial_target(&"dossier")
		caption = "OPEN DOSSIER [TAB]"
	_markers.show_spotlight(target, caption)


func _update_world_marker(camera: Camera3D) -> void:
	var target: Node3D
	var caption: String
	var height: float = 0.8
	if not hud.is_tech_tree_open():
		if _start_ready and not _bag_docked and _encountered.has(&"inspection_basics"):
			target = workbench if _bag_taken else _nearest_pile_bag()
			caption = "WORKBENCH" if _bag_taken else "PICK UP BAG"
		elif _review_hint:
			target = workbench
			caption = "INSPECT CASE"
		elif not _shelf_timer.is_stopped():
			target = shelf
			caption = "DISPLAY SHELF [E]"
		elif _encountered.has(&"archive_lift") and not _lift_used:
			target = lift_button if _bag_in_cage else archive.archive_cage
			caption = "START LIFT [E]" if _bag_in_cage else "ARCHIVE CAGE"
			height = 0.18 if _bag_in_cage else 1.0
		elif _encountered.has(&"dossier_and_shop") and not _apron_reached:
			target = ramp
			caption = "CARGO RAMP"
		elif _summon_hint and not is_instance_valid(workbench.get("item")):
			target = workbench
			caption = "SUMMON BAG [E]"
	_markers.show_waypoint(camera, target, caption, height)


func _update_sorting_marker(camera: Camera3D) -> void:
	var target: Node3D
	var caption: String
	var height: float = 0.35
	if not _sorted and _encountered.has(&"directives_and_tubes") and player.is_inspecting() and not hud.is_tech_tree_open():
		if not _board_done:
			target = board
			caption = "CHECK BOARD"
			height = 1.6
		else:
			var red: Vector3 = red_tube.global_position + Vector3.UP * 0.35
			target = green_tube if camera != null and not camera.is_position_in_frustum(red) else red_tube
			caption = "RED = BANNED  ·  GREEN = LEGAL"
	_markers.show_anchor(camera, target, caption, height)


func _nearest_pile_bag() -> Node3D:
	var nearest: Node3D
	var distance: float = INF
	for child: Node in baggage_root.get_children():
		var bag: BaggageBase = child as BaggageBase
		if bag == null or not bag.is_in_group(&"luggage") or bag.is_queued_for_deletion():
			continue
		var candidate: float = bag.global_position.distance_squared_to(player.global_position)
		if candidate < distance:
			nearest = bag
			distance = candidate
	return nearest
