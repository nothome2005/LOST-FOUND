class_name TutorialBenchHints
extends Node

## Reads the locks and contents of the case the player is handling.

signal step_discovered(step: StringName)
## Reports a successful opening or lock release.
signal step_completed(step: StringName)
signal starter_ready_for_archive
signal starter_closed_empty
signal secret_found(item: FindItem)

const LID_ACCESS_PROGRESS: float = 0.45

@export var interaction: RayCast3D
## Lets hints follow the current bench occupant after the player puts down a bag.
@export var workbench: StaticBody3D

@onready var _economy: DirectiveEconomy = get_node("/root/Directives") as DirectiveEconomy

var _starter: Suitcase
var _lid_access_reported: bool = false


func _ready() -> void:
	interaction.connect(&"item_picked_up", _on_item_picked_up)
	interaction.connect(&"baggage_docked_on_workbench", watch_case)
	interaction.connect(&"find_drag_started", _check_secret)


## Reads the mechanisms on a newly docked or summoned case.
func watch_case(body: RigidBody3D) -> void:
	var luggage: Suitcase = body as Suitcase
	if luggage == null or luggage.opening == null:
		return
	_check_locks(luggage)
	if luggage.is_in_group(&"tutorial_starter") and luggage != _starter:
		_starter = luggage
		_lid_access_reported = false
		luggage.opening.lid_progress_changed.connect(_on_lid_progress_changed)
		luggage.get_compartment().item_taken_out.connect(_on_find_moved)
		_on_lid_progress_changed(luggage.opening.get_lid_progress())


## Returns the tool for the current obstacle, including an owned optional decoder.
func get_tool_hint() -> StringName:
	var luggage: Suitcase = _active_case()
	if not is_instance_valid(luggage) or luggage.opening == null:
		return &""
	var optional_tool: StringName = &""
	for lock: BaggageLock in luggage.opening.locks:
		if lock.is_released():
			continue
		var tool: StringName = _required_tool(luggage, lock)
		if tool != &"":
			return tool
		if not lock.dials.is_empty() and _economy.is_equipment_active(&"decoder"):
			optional_tool = &"decoder"
	return optional_tool


## Checks the live catalog state used by both discovery and the Dossier spotlight.
func must_defer(tool: StringName) -> bool:
	var product: EquipmentProduct = DirectiveEconomy.EQUIPMENT_CATALOG.find_product(tool)
	return product != null and not _economy.owns_equipment(tool) and _economy.balance < product.price


## Finds the unfastened zipper pull on the starter's workbench model.
func get_starter_zipper() -> Node3D:
	if not is_instance_valid(_starter):
		return null
	for lock: BaggageLock in _starter.opening.locks:
		if lock.slider != null and not lock.is_released():
			return lock.slider
	return null


## Finds a live item from the starter case that matches the board.
func get_board_match() -> FindItem:
	if not is_instance_valid(_starter):
		return null
	for item: FindItem in _starter.get_compartment().live_items.values():
		if is_instance_valid(item) and _economy.is_item_prohibited(item.item_id):
			return item
	return null


## Locates the next unreleased toggle latch.
func get_active_latch_target() -> Node3D:
	var luggage: Suitcase = _active_case()
	if not is_instance_valid(luggage) or luggage.opening == null:
		return null
	for lock: BaggageLock in luggage.opening.locks:
		if not lock.is_released() and _is_latch(lock):
			return _lock_target(lock)
	return null


## Locates the dial housing so the frame can cover all three wheels.
func get_active_dial_target() -> Node3D:
	var luggage: Suitcase = _active_case()
	if not is_instance_valid(luggage) or luggage.opening == null:
		return null
	for lock: BaggageLock in luggage.opening.locks:
		if not lock.is_released() and not lock.dials.is_empty():
			return lock
	return null


## Locates a tool's physical target on the current case.
func get_tool_focus(tool: StringName) -> Node3D:
	var luggage: Suitcase = _active_case()
	if not is_instance_valid(luggage) or luggage.opening == null:
		return null
	for lock: BaggageLock in luggage.opening.locks:
		if lock.is_released() or _required_tool(luggage, lock) != tool:
			continue
		if tool == &"uv_light":
			return null if luggage.puzzle.has_revealed_uv_clue() else luggage.puzzle.get_uv_clue_target()
		return _lock_target(lock)
	return null


func _active_case() -> Suitcase:
	var held_item: RigidBody3D = interaction.get("held_item") as RigidBody3D
	if held_item is Suitcase:
		return held_item as Suitcase
	return workbench.get("item") as Suitcase


func _on_item_picked_up(body: RigidBody3D) -> void:
	if body is FindItem:
		_check_secret(body as FindItem)
	elif body is Suitcase:
		_check_locks(body as Suitcase)


func _on_lid_progress_changed(progress: float) -> void:
	if not _lid_access_reported and progress >= LID_ACCESS_PROGRESS:
		_lid_access_reported = true
		step_completed.emit(&"inspection_basics")
		step_discovered.emit(&"directives_and_tubes")
	if _lid_access_reported and _starter.is_empty_for_archive():
		starter_ready_for_archive.emit()
		if is_zero_approx(progress):
			starter_closed_empty.emit()


func _on_find_moved(item: FindItem) -> void:
	_check_secret(item)
	if _starter.is_empty_for_archive():
		starter_ready_for_archive.emit()
		if is_zero_approx(_starter.opening.get_lid_progress()):
			starter_closed_empty.emit()


func _check_secret(item: FindItem) -> void:
	if FindItemRegistry.SECRET_ITEM_IDS.has(item.item_id):
		step_discovered.emit(&"jit_shelf_comfort")
		secret_found.emit(item)


func _check_locks(luggage: Suitcase) -> void:
	if luggage.opening == null:
		return
	var has_attachment: bool = false
	for lock: BaggageLock in luggage.opening.locks:
		has_attachment = has_attachment or lock.attachment != BaggageLock.Attachment.STANDARD
		if lock.is_released():
			continue
		var tool: StringName = _required_tool(luggage, lock)
		var step: StringName = &""
		match tool:
			&"seal_cutters": step = &"jit_security_seal"
			&"lockpick": step = &"jit_padlock"
			&"uv_light": step = &"jit_uv_ink"
			_:
				if not lock.dials.is_empty():
					step = &"jit_dial_locks"
		if step != &"":
			_discover_lock(lock, step)
		if tool != &"" and must_defer(tool):
			step_discovered.emit(&"jit_defer_locked_bag")
	if not has_attachment:
		for lock: BaggageLock in luggage.opening.locks:
			if not lock.is_released() and _is_latch(lock):
				_discover_lock(lock, &"jit_latch_cases")


func _discover_lock(lock: BaggageLock, step: StringName) -> void:
	step_discovered.emit(step)
	var complete: Callable = _on_lock_released.bind(lock, step)
	if not lock.released.is_connected(complete):
		lock.released.connect(complete, CONNECT_ONE_SHOT)


func _on_lock_released(lock: BaggageLock, step: StringName) -> void:
	if step == &"jit_latch_cases":
		var luggage: Suitcase = _active_case()
		if is_instance_valid(luggage) and luggage.opening.locks.has(lock) and get_active_latch_target() != null:
			return
	step_completed.emit(step)


func _required_tool(luggage: Suitcase, lock: BaggageLock) -> StringName:
	match lock.attachment:
		BaggageLock.Attachment.SEAL:
			return &"seal_cutters"
		BaggageLock.Attachment.PADLOCK:
			return &"lockpick"
	if not lock.dials.is_empty() and luggage.puzzle != null and luggage.puzzle.has_uv_clue():
		return &"uv_light"
	return &""


func _is_latch(lock: BaggageLock) -> bool:
	return lock.attachment == BaggageLock.Attachment.STANDARD and lock.drag_path == null and lock.dials.is_empty()


func _lock_target(lock: BaggageLock) -> Node3D:
	return lock.targets.front() if not lock.targets.is_empty() else lock
