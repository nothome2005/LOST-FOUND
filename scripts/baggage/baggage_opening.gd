class_name BaggageOpening
extends Node3D

signal opened
signal closed
signal lid_progress_changed(progress: float)

## Coordinates the locks and constrains the point held by the player to the lid's arc.
const GRIP_ARC_SEGMENTS: int = 32
## Grip tolerance at each end of the clip, in metres.
const GRIP_END_TOLERANCE: float = 0.003

@export_group("Opening")
## Imported animation player containing the case's Open clip.
@export var lid_animation: AnimationPlayer
## Aim region attached to the moving edge of the lid.
@export var lid_grip: Area3D
## Optional additional aim regions (e.g. second flap on a split-top duffel).
@export var extra_lid_grips: Array[Area3D] = []
## Every mechanism that must release before the lid can move.
@export var locks: Array[BaggageLock]
## Selects the latch carrying the optional fitting when a case has multiple latches.
@export var attachment_host: BaggageLock
## Initial lift as a fraction of the Open clip when the final lock releases.
@export_range(0.0, 0.25, 0.01) var lid_pop_progress: float = 0.0
## Time for the lid to pop ajar.
@export_range(0.05, 0.5, 0.01, "suffix:s") var lid_pop_duration: float = 0.2
## Physics layer used by the baggage mechanism ray.
@export_flags_3d_physics var interaction_layer: int = 8

@export_group("Closing Feedback")
## Seam center, with local -Z facing the free edge and X/Z scale storing half extents.
@export var lid_air_seam: Marker3D
## Split flaps vent out both ends of the center zipper.
@export var lid_air_along_zipper: bool = false

@export_group("Audio")
## Handle-release click played when the lid first starts to move.
@export var open_audio: AudioStreamPlayer3D

@export_group("Tag")
## Tag mesh attached to the moving lid.
@export var lid_tag: MeshInstance3D
## Tag mesh attached to the carry handle.
@export var handle_tag: MeshInstance3D
## Whether lid tags wrap around a strap/loop instead of adhering as flat stickers.
@export var lid_uses_loop_tag: bool = false

var _at_workbench: bool = false
var _player_operated: bool = true
var _unlocked: bool = false
var _grabbed: bool = false
var _active_grip: Area3D
var _popping_lid: bool = false
var _resetting_locks: bool = false
var _lifted_during_grip: bool = false
var _open_audio_played: bool = false
var _lid_progress: float = 0.0
var _clip_length: float = 0.0
var _grip_arc: PackedVector3Array
var _automation_running: bool = false


func _ready() -> void:
	lid_animation.assigned_animation = &"Open"
	_clip_length = lid_animation.get_animation(&"Open").length


## Shows the selected tag on its authored mount. A negative index hides both tags.
func set_tag(index: int, mount: int) -> void:
	var resolved_mount: int = 1 if (mount != 1 and not lid_uses_loop_tag and index >= 4) else mount
	var active_tag: MeshInstance3D = handle_tag if resolved_mount == 1 else lid_tag
	for tag: MeshInstance3D in [lid_tag, handle_tag]:
		if tag == null:
			continue
		tag.visible = index >= 0 and tag == active_tag
		if tag.visible:
			tag.set_instance_shader_parameter("tag_index", index)


## Restricts lock and lid interaction to the workbench.
func set_at_workbench(value: bool, allow_player: bool = true) -> void:
	_at_workbench = value
	_player_operated = allow_player
	_update_targets()


## Adds a shipment-specific mechanism to the lid's existing interlock.
func register_attachment(lock: BaggageLock) -> void:
	if lock == null:
		return
	if lock.attachment == BaggageLock.Attachment.PADLOCK or lock.attachment == BaggageLock.Attachment.SEAL:
		_attach_blocker_to_hardware(lock)
	locks.append(lock)
	if not lock.released.is_connected(_on_lock_released):
		lock.released.connect(_on_lock_released)
	_update_targets()


## The host stays closed until the attachment disappears, so one alignment suffices.
func _attach_blocker_to_hardware(blocker: BaggageLock) -> void:
	var host: BaggageLock = attachment_host if attachment_host != null else locks[0]
	var mount: Marker3D = host.attachment_mounts[host.zipper_face]
	blocker.global_transform = mount.global_transform.translated_local(-blocker.loop_center)
	host.add_blocker(blocker)


## Checks whether the press can run without interfering with manual inspection.
func can_auto_open(has_laser: bool) -> bool:
	if not _at_workbench or _grabbed or _popping_lid or _resetting_locks or _automation_running:
		return false
	return has_laser or not needs_laser()


## Exposes hardware requirements before either station accepts the bag.
func needs_laser() -> bool:
	for lock: BaggageLock in locks:
		if not lock.is_released() and not lock.dials.is_empty():
			return true
	return false


## Releases compatible hardware and runs the authored lid clip in one cycle.
func auto_open(duration: float, has_laser: bool) -> bool:
	if not can_auto_open(has_laser):
		return false
	_automation_running = true
	for lock: BaggageLock in locks:
		lock.force_release()
	_unlocked = true
	_update_targets()
	var cycle: Tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	cycle.tween_method(_set_lid_progress, _lid_progress, 1.0, duration)
	await cycle.finished
	_automation_running = false
	_update_targets()
	return true


## Closes an open case on the workbench and resets its locks so it can be carried or archived.
func auto_close(duration: float) -> bool:
	if not _at_workbench or _grabbed or _popping_lid or _resetting_locks or _automation_running or _lid_progress <= 0.0:
		return false
	_automation_running = true
	_unlocked = false
	_update_targets()
	var cycle: Tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	cycle.tween_method(_set_lid_progress, _lid_progress, 0.0, duration).set_trans(Tween.TRANS_SINE)
	await cycle.finished
	_resetting_locks = true
	for lock: BaggageLock in locks:
		await lock.reset_lock()
	_resetting_locks = false
	_automation_running = false
	_update_targets()
	return true


## Lowers the lid as an approved shipment leaves its inspection fixture.
func close_for_archive() -> void:
	if _lid_progress <= 0.0:
		return
	set_at_workbench(false, false)
	var closing: Tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	closing.tween_method(_set_lid_progress, _lid_progress, 0.0, 0.20).set_trans(Tween.TRANS_SINE)


## The body uses a collision shape sized for the closed case.
func can_carry() -> bool:
	if _grabbed or _popping_lid or _resetting_locks or _automation_running or _lid_progress > 0.0:
		return false
	for lock: BaggageLock in locks:
		if lock.is_releasing():
			return false
	return true


## Returns the hint for aiming at the case body.
func get_prompt() -> String:
	if _resetting_locks:
		return "Locks closing"
	if _at_workbench:
		if _unlocked:
			if lid_pop_progress > 0.0 and _lid_progress <= lid_pop_progress:
				return "Lock opened  ·  Aim at the edge of the lid"
			return "Aim at the edge of the lid"
		return "Aim at the lock"
	return "E  ·  Take"


## Returns whether the aimed lid grip is currently available.
func can_grab_lid(target: Area3D) -> bool:
	return target != null and _get_all_lid_grips().has(target) and _player_operated and _at_workbench and _unlocked and not _popping_lid and not _resetting_locks and not _automation_running


## Describes the action available at the lid edge.
func get_grip_prompt() -> String:
	if lid_pop_progress > 0.0 and _lid_progress <= lid_pop_progress:
		return "Lock opened  ·  Hold LMB and pull lid"
	return "Hold LMB to grip the edge"


## Records how the exact point under the reticle travels around the hinge.
func begin_lid_drag(target: Area3D, hit_position: Vector3) -> bool:
	if _grabbed or not can_grab_lid(target):
		return false
	_grabbed = true
	_active_grip = target
	_lifted_during_grip = _lid_progress > 0.0
	var local_grip: Vector3 = target.to_local(hit_position)
	_grip_arc.resize(GRIP_ARC_SEGMENTS + 1)
	for index: int in range(GRIP_ARC_SEGMENTS + 1):
		var progress: float = float(index) / GRIP_ARC_SEGMENTS
		lid_animation.seek(progress * _clip_length, true, true)
		_grip_arc[index] = target.to_global(local_grip)
	lid_animation.seek(_lid_progress * _clip_length, true, true)
	return true


## Fits the held point on the hinge arc to the player's current sightline.
func aim_held_lid(ray_start: Vector3, ray_end: Vector3) -> void:
	if not _grabbed:
		return
	var best_distance: float = INF
	var best_progress: float = _lid_progress
	var best_point: Vector3 = Vector3.ZERO
	for index: int in range(GRIP_ARC_SEGMENTS):
		var start: Vector3 = _grip_arc[index]
		var end: Vector3 = _grip_arc[index + 1]
		var segment: Vector3 = end - start
		var segment_length: float = segment.length_squared()
		if segment_length < 0.00000001:
			continue
		var closest: PackedVector3Array = Geometry3D.get_closest_points_between_segments(
			ray_start, ray_end, start, end)
		if closest[0].is_equal_approx(ray_start):
			continue
		var distance: float = closest[0].distance_squared_to(closest[1])
		var fraction: float = clampf((closest[1] - start).dot(segment) / segment_length, 0.0, 1.0)
		var progress: float = (index + fraction) / GRIP_ARC_SEGMENTS
		if absf(distance - best_distance) < 0.00000001:
			if absf(progress - _lid_progress) >= absf(best_progress - _lid_progress):
				continue
		elif distance > best_distance:
			continue
		best_distance = distance
		best_progress = progress
		best_point = closest[1]
	if not is_finite(best_distance):
		return
	# The imported clip can hold its end pose across multiple frames.
	var end_interval: float = 1.0 / GRIP_ARC_SEGMENTS
	if best_progress <= end_interval and best_point.distance_to(_grip_arc[0]) <= GRIP_END_TOLERANCE:
		best_progress = 0.0
	elif best_progress >= 1.0 - end_interval and best_point.distance_to(_grip_arc[-1]) <= GRIP_END_TOLERANCE:
		best_progress = 1.0
	_lifted_during_grip = _lifted_during_grip or best_progress > 0.0
	_set_lid_progress(best_progress)


## Keeps the current pose and resets the locks only after the lid is fully shut.
func end_lid_drag() -> void:
	_grabbed = false
	_active_grip = null
	if not _lifted_during_grip:
		return
	# The fitted release point can sit a segment past the closed end.
	if _lid_progress <= 2.0 / GRIP_ARC_SEGMENTS:
		_set_lid_progress(0.0)
	if _lid_progress > 0.0:
		return
	_unlocked = false
	_resetting_locks = true
	_update_targets()
	for lock: BaggageLock in locks:
		await lock.reset_lock()
	_resetting_locks = false
	_update_targets()


func _on_lock_released() -> void:
	_update_targets()
	if not _at_workbench or _automation_running or _popping_lid or _unlocked:
		return
	for lock: BaggageLock in locks:
		if not lock.is_released():
			return
	_unlocked = true
	if lid_pop_progress > 0.0:
		_popping_lid = true
		var pop: Tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
		pop.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		pop.tween_method(_set_lid_progress, _lid_progress, lid_pop_progress, lid_pop_duration)
		await pop.finished
		_popping_lid = false
	_update_targets()


## Keeps the stored progress and the animated lid pose in sync.
func _set_lid_progress(progress: float) -> void:
	var old_progress: float = _lid_progress
	_lid_progress = progress
	lid_animation.seek(progress * _clip_length, true, true)
	if progress <= 0.0:
		_open_audio_played = false
		if old_progress > 0.0:
			closed.emit()
	elif not _open_audio_played:
		_open_audio_played = true
		if open_audio != null:
			open_audio.play()
		opened.emit()
	lid_progress_changed.emit(progress)


func is_lid_open() -> bool:
	return _lid_progress > 0.05


## Prevents automated arms from reaching in before the lid opens clear of the cavity.
func is_ready_for_arm() -> bool:
	return _lid_progress >= 0.45 and not _automation_running


func get_lid_progress() -> float:
	return _lid_progress


## Reports whether any lock on this case has already been released or partially operated.
func has_modified_locks() -> bool:
	if _unlocked or _lid_progress > 0.01:
		return true
	for lock: BaggageLock in locks:
		if is_instance_valid(lock) and lock.has_progress():
			return true
	return false


func _get_all_lid_grips() -> Array[Area3D]:
	var grips: Array[Area3D] = []
	if lid_grip != null:
		grips.append(lid_grip)
	for grip: Area3D in extra_lid_grips:
		if grip != null and not grips.has(grip):
			grips.append(grip)
	return grips


func _update_targets() -> void:
	for lock: BaggageLock in locks:
		lock.set_available(_player_operated and _at_workbench and not _unlocked and not _resetting_locks and not _automation_running)
	for grip: Area3D in _get_all_lid_grips():
		grip.set_deferred("collision_layer", interaction_layer if can_grab_lid(grip) else 0)
