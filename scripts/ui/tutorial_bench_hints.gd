class_name TutorialBenchHints
extends Node

## Reads the mechanisms and contents of the actual case the player handles.

signal step_discovered(step: StringName)
## Reports the successful opening or lock release taught by a card.
signal step_completed(step: StringName)
signal secret_found(item: FindItem)

const LID_ACCESS_PROGRESS: float = 0.45

@export var interaction: RayCast3D

var _watched_case: Suitcase
var _lid_access_reported: bool = false
var _tool_hints: Dictionary[StringName, BaggageLock] = {}
var _hinted_tools: Array[StringName] = []


## Connects the real player interaction so the same cases drive the tutorial.
func _ready() -> void:
	interaction.connect(&"item_picked_up", _on_item_picked_up)
	interaction.connect(&"baggage_docked_on_workbench", watch_case)
	interaction.connect(&"find_drag_started", _on_find_drag_started)


## Observes docked or summoned luggage and checks its present locks.
func watch_case(body: RigidBody3D) -> void:
	var luggage: Suitcase = body as Suitcase
	if luggage == null or luggage.opening == null:
		return
	_check_locks(luggage)
	if luggage == _watched_case:
		return
	if is_instance_valid(_watched_case):
		_watched_case.opening.lid_progress_changed.disconnect(_on_lid_progress_changed)
		_watched_case.get_compartment().item_taken_out.disconnect(_on_find_moved)
	_watched_case = luggage
	_lid_access_reported = false
	luggage.opening.lid_progress_changed.connect(_on_lid_progress_changed)
	luggage.get_compartment().item_taken_out.connect(_on_find_moved)
	_on_lid_progress_changed(luggage.opening.get_lid_progress())


## Returns the tool required by the current obstacle, if any.
func get_tool_hint() -> StringName:
	var tools: Array[StringName] = _tool_hints.keys()
	return tools.back() if not tools.is_empty() else &""


## Finds the unfastened zipper pull on the starter's workbench model.
func get_starter_zipper() -> Node3D:
	if not is_instance_valid(_watched_case) or not _watched_case.is_in_group(&"tutorial_starter"):
		return null
	for lock: BaggageLock in _watched_case.opening.locks:
		if lock.slider != null and not lock.is_released():
			return lock.slider
	return null


## Finds a live item from the current starter case that matches the board.
func get_board_match() -> FindItem:
	if not is_instance_valid(_watched_case) or not _watched_case.is_in_group(&"tutorial_starter"):
		return null
	for item: FindItem in _watched_case.get_compartment().live_items.values():
		if is_instance_valid(item) and Directives.is_item_prohibited(item.item_id):
			return item
	return null


## Locates an outstanding obstacle or clue on the currently docked suitcase.
func get_tool_focus(tool: StringName) -> Node3D:
	var lock: BaggageLock = _tool_hints.get(tool) as BaggageLock
	if not is_instance_valid(lock) or not is_instance_valid(_watched_case) or not _watched_case.opening.locks.has(lock):
		return null
	if tool == &"uv_light" and _watched_case.puzzle != null:
		return _watched_case.puzzle.get_uv_clue_target()
	return lock.targets.front() if not lock.targets.is_empty() else lock


func _on_item_picked_up(body: RigidBody3D) -> void:
	if body is FindItem:
		_check_secret(body as FindItem)
	elif body is Suitcase:
		_check_locks(body as Suitcase)


func _on_lid_progress_changed(progress: float) -> void:
	if _lid_access_reported or progress < LID_ACCESS_PROGRESS or not _watched_case.is_in_group(&"tutorial_starter"):
		return
	_lid_access_reported = true
	step_completed.emit(&"inspection_basics")
	step_discovered.emit(&"directives_and_tubes")
	if _watched_case.is_empty_for_archive():
		step_discovered.emit(&"archive_lift")


func _on_find_moved(item: FindItem) -> void:
	_on_find_drag_started(item)
	if is_instance_valid(_watched_case) and _watched_case.is_in_group(&"tutorial_starter") and _watched_case.is_empty_for_archive():
		step_discovered.emit(&"archive_lift")


func _on_find_drag_started(item: FindItem) -> void:
	_check_secret(item)


func _check_secret(item: FindItem) -> void:
	if FindItemRegistry.SECRET_ITEM_IDS.has(item.item_id):
		step_discovered.emit(&"jit_shelf_comfort")
		secret_found.emit(item)


func _check_locks(luggage: Suitcase) -> void:
	if luggage.opening == null:
		return
	for lock: BaggageLock in luggage.opening.locks:
		if lock.is_released():
			continue
		match lock.attachment:
			BaggageLock.Attachment.SEAL:
				step_discovered.emit(&"jit_seals_padlocks")
				_watch_lock_completion(lock, &"jit_seals_padlocks")
				_set_tool_hint(lock, &"seal_cutters")
			BaggageLock.Attachment.PADLOCK:
				step_discovered.emit(&"jit_seals_padlocks")
				_watch_lock_completion(lock, &"jit_seals_padlocks")
				_set_tool_hint(lock, &"lockpick")
			_:
				if not lock.dials.is_empty():
					step_discovered.emit(&"jit_dial_locks")
					_watch_lock_completion(lock, &"jit_dial_locks")
					if luggage.puzzle != null and luggage.puzzle.has_uv_clue():
						_set_tool_hint(lock, &"uv_light")


func _watch_lock_completion(lock: BaggageLock, step: StringName) -> void:
	var complete: Callable = _on_lock_released.bind(step)
	if not lock.released.is_connected(complete):
		lock.released.connect(complete, CONNECT_ONE_SHOT)


func _on_lock_released(step: StringName) -> void:
	step_completed.emit(step)


func _set_tool_hint(lock: BaggageLock, tool: StringName) -> void:
	if _hinted_tools.has(tool):
		return
	_hinted_tools.append(tool)
	_tool_hints[tool] = lock
	lock.released.connect(_on_lock_cleared.bind(tool), CONNECT_ONE_SHOT)
	lock.tree_exiting.connect(_on_lock_cleared.bind(tool), CONNECT_ONE_SHOT)


func _on_lock_cleared(tool: StringName) -> void:
	_tool_hints.erase(tool)
