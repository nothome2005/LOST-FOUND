class_name ArchiveReceiver
extends StaticBody3D

## Emits when the case has passed the hood and descended out of sight into the shaft.
signal case_stored(luggage: Suitcase)

enum IntakeBranch {
	MAIN = 0,
	AUTO = 1,
	CHUTE = 2,
}

## Speed of the powered transfer rollers and overhead return bridge.
@export_range(1.0, 12.0, 0.1, "suffix:m/s") var roller_speed: float = 7.4

@onready var _belt_wait: Marker3D = %BeltWait
@onready var _auto_entry: Marker3D = %AutoEntry
@onready var _auto_corner: Marker3D = %AutoCorner
@onready var _auto_wait: Marker3D = %AutoWait
@onready var _shop_entry: Marker3D = %WorkshopEntry
@onready var _shop_bend: Marker3D = %WorkshopBend
@onready var _shop_bridge_corner: Marker3D = %WorkshopBridgeCorner
@onready var _shop_wait: Marker3D = %WorkshopWait
@onready var _drop_mid: Marker3D = %DropMid
@onready var _merge: Marker3D = %Merge
@onready var _turn: Marker3D = %ShaftTurn
@onready var _mouth: Marker3D = %ReceiverMouth
@onready var _inside: Marker3D = %InsideReceiver
@onready var _discharge: Marker3D = %ShaftDischarge
@onready var _spacing: Timer = %CaseSpacing
@onready var _rollers: AnimationPlayer = %RollerAnimation
@onready var _main_branch: Node3D = %MainBranch
@onready var _auto_branch: Node3D = %AutoBranch
@onready var _workshop_full: Node3D = %WorkshopFull
@onready var _workshop_press: Node3D = %WorkshopPress
@onready var _cap_main: Node3D = %CapMain
@onready var _cap_workshop: Node3D = %CapWorkshop
@onready var _cap_auto: Node3D = %CapAuto
@onready var _main_deck_col: CollisionShape3D = %MainDeckCol0
@onready var _auto_deck_col: CollisionShape3D = %AutoDeckCol0
@onready var _auto_turn_col: CollisionShape3D = %AutoTurnCol
@onready var _workshop_lift_col: CollisionShape3D = %WorkshopLiftCol
@onready var _workshop_bridge_col: CollisionShape3D = %WorkshopBridgeCol
@onready var _workshop_drop_col: CollisionShape3D = %WorkshopDropCol
@onready var _workshop_bay_col: CollisionShape3D = %WorkshopBayCollision

class QueuedCase:
	var luggage: Suitcase
	var branch: int

var _waiting: Array[QueuedCase] = []
var _moving: int = 0
var _base_roller_speed: float = 7.4
var _base_spacing_wait: float = 0.25


func _ready() -> void:
	_base_roller_speed = roller_speed
	if _spacing != null:
		_base_spacing_wait = _spacing.wait_time


## Scales transfer roller speed and case spacing when High-Speed Conveyor Motor overdrive is active.
func set_overdrive(enabled: bool) -> void:
	roller_speed = _base_roller_speed * 1.5 if enabled else _base_roller_speed
	if _spacing != null:
		_spacing.wait_time = maxf(0.08, _base_spacing_wait * 0.55) if enabled else _base_spacing_wait


## Shows only the physical roller branches matching the installed upstream equipment.
func configure_branches(has_main: bool, has_auto: bool, has_chute: bool) -> void:
	_main_branch.visible = has_main
	if _main_deck_col != null:
		_main_deck_col.disabled = not has_main
	_auto_branch.visible = has_auto
	if _auto_deck_col != null:
		_auto_deck_col.disabled = not has_auto
	if _auto_turn_col != null:
		_auto_turn_col.disabled = not has_auto
	_workshop_full.visible = has_chute
	_workshop_press.visible = false
	if _workshop_lift_col != null:
		_workshop_lift_col.disabled = not has_chute
	if _workshop_bridge_col != null:
		_workshop_bridge_col.disabled = not has_chute
	if _workshop_drop_col != null:
		_workshop_drop_col.disabled = not has_chute
	if _workshop_bay_col != null:
		_workshop_bay_col.disabled = not has_chute
	_cap_main.visible = not has_chute
	_cap_workshop.visible = not has_main
	_cap_auto.visible = not has_auto


## Switches the physical shaft intake on after the manual lift is clear.
func set_installed(installed: bool) -> void:
	visible = installed
	collision_layer = 1 if installed else 0
	if installed:
		_dispatch()


## Indicates whether switching back to the crane would interrupt custody.
func has_transfers() -> bool:
	return _moving > 0 or not _waiting.is_empty()


## Takes custody of a case approved by the belt, left-side auto press, or right-side bench chute.
func enqueue(luggage: Suitcase, branch: int = IntakeBranch.CHUTE) -> bool:
	if not is_instance_valid(luggage) or luggage.is_queued_for_deletion() or is_ancestor_of(luggage):
		return false
	luggage.set_meta(&"archive_in_transit", true)
	luggage.begin_automatic_transfer(self)
	if luggage.opening != null:
		luggage.opening.close_for_archive()
	_moving += 1
	var approach: Tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	if branch == IntakeBranch.MAIN:
		_roll_to(approach, luggage, luggage.global_position, _belt_wait)
	elif branch == IntakeBranch.AUTO:
		_roll_to(approach, luggage, luggage.global_position, _auto_entry)
		_roll_to(approach, luggage, _auto_entry.global_position, _auto_corner)
		_roll_to(approach, luggage, _auto_corner.global_position, _auto_wait)
	else:
		_roll_to(approach, luggage, luggage.global_position, _shop_entry)
		_roll_to(approach, luggage, _shop_entry.global_position, _shop_bend)
		_roll_to(approach, luggage, _shop_bend.global_position, _shop_bridge_corner)
		_roll_to(approach, luggage, _shop_bridge_corner.global_position, _shop_wait)
	approach.tween_callback(_stage_case.bind(luggage, branch))
	return true


func _stage_case(luggage: Suitcase, branch: int) -> void:
	_moving -= 1
	if is_instance_valid(luggage):
		var entry: QueuedCase = QueuedCase.new()
		entry.luggage = luggage
		entry.branch = branch
		_waiting.append(entry)
	_dispatch()


func _dispatch() -> void:
	if not visible or not _spacing.is_stopped() or _waiting.is_empty():
		return
	var entry: QueuedCase = _waiting.pop_front()
	var luggage: Suitcase = entry.luggage
	if not is_instance_valid(luggage):
		_dispatch.call_deferred()
		return
	_moving += 1
	_spacing.start()
	if not _rollers.is_playing():
		_rollers.play(&"Feed")
	var run: Tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	if entry.branch == IntakeBranch.MAIN:
		run.tween_property(luggage, "global_transform", _merge.global_transform, _spacing.wait_time)
		_roll_to(run, luggage, _merge.global_position, _turn)
		_roll_to(run, luggage, _turn.global_position, _mouth)
		_roll_to(run, luggage, _mouth.global_position, _inside)
	elif entry.branch == IntakeBranch.AUTO:
		_roll_to(run, luggage, luggage.global_position, _inside)
	else:
		_roll_to(run, luggage, luggage.global_position, _drop_mid)
		_roll_to(run, luggage, _drop_mid.global_position, _inside)
	run.tween_property(luggage, "global_position", _discharge.global_position, 0.14).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	run.tween_callback(_finish_case.bind(luggage))


func _roll_to(run: Tween, luggage: Suitcase, start: Vector3, destination: Marker3D) -> void:
	var duration: float = maxf(start.distance_to(destination.global_position) / roller_speed, 0.02)
	run.tween_property(luggage, "global_transform", destination.global_transform, duration)


func _finish_case(luggage: Suitcase) -> void:
	_moving -= 1
	if is_instance_valid(luggage):
		case_stored.emit(luggage)
	if not has_transfers():
		_rollers.pause()


func _on_case_spacing_timeout() -> void:
	_dispatch()
