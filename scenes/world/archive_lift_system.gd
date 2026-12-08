class_name ArchiveLiftSystem
extends Node3D

## Automated archive lift descent system into the shaft.
## Includes sliding floor hatch, descending cage, crane mechanism and baggage archival cleanup.

const MOTOR_FADE_S: float = 0.12
const MOTOR_FADE_DB: float = -30.0

# 1. Signals
signal cycle_started
signal luggage_archived(count: int)
signal cycle_completed

# 2. Exported parameters
@export_group("Components")
## Wall start button (if bound)
@export var trigger_button: RedButton
## Shaft floor hatch
@export var hatch: ArchiveHatch

@export_group("Audio")
## Winch motor / cable movement sound
@export var motor_audio: AudioStreamPlayer3D
## Baggage archival / processing sound at bottom of shaft
@export var archive_audio: AudioStreamPlayer3D
## Service credit for processed and verified luggage.
@export_range(0, 100, 1, "suffix:CR") var processing_credit: int = 10

# 3. @onready node references
@onready var _economy: DirectiveEconomy = get_node("/root/Directives") as DirectiveEconomy
@onready var animation_player: AnimationPlayer = %AnimationPlayer
@onready var archive_cage: AnimatableBody3D = %ArchiveCage
@onready var luggage_detector: Area3D = %LuggageDetector
@onready var entrance_barrier: AnimatableBody3D = get_node_or_null("%EntranceBarrier") as AnimatableBody3D
@onready var _crane: Node3D = %CraneModel
@onready var _receiver: ArchiveReceiver = %AutomaticReceiver
@onready var _auto_cycle_timer: Timer = %AutoCycleTimer

# 4. State variables
var is_active: bool = false
var _descending_luggage: Array[RigidBody3D] = []
var _motor_volume_db: float = -4.0
var _motor_tween: Tween = null
var _receiver_requested: bool = false


func _ready() -> void:
	if trigger_button != null:
		trigger_button.activated.connect(start_cycle)
	if animation_player != null:
		animation_player.animation_finished.connect(_on_animation_finished)
	if motor_audio != null:
		_motor_volume_db = motor_audio.volume_db
	if luggage_detector != null:
		luggage_detector.body_entered.connect(_on_luggage_detector_body_changed)
		luggage_detector.body_exited.connect(_on_luggage_detector_body_changed)
	_set_shaft_barrier(false)
	_update_player_in_cage()
	set_physics_process(false)


func _physics_process(_delta: float) -> void:
	if not is_active:
		_refresh_receiver()
		if _receiver.visible == _receiver_requested:
			set_physics_process(false)


## Starts full automatic descent, archival, and ascent cycle.
func start_cycle() -> void:
	if is_active or _receiver.visible or has_player_in_cage():
		return
	is_active = true
	_descending_luggage.clear()
	
	if trigger_button != null:
		trigger_button.set_busy(true)
	
	_set_shaft_barrier(true)
	
	cycle_started.emit()
	
	if animation_player != null:
		animation_player.play(&"lift_cycle")


## Called by AnimationPlayer when cage descent begins.
func _on_descent_started() -> void:
	_descending_luggage.clear()
	if luggage_detector != null:
		for body: Node3D in luggage_detector.get_overlapping_bodies():
			if _is_archivable(body):
				var rigid: RigidBody3D = body as RigidBody3D
				rigid.sleeping = false
				_descending_luggage.append(rigid)
	_play_motor()


## Called by AnimationPlayer when cage reaches shaft bottom.
func _on_descent_finished() -> void:
	_stop_motor()


## Called by AnimationPlayer when cage reaches bottom to clear archived luggage.
func _archive_contents() -> void:
	var count: int = 0
	var credited: int = 0
	var to_archive: Array[Node3D] = []
	
	# Collect from cage detector
	if luggage_detector != null:
		var bodies: Array[Node3D] = luggage_detector.get_overlapping_bodies()
		for body: Node3D in bodies:
			if _is_archivable(body) and not to_archive.has(body):
				to_archive.append(body)
	
	# Collect from descent-tracked objects
	for item: RigidBody3D in _descending_luggage:
		if is_instance_valid(item) and not to_archive.has(item):
			to_archive.append(item)
	
	var leaked_contraband: int = 0
	for body: Node3D in to_archive:
		count += 1
		if body is Suitcase:
			var suitcase: Suitcase = body as Suitcase
			if suitcase.is_archivable_for_credit():
				credited += 1
			else:
				for record: BaggageSlotRecord in suitcase.get_manifest().get_active_records():
					if _economy.is_item_prohibited(record.item_id):
						leaked_contraband += 1
		elif body is FindItem:
			var find_item: FindItem = body as FindItem
			if _economy.is_item_prohibited(find_item.item_id):
				leaked_contraband += 1
		body.queue_free()
	
	_descending_luggage.clear()
	
	if count > 0 and archive_audio != null:
		archive_audio.play()
	
	luggage_archived.emit(count)
	_economy.record_archived_luggage(credited, processing_credit)
	if leaked_contraband > 0:
		_economy.record_contraband_archived_penalty(leaked_contraband)


## Requests the receiver installation without interrupting an occupied manual lift.
func set_automatic_intake(enabled: bool, has_main: bool = true, has_auto: bool = false, has_chute: bool = false) -> void:
	_receiver_requested = enabled
	_receiver.configure_branches(has_main, has_auto, has_chute)
	_refresh_receiver()
	set_physics_process(_receiver.visible != _receiver_requested)


func _refresh_receiver() -> void:
	if is_active or _receiver.visible == _receiver_requested:
		return
	if _receiver_requested:
		for body: Node3D in luggage_detector.get_overlapping_bodies():
			if body.is_in_group(&"player") or _is_archivable(body):
				return
	elif _receiver.has_transfers():
		return
	_crane.visible = not _receiver_requested
	archive_cage.visible = not _receiver_requested
	archive_cage.collision_layer = 0 if _receiver_requested else 1
	if hatch != null:
		hatch.set_automatic_override(_receiver_requested)
	if trigger_button != null:
		trigger_button.visible = not _receiver_requested
		trigger_button.process_mode = Node.PROCESS_MODE_DISABLED if _receiver_requested else Node.PROCESS_MODE_INHERIT
	_receiver.set_installed(_receiver_requested)


## Scales automatic receiver throughput when High-Speed Conveyor Motor overdrive is active.
func set_overdrive(enabled: bool) -> void:
	if _receiver != null:
		_receiver.set_overdrive(enabled)


## Returns whether the manual cage can receive an express-delivered empty or cleared bag.
func can_accept_manual_cage_delivery() -> bool:
	return not _receiver_requested and not _receiver.visible and not is_active and not has_player_in_cage()


## Places an archivable case into the manual lift cage and schedules a batched descent cycle.
func receive_manual_cage_delivery(luggage: Suitcase) -> bool:
	if not can_accept_manual_cage_delivery() or not is_instance_valid(luggage) or luggage.is_queued_for_deletion():
		return false
	if not luggage.is_archivable_for_credit():
		return false
	if luggage.opening != null:
		luggage.opening.close_for_archive()
	luggage.set_meta(&"archive_in_transit", true)
	var drop_pos: Vector3 = global_position + Vector3(randf_range(-0.28, 0.28), 0.35, randf_range(-0.28, 0.28))
	luggage.place(Transform3D(Basis.IDENTITY, drop_pos))
	if _auto_cycle_timer != null:
		_auto_cycle_timer.start()
	return true


func _on_auto_cycle_timeout() -> void:
	if can_accept_manual_cage_delivery():
		start_cycle()


## Returns whether the shaft receiver is currently ready to accept cases.
func is_automatic_intake_ready() -> bool:
	return _receiver_requested and _receiver.visible


## Routes approved cases through the installed receiver before issuing credit.
func receive_automation_delivery(luggage: Suitcase, branch: int = ArchiveReceiver.IntakeBranch.CHUTE) -> bool:
	if not _receiver_requested or not _receiver.visible:
		return false
	return _receiver.enqueue(luggage, branch)


func _on_case_stored(luggage: Suitcase) -> void:
	if not is_instance_valid(luggage) or luggage.is_queued_for_deletion():
		return
	luggage.queue_free()
	if archive_audio != null:
		archive_audio.pitch_scale = randf_range(0.9, 1.1)
		archive_audio.play()
	luggage_archived.emit(1)
	_economy.record_archived_luggage(1, processing_credit)


## Checks if object is luggage/item to archive (not player).
func _is_archivable(node: Node) -> bool:
	if node == null or not is_instance_valid(node):
		return false
	if node.is_in_group("player") or node is CharacterBody3D:
		return false
	if node == archive_cage or node.is_ancestor_of(archive_cage):
		return false
	return node is RigidBody3D and (node.is_in_group(&"luggage") or node.is_in_group(&"find_item"))


## Called by AnimationPlayer when cage ascent begins.
func _on_ascent_started() -> void:
	_play_motor()


## Called by AnimationPlayer when cage returns to loading level.
func _on_ascent_finished() -> void:
	_stop_motor()


## Starts winch motor loop with fade in.
func _play_motor() -> void:
	if motor_audio == null:
		return
	_kill_motor_tween()
	motor_audio.volume_db = _motor_volume_db + MOTOR_FADE_DB
	motor_audio.play()
	_motor_tween = create_tween()
	_motor_tween.tween_property(motor_audio, "volume_db", _motor_volume_db, MOTOR_FADE_S)


## Smoothly fades out winch motor to prevent audio clicks.
func _stop_motor() -> void:
	if motor_audio == null or not motor_audio.playing:
		return
	_kill_motor_tween()
	motor_audio.volume_db = _motor_volume_db
	_motor_tween = create_tween()
	_motor_tween.tween_property(motor_audio, "volume_db", _motor_volume_db + MOTOR_FADE_DB, MOTOR_FADE_S)
	_motor_tween.tween_callback(motor_audio.stop)


func _kill_motor_tween() -> void:
	if _motor_tween != null and _motor_tween.is_valid():
		_motor_tween.kill()
	_motor_tween = null


## Called by animation to signal hatch closing.
func _request_close_hatch() -> void:
	if hatch != null:
		hatch.close_hatch()


func _on_animation_finished(anim_name: StringName) -> void:
	if anim_name == &"lift_cycle":
		is_active = false
		_set_shaft_barrier(false)
		_stop_motor()
		if trigger_button != null:
			trigger_button.set_busy(false)
		_update_player_in_cage()
		_refresh_receiver()
		set_physics_process(_receiver.visible != _receiver_requested)
		cycle_completed.emit()


## Controls protective floor collider around shaft during cage movement.
func _set_shaft_barrier(closed: bool) -> void:
	if entrance_barrier != null:
		var col: CollisionShape3D = entrance_barrier.get_node_or_null("CollisionShape3D") as CollisionShape3D
		if col != null:
			col.disabled = not closed


## Checks if player is inside the cage.
func has_player_in_cage() -> bool:
	if luggage_detector == null:
		return false
	for body: Node3D in luggage_detector.get_overlapping_bodies():
		if body.is_in_group(&"player"):
			return true
	return false


func _on_luggage_detector_body_changed(_body: Node3D) -> void:
	_update_player_in_cage()


## Syncs button lockout with player presence inside cage.
func _update_player_in_cage() -> void:
	var in_cage: bool = has_player_in_cage()
	if trigger_button != null:
		trigger_button.set_locked_by_cage(in_cage)
