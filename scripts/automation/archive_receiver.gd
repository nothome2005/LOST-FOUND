class_name ArchiveReceiver
extends StaticBody3D

## Emits when the case has passed the hood and descended out of sight into the shaft.
signal case_stored(luggage: Suitcase)

## Speed of the powered transfer rollers.
@export_range(1.0, 10.0, 0.1, "suffix:m/s") var roller_speed: float = 6.6

@onready var _belt_wait: Marker3D = %BeltWait
@onready var _shop_entry: Marker3D = %WorkshopEntry
@onready var _shop_bend: Marker3D = %WorkshopBend
@onready var _shop_wait: Marker3D = %WorkshopWait
@onready var _merge: Marker3D = %Merge
@onready var _turn: Marker3D = %ShaftTurn
@onready var _mouth: Marker3D = %ReceiverMouth
@onready var _inside: Marker3D = %InsideReceiver
@onready var _discharge: Marker3D = %ShaftDischarge
@onready var _spacing: Timer = %CaseSpacing
@onready var _rollers: AnimationPlayer = %RollerAnimation
@onready var _main_branch: Node3D = %MainBranch
@onready var _workshop_full: Node3D = %WorkshopFull
@onready var _workshop_press: Node3D = %WorkshopPress
@onready var _cap_main: Node3D = %CapMain
@onready var _cap_workshop: Node3D = %CapWorkshop
@onready var _workshop_bay_col: CollisionShape3D = %WorkshopBayCollision

var _waiting: Array[Suitcase] = []
var _moving: int = 0


## Shows only the physical roller branches matching the installed upstream equipment.
func configure_branches(has_main: bool, has_workshop: bool, inline_press: bool) -> void:
	_main_branch.visible = has_main
	for i: int in range(4):
		var col: CollisionShape3D = get_node_or_null("MainDeckCol%d" % i) as CollisionShape3D
		if col != null:
			col.disabled = not has_main
	_workshop_full.visible = has_workshop and not inline_press
	_workshop_press.visible = has_workshop and inline_press
	for i: int in range(7):
		var col: CollisionShape3D = get_node_or_null("WorkshopDeckCol%d" % i) as CollisionShape3D
		if col != null:
			col.disabled = not has_workshop
	if _workshop_bay_col != null:
		_workshop_bay_col.disabled = not (has_workshop and not inline_press)
	_cap_main.visible = has_main and not has_workshop
	_cap_workshop.visible = has_workshop and not has_main


## Switches the physical shaft intake on after the manual lift is clear.
func set_installed(installed: bool) -> void:
	visible = installed
	collision_layer = 1 if installed else 0
	if installed:
		_dispatch()


## Indicates whether switching back to the crane would interrupt custody.
func has_transfers() -> bool:
	return _moving > 0 or not _waiting.is_empty()


## Takes custody of a case approved by the belt, press or empty-bag chute.
func enqueue(luggage: Suitcase, from_belt: bool) -> bool:
	if not is_instance_valid(luggage) or luggage.is_queued_for_deletion() or is_ancestor_of(luggage):
		return false
	luggage.set_meta(&"archive_in_transit", true)
	luggage.begin_automatic_transfer(self)
	if luggage.opening != null:
		luggage.opening.close_for_archive()
	_moving += 1
	var approach: Tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	if from_belt:
		_roll_to(approach, luggage, luggage.global_position, _belt_wait)
	else:
		_roll_to(approach, luggage, luggage.global_position, _shop_entry)
		_roll_to(approach, luggage, _shop_entry.global_position, _shop_bend)
		_roll_to(approach, luggage, _shop_bend.global_position, _shop_wait)
	approach.tween_callback(_stage_case.bind(luggage))
	return true


func _stage_case(luggage: Suitcase) -> void:
	_moving -= 1
	if is_instance_valid(luggage):
		_waiting.append(luggage)
	_dispatch()


func _dispatch() -> void:
	if not visible or not _spacing.is_stopped() or _waiting.is_empty():
		return
	var luggage: Suitcase = _waiting.pop_front()
	if not is_instance_valid(luggage):
		_dispatch.call_deferred()
		return
	_moving += 1
	_spacing.start()
	if not _rollers.is_playing():
		_rollers.play(&"Feed")
	var run: Tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	# Both approaches reserve the merge for the same time, regardless of their length.
	run.tween_property(luggage, "global_transform", _merge.global_transform, _spacing.wait_time)
	_roll_to(run, luggage, _merge.global_position, _turn)
	_roll_to(run, luggage, _turn.global_position, _mouth)
	_roll_to(run, luggage, _mouth.global_position, _inside)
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
