class_name BaggageLock
extends Node3D

## Operates one mechanism (latch, dial combination, zipper, padlock, or seal) and signals release.
enum ZipperFace { TOP, ROUTE_RIGHT, ROUTE_LEFT }
enum Attachment { STANDARD, PADLOCK, SEAL }

signal released

@export_group("Interaction")
@export var display_name: String
@export var targets: Array[Area3D]
@export_flags_3d_physics var interaction_layer: int = 0

@export_group("Mechanism")
@export var release_animation: AnimationPlayer
@export var dials: Array[Node3D]
@export var combination: Vector3i
@export var attachment: Attachment = Attachment.STANDARD
@export var attachment_model: Node3D
@export var attachment_mounts: Array[Marker3D] = []
@export var loop_center: Vector3
@export var dial_wear_material: Material
@export_range(0.05, 0.5, 0.01, "suffix:s") var dial_turn_duration: float = 0.18
@export var drag_path: Curve3D
@export var zipper_face: ZipperFace = ZipperFace.TOP
@export var slider: Node3D
@export var zipper_rows: Array[MeshInstance3D]
@export var zipper_slider_row: MeshInstance3D
@export_range(0.1, 1.0, 0.01, "suffix:s") var zipper_return_duration: float = 0.38

@export_group("Audio")
@export var slide_audio: ZipperSlideAudio
@export var dial_audio: AudioStreamPlayer3D
@export var unlock_audio: AudioStreamPlayer3D

var _dials_state: CombinationDials = CombinationDials.new()
var _available: bool = false
var _released: bool = false
var _dragging: bool = false
var _releasing: bool = false
var _progress: float = 0.0
var _clue_hint: String = ""
var _blockers: Array[BaggageLock] = []
var _rattle_tween: Tween
var _model_rest_rot: Vector3 = Vector3.ZERO
var _unlock_audio_played: bool = false


func _ready() -> void:
	_dials_state.configure(dials.size())
	if attachment_model != null:
		_model_rest_rot = attachment_model.rotation
	if release_animation != null and drag_path == null and not release_animation.animation_finished.is_connected(_on_release_animation_finished):
		release_animation.animation_finished.connect(_on_release_animation_finished)
	if drag_path != null:
		release_animation.assigned_animation = &"Release"
		ZipperTrack.apply_pose(self, _progress)


func set_available(value: bool) -> void:
	_available = value
	_update_targets()


func add_blocker(blocker: BaggageLock) -> void:
	if blocker != null and blocker != self and not _blockers.has(blocker):
		_blockers.append(blocker)
		_update_targets()


func is_blocked() -> bool:
	for blocker: BaggageLock in _blockers:
		if is_instance_valid(blocker) and not blocker.is_released():
			return true
	return false


func can_operate(target: Area3D) -> bool:
	return _available and not _releasing and not _released and not is_blocked() and targets.has(target)


func get_prompt(_target: Area3D) -> String:
	var tools: Node = get_tree().get_first_node_in_group(&"inspection_uv_lamp") if is_inside_tree() else null
	var directives: Node = get_node_or_null("/root/Directives") if is_inside_tree() else null
	var equipped_tool: StringName = tools.get("equipped") if tools != null else &""
	match attachment:
		Attachment.PADLOCK:
			if equipped_tool == &"lockpick": return "LMB  ·  Pick padlock"
			if directives != null and directives.call("is_equipment_active", &"lockpick"): return "3 · Equip Lockpick"
			return "Tab · Order Lockpick"
		Attachment.SEAL:
			if equipped_tool == &"seal_cutters": return "LMB  ·  Cut security seal"
			if directives != null and directives.call("is_equipment_active", &"seal_cutters"): return "2 · Equip Seal Cutters"
			return "Tab · Order Seal Cutters"
	if drag_path != null:
		return "Hold LMB and pull"
	if dials.is_empty():
		return "LMB  ·  Release latch"
	if equipped_tool == &"decoder":
		return "LMB  ·  Decode combination (1.5s)"
	var digits: Vector3i = _dials_state.current_digits()
	if not _clue_hint.is_empty():
		return "LMB  ·  Rotate dial  ·  Entered %d%d%d\n%s" % [digits.x, digits.y, digits.z, _clue_hint]
	return "LMB  ·  Rotate dial  ·  Entered %d%d%d\nInspection code  %d%d%d" % [digits.x, digits.y, digits.z, combination.x, combination.y, combination.z]


func operate(target: Area3D) -> void:
	if drag_path != null or not can_operate(target):
		return
	if attachment != Attachment.STANDARD:
		_play_locked_rattle()
		return
	if dials.is_empty():
		_releasing = true
		_update_targets()
		release_animation.play(&"Release")
		return
	var turn: Tween = _dials_state.advance(self, dials, targets.find(target), dial_turn_duration, _play_dial_click)
	if _dials_state.current_digits() == combination:
		_releasing = true
		_update_targets()
		turn.finished.connect(_finish_release)


func set_inspection_code(value: Vector3i, hint: String) -> void:
	combination = value
	_clue_hint = hint


func wear_combination_digits() -> void:
	CombinationDials.apply_wear(dials, combination, dial_wear_material)


func complete_lockpick_success() -> void:
	_record_experience(&"padlocks_picked")
	_play_attachment_release()


func fail_lockpick() -> void:
	_play_locked_rattle()


func apply_inspection_tool(tool: StringName, target: Area3D) -> bool:
	if not can_operate(target):
		return false
	if attachment == Attachment.PADLOCK and tool == &"lockpick":
		var skill_check: Node = get_tree().get_first_node_in_group(&"lockpick_skill_check") if is_inside_tree() else null
		var tools: Node = get_tree().get_first_node_in_group(&"inspection_uv_lamp") if is_inside_tree() else null
		if skill_check != null and skill_check.has_method(&"start"):
			skill_check.call(&"start", self, tools)
			return true
		_play_attachment_release()
		return true
	if attachment == Attachment.SEAL and tool == &"seal_cutters":
		_record_experience(&"seals_cut")
		_play_attachment_release()
		return true
	if tool != &"decoder" or dials.is_empty():
		return false
	_releasing = true
	_update_targets()
	var decode: Tween = create_tween()
	for _tick: int in range(5):
		decode.tween_callback(_play_dial_click)
		decode.tween_interval(0.3)
	decode.tween_callback(_on_decoder_complete)
	return true


func force_release() -> void:
	if _released:
		return
	if drag_path != null:
		_set_zipper_progress(1.0)
	if not dials.is_empty():
		_dials_state.snap_to(dials, combination)
	if release_animation != null and release_animation.has_animation(&"Release"):
		release_animation.assigned_animation = &"Release"
		release_animation.seek(release_animation.get_animation(&"Release").length, true)
	if attachment_model != null:
		attachment_model.hide()
	_finish_release()


func begin_drag(target: Area3D) -> bool:
	if drag_path == null or _dragging or not can_operate(target):
		return false
	_dragging = true
	return true


func drag(motion: Vector2, camera: Camera3D) -> void:
	if not _dragging or motion.is_zero_approx():
		return
	var start_progress: float = _progress
	_progress = ZipperTrack.advance_progress(self, _progress, motion, camera)
	ZipperTrack.apply_pose(self, _progress)
	if not is_equal_approx(_progress, start_progress) and slide_audio != null:
		slide_audio.start_slide()
	if _progress == 1.0:
		_finish_release()


func end_drag() -> void:
	_dragging = false
	if slide_audio != null:
		slide_audio.stop_slide()


func get_drag_prompt(camera: Camera3D) -> String:
	if _released:
		return "Lock released"
	return ZipperTrack.get_drag_prompt(self, _progress, camera)


func is_released() -> bool:
	return _released


func is_releasing() -> bool:
	return _dragging or _releasing


func reset_lock() -> void:
	if attachment != Attachment.STANDARD:
		return
	_dragging = false
	_releasing = false
	if slide_audio != null:
		slide_audio.stop_slide()
	if drag_path != null and _progress > 0.0:
		if slide_audio != null:
			slide_audio.play_return()
		var return_tween: Tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
		return_tween.tween_method(_set_zipper_progress, _progress, 0.0, zipper_return_duration)
		await return_tween.finished
		if slide_audio != null:
			slide_audio.stop_slide()
	_released = false
	_dials_state.reset(dials)
	if release_animation != null:
		release_animation.stop(true)
		release_animation.assigned_animation = &"Release"
		release_animation.seek(0.0, true)
	_update_targets()


func _on_decoder_complete() -> void:
	_record_experience(&"dials_decoded")
	force_release()


func _record_experience(stat_key: StringName) -> void:
	var directives: Node = get_node_or_null("/root/Directives") if is_inside_tree() else null
	if directives != null and directives.has_method(&"record_tool_experience"):
		directives.call(&"record_tool_experience", stat_key)


func _play_attachment_release() -> void:
	if _released or _releasing:
		return
	if _rattle_tween != null:
		_rattle_tween.kill()
		if attachment_model != null:
			attachment_model.rotation = _model_rest_rot
	if release_animation != null and release_animation.has_animation(&"Release"):
		_releasing = true
		_update_targets()
		if unlock_audio != null:
			unlock_audio.play()
			_unlock_audio_played = true
		release_animation.play(&"Release")
		return
	force_release()


func _play_locked_rattle() -> void:
	if attachment_model == null:
		return
	if _rattle_tween != null:
		_rattle_tween.kill()
		attachment_model.rotation = _model_rest_rot
	if dial_audio != null:
		dial_audio.play()
	_rattle_tween = create_tween()
	_rattle_tween.tween_property(attachment_model, "rotation:z", _model_rest_rot.z + 0.11, 0.04)
	_rattle_tween.tween_property(attachment_model, "rotation:z", _model_rest_rot.z - 0.10, 0.05)
	_rattle_tween.tween_property(attachment_model, "rotation:z", _model_rest_rot.z + 0.05, 0.04)
	_rattle_tween.tween_property(attachment_model, "rotation:z", _model_rest_rot.z, 0.04)


func _on_release_animation_finished(animation_name: StringName) -> void:
	if animation_name == &"Release" and _releasing:
		if attachment != Attachment.STANDARD and attachment_model != null:
			attachment_model.hide()
		_finish_release()


func _finish_release() -> void:
	_dragging = false
	_releasing = false
	_released = true
	if slide_audio != null:
		slide_audio.stop_slide()
	if unlock_audio != null and not _unlock_audio_played:
		unlock_audio.play()
	_unlock_audio_played = false
	_update_targets()
	released.emit()


func _play_dial_click() -> void:
	if dial_audio != null:
		dial_audio.play()


func _update_targets() -> void:
	for target: Area3D in targets:
		target.set_deferred("collision_layer", interaction_layer if can_operate(target) else 0)


func _set_zipper_progress(progress: float) -> void:
	_progress = progress
	ZipperTrack.apply_pose(self, _progress)


## Reports whether this mechanism has been released or partially operated.
func has_progress() -> bool:
	return _released or _releasing or _progress > 0.01
