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
	if luggage.is_in_group(&"tutorial_starter") and luggage != _starter:
		_starter = luggage
		_lid_access_reported = false
		luggage.opening.lid_progress_changed.connect(_on_lid_progress_changed)
		luggage.get_compartment().item_taken_out.connect(_on_find_moved)
		_on_lid_progress_changed(luggage.opening.get_lid_progress())


## Returns the next lock the player can actually operate on the bench.
func get_active_lock() -> BaggageLock:
	var luggage: Suitcase = _active_case()
	if not is_instance_valid(luggage) or luggage.opening == null:
		return null
	var closure: BaggageLock
	for lock: BaggageLock in luggage.opening.locks:
		if lock.is_released() or lock.is_blocked():
			continue
		if lock.attachment != BaggageLock.Attachment.STANDARD:
			return lock
		if closure == null:
			closure = lock
	return closure


## Chooses a tool only if it solves the current obstacle.
func get_tool_hint(equipped: StringName = &"") -> StringName:
	var lock: BaggageLock = get_active_lock()
	if lock == null or lock.is_releasing():
		return &""
	return _required_tool(_active_case(), lock, equipped)


## Returns one lesson for the live mechanism and the player's current tools.
func get_lock_step(equipped: StringName) -> StringName:
	var lock: BaggageLock = get_active_lock()
	if lock == null or lock.is_releasing():
		return &""
	var tool: StringName = _required_tool(_active_case(), lock, equipped)
	if tool != &"" and not _economy.is_equipment_active(tool):
		return &"jit_defer_locked_bag" if must_defer(tool) else &""
	match tool:
		&"seal_cutters": return &"jit_security_seal"
		&"lockpick": return &"jit_padlock"
		&"uv_light": return &"jit_uv_ink"
		&"decoder": return &"jit_dial_decoder"
	if not lock.dials.is_empty():
		return &"jit_dial_locks"
	if _is_latch(lock):
		return &"jit_latch_cases"
	if lock.slider != null:
		return &"unzip_case"
	return &""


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
	var lock: BaggageLock = get_active_lock()
	return _lock_target(lock) if lock != null and _is_latch(lock) else null


## Locates the dial housing so the frame can cover all three wheels.
func get_active_dial_target() -> Node3D:
	var lock: BaggageLock = get_active_lock()
	return lock if lock != null and not lock.dials.is_empty() else null


## Locates a tool's physical target on the current case.
func get_tool_focus(tool: StringName) -> Node3D:
	if tool == &"uv_light":
		var luggage: Suitcase = _active_case()
		return luggage.puzzle.get_uv_clue_target() if is_instance_valid(luggage) and luggage.puzzle != null else null
	var lock: BaggageLock = get_active_lock()
	return _lock_target(lock) if lock != null else null


func _active_case() -> Suitcase:
	return workbench.get("item") as Suitcase


func _on_item_picked_up(body: RigidBody3D) -> void:
	if body is FindItem:
		_check_secret(body as FindItem)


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
		secret_found.emit(item)


func _required_tool(luggage: Suitcase, lock: BaggageLock, equipped: StringName) -> StringName:
	match lock.attachment:
		BaggageLock.Attachment.SEAL:
			return &"seal_cutters"
		BaggageLock.Attachment.PADLOCK:
			return &"lockpick"
	if lock.dials.is_empty():
		return &""
	var hidden_code: bool = luggage.puzzle != null and luggage.puzzle.has_uv_clue() and not luggage.puzzle.has_revealed_uv_clue()
	if _economy.is_equipment_active(&"decoder") and (equipped == &"decoder" or (hidden_code and equipped != &"uv_light")):
		return &"decoder"
	if hidden_code:
		return &"uv_light"
	return &""


func _is_latch(lock: BaggageLock) -> bool:
	return lock.attachment == BaggageLock.Attachment.STANDARD and lock.drag_path == null and lock.dials.is_empty()


func _lock_target(lock: BaggageLock) -> Node3D:
	return lock.targets.front() if not lock.targets.is_empty() else lock
