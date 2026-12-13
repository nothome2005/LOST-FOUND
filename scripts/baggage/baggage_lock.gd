class_name BaggageLock
extends Node3D

## Operates one mechanism and signals when it has released.
enum ZipperFace { TOP, ROUTE_RIGHT, ROUTE_LEFT }
enum Attachment { STANDARD, PADLOCK, SEAL }

signal released

@export_group("Interaction")
## Name shown while a player aims at this mechanism.
@export var display_name: String
## Aim regions in dial order when the mechanism uses a combination.
@export var targets: Array[Area3D]
## Physics layer used by the player's dedicated lock ray.
@export_flags_3d_physics var interaction_layer: int = 0

@export_group("Mechanism")
## Optional player containing a Release clip.
@export var release_animation: AnimationPlayer
## The three independently rotating dials, if present.
@export var dials: Array[Node3D]
## Three digits in the order of the aim regions.
@export var combination: Vector3i
## Optional attachment mounted over the original baggage hardware.
@export var attachment: Attachment = Attachment.STANDARD
## Visible attachment removed once it has been used.
@export var attachment_model: Node3D
## Closed mounting points in ZipperFace order, or one point for a latch.
@export var attachment_mounts: Array[Marker3D] = []
## Local centre of the empty space enclosed by this attachment's loop.
@export var loop_center: Vector3
## Finish used on the frequently selected digits of an old lock.
@export var dial_wear_material: Material
## Time for a combination dial to settle into the next detent.
@export_range(0.05, 0.5, 0.01, "suffix:s") var dial_turn_duration: float = 0.18
## Optional slider route in the lock mount's local coordinates.
@export var drag_path: Curve3D
## The exterior side of the tape along the forward route.
@export var zipper_face: ZipperFace = ZipperFace.TOP
## Slider and hitbox that move together along the route.
@export var slider: Node3D
## The two zipper rows attached to the parts they seal.
@export var zipper_rows: Array[MeshInstance3D]
## The zipper row that retains the slider when the seam is fully open.
@export var zipper_slider_row: MeshInstance3D
## Time for the slider to return after the lid shuts.
@export_range(0.1, 1.0, 0.01, "suffix:s") var zipper_return_duration: float = 0.38

@export_group("Audio")
## Slider sound component; only the zipper scene provides one.
@export var slide_audio: ZipperSlideAudio
## Detent click of a combination dial settling into place.
@export var dial_audio: AudioStreamPlayer3D
## Heavier clunk played when the correct combination releases the lock.
@export var unlock_audio: AudioStreamPlayer3D

var _available: bool = false
var _released: bool = false
## Unwrapped steps keep rapid turns and the 9-to-0 transition moving forward.
var _dial_steps: Vector3i = Vector3i.ZERO
var _dial_tweens: Array[Tween]
var _dragging: bool = false
var _releasing: bool = false
var _progress: float = 0.0
var _clue_hint: String = ""
var _blockers: Array[BaggageLock] = []
var _rattle_tween: Tween
var _model_rest_rot: Vector3 = Vector3.ZERO
var _unlock_audio_played: bool = false


## Prepares the dial animations and initializes zippers in the fully joined pose.
func _ready() -> void:
	_dial_tweens.resize(dials.size())
	if attachment_model != null:
		_model_rest_rot = attachment_model.rotation
	# Imported animation players can lose saved signal connections on reimport.
	if release_animation != null and drag_path == null and not release_animation.animation_finished.is_connected(_on_release_animation_finished):
		release_animation.animation_finished.connect(_on_release_animation_finished)
	if drag_path != null:
		release_animation.assigned_animation = &"Release"
		_apply_zipper_pose()


## Enables or hides the aim regions without changing the mechanism's progress.
func set_available(value: bool) -> void:
	_available = value
	_update_targets()


## Registers an external attachment (padlock/seal) that prevents operating this lock until released.
func add_blocker(blocker: BaggageLock) -> void:
	if blocker != null and blocker != self and not _blockers.has(blocker):
		_blockers.append(blocker)
		_update_targets()


## Returns whether an active padlock or security seal blocks this mechanism.
func is_blocked() -> bool:
	for blocker: BaggageLock in _blockers:
		if is_instance_valid(blocker) and not blocker.is_released():
			return true
	return false


## Returns whether the given region can currently be operated.
func can_operate(target: Area3D) -> bool:
	return _available and not _releasing and not _released and not is_blocked() and targets.has(target)


## Returns the input hint for the targeted part of the mechanism.
func get_prompt(_target: Area3D) -> String:
	var tools: Node = get_tree().get_first_node_in_group(&"inspection_uv_lamp") if is_inside_tree() else null
	var directives: Node = get_node_or_null("/root/Directives") if is_inside_tree() else null
	var equipped_tool: StringName = tools.get("equipped") if tools != null else &""
	match attachment:
		Attachment.PADLOCK:
			if equipped_tool == &"lockpick":
				return "LMB  ·  Pick padlock"
			if directives != null and directives.call("is_equipment_active", &"lockpick"):
				return "Press Q / 3 for Lockpick (or use bench opener)"
			return "Order Lockpick (200 CR) or use Bench Opener"
		Attachment.SEAL:
			if equipped_tool == &"seal_cutters":
				return "LMB  ·  Cut security seal"
			if directives != null and directives.call("is_equipment_active", &"seal_cutters"):
				return "Press Q / 2 for Seal Cutters (or use bench opener)"
			return "Order Seal Cutters (120 CR) or use Bench Opener"
	if drag_path != null:
		return "Hold LMB and pull"
	if dials.is_empty():
		return "LMB  ·  Release latch"
	if equipped_tool == &"decoder":
		return "LMB  ·  Decode combination (1.5s)"
	if directives != null and directives.call("is_equipment_active", &"decoder"):
		return "LMB  ·  Turn dial   |   Q · Dial Decoder"
	var digits: Vector3i = _current_combination()
	if not _clue_hint.is_empty():
		return "LMB  ·  Rotate dial  ·  Entered %d%d%d\n%s" % [digits.x, digits.y, digits.z, _clue_hint]
	return "LMB  ·  Rotate dial  ·  Entered %d%d%d\nInspection code  %d%d%d" % [
		digits.x, digits.y, digits.z, combination.x, combination.y, combination.z,
	]


## Releases a latch on click or advances the targeted combination dial.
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
	var index: int = targets.find(target)
	_dial_steps[index] += 1
	if _dial_tweens[index] != null:
		_dial_tweens[index].kill()
	var turn: Tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	turn.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_dial_tweens[index] = turn
	var angle: float = _dial_steps[index] * TAU / 10.0
	turn.tween_property(dials[index], "rotation:x", angle, dial_turn_duration)
	turn.finished.connect(_play_dial_click)
	if _current_combination() == combination:
		_releasing = true
		_update_targets()
		turn.finished.connect(_finish_release)


## Reads the three digits at the selected detents.
func _current_combination() -> Vector3i:
	return Vector3i(_dial_steps.x % 10, _dial_steps.y % 10, _dial_steps.z % 10)


## Sets the shipment code and a hint pointing to its physical clue.
func set_inspection_code(value: Vector3i, hint: String) -> void:
	combination = value
	_clue_hint = hint


## Applies wear to the actual rotating marking on each dial.
func wear_combination_digits() -> void:
	if dial_wear_material == null:
		return
	for i: int in range(dials.size()):
		for child: Node in dials[i].get_children():
			var marking: MeshInstance3D = child as MeshInstance3D
			if marking == null or marking.mesh == null:
				continue
			for surface: int in range(marking.mesh.get_surface_count()):
				var finish: Material = marking.mesh.surface_get_material(surface)
				if finish != null and finish.resource_name == "Ivory dial markings":
					marking.set_surface_override_material(surface, dial_wear_material)
					marking.set_instance_shader_parameter(&"worn_digit", float(combination[i]))


## Unlocks a padlock after passing the lockpick reaction check.
func complete_lockpick_success() -> void:
	var directives: Node = get_node_or_null("/root/Directives") if is_inside_tree() else null
	if directives != null and directives.has_method(&"record_tool_experience"):
		directives.call(&"record_tool_experience", &"padlocks_picked")
	_play_attachment_release()


## Plays feedback when the player misses a lockpick reaction check.
func fail_lockpick() -> void:
	_play_locked_rattle()


## Runs a supported hand tool against this mechanism.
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
		var directives: Node = get_node_or_null("/root/Directives") if is_inside_tree() else null
		if directives != null and directives.has_method(&"record_tool_experience"):
			directives.call(&"record_tool_experience", &"seals_cut")
		_play_attachment_release()
		return true
	if tool != &"decoder" or dials.is_empty():
		return false
	_releasing = true
	_update_targets()
	var decode: Tween = create_tween()
	for tick: int in range(5):
		decode.tween_callback(_play_dial_click)
		decode.tween_interval(0.3)
	decode.tween_callback(_on_decoder_complete)
	return true


func _on_decoder_complete() -> void:
	var directives: Node = get_node_or_null("/root/Directives") if is_inside_tree() else null
	if directives != null and directives.has_method(&"record_tool_experience"):
		directives.call(&"record_tool_experience", &"dials_decoded")
	force_release()


## Plays the attachment's release animation before completing release.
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


## Releases the material mechanism and synchronizes the visible hardware.
func force_release() -> void:
	if _released:
		return
	if drag_path != null:
		_set_zipper_progress(1.0)
	if not dials.is_empty():
		for i: int in range(dials.size()):
			if _dial_tweens[i] != null:
				_dial_tweens[i].kill()
			dials[i].rotation.x = combination[i] * TAU / 10.0
		_dial_steps = combination
	if release_animation != null and release_animation.has_animation(&"Release"):
		release_animation.assigned_animation = &"Release"
		release_animation.seek(release_animation.get_animation(&"Release").length, true)
	if attachment_model != null:
		attachment_model.hide()
	_finish_release()


## Grabs the mechanism at its current position without releasing it.
func begin_drag(target: Area3D) -> bool:
	if drag_path == null or _dragging or not can_operate(target):
		return false
	_dragging = true
	return true


## Projects mouse motion onto the current segment so corners must be followed.
func drag(motion: Vector2, camera: Camera3D) -> void:
	if not _dragging or motion.is_zero_approx():
		return
	var steps: int = clampi(ceili(motion.length() / 5.0), 1, 64)
	var step: Vector2 = motion / float(steps)
	var start_progress: float = _progress
	for sample: int in range(steps):
		var travel: Vector2 = _screen_travel(camera)
		if travel.length_squared() < 0.001:
			break
		var distance: float = maxf(travel.length(), 1.0)
		_progress = clampf(_progress + step.dot(travel.normalized()) / distance, 0.0, 1.0)
		if is_equal_approx(_progress, 1.0):
			_progress = 1.0
			break
	# Discrete screen-space steps can stop a fraction short of the route end.
	if _progress > 0.999:
		_progress = 1.0
	_apply_zipper_pose()
	if not is_equal_approx(_progress, start_progress) and slide_audio != null:
		slide_audio.start_slide()
	if _progress == 1.0:
		_finish_release()


## Leaves the zipper at its current position.
func end_drag() -> void:
	_dragging = false
	if slide_audio != null:
		slide_audio.stop_slide()


## Shows the direction to continue pulling in the current camera view.
func get_drag_prompt(camera: Camera3D) -> String:
	if _released:
		return "Lock released"
	if camera == null:
		return "Drag zipper along the track"
	var direction: Vector2 = _screen_travel(camera)
	var arrow: String = "→" if direction.x >= 0.0 else "←"
	if absf(direction.y) > absf(direction.x):
		arrow = "↓" if direction.y >= 0.0 else "↑"
	return "Pull %s  ·  %d%%" % [arrow, floori(_progress * 100.0)]


## Reports completion to the baggage assembly.
func is_released() -> bool:
	return _released


## The mechanism is being pulled or playing its release animation.
func is_releasing() -> bool:
	return _dragging or _releasing


## Returns the mechanism to its closed position, rejoining the teeth behind the slider.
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
	_dial_steps = Vector3i.ZERO
	for turn: Tween in _dial_tweens:
		if turn != null:
			turn.kill()
	_dial_tweens.fill(null)
	for dial: Node3D in dials:
		dial.rotation.x = 0.0
	if release_animation != null:
		release_animation.stop(true)
		release_animation.assigned_animation = &"Release"
		release_animation.seek(0.0, true)
	_update_targets()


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


## Clicks once every time a dial settles into the next detent.
func _play_dial_click() -> void:
	if dial_audio != null:
		dial_audio.play()


func _update_targets() -> void:
	for target: Area3D in targets:
		target.set_deferred("collision_layer", interaction_layer if can_operate(target) else 0)


func _screen_travel(camera: Camera3D) -> Vector2:
	var from: float = clampf(_progress - 0.01, 0.0, 0.98)
	var length: float = drag_path.get_baked_length()
	var start: Vector3 = to_global(drag_path.sample_baked(from * length))
	var end: Vector3 = to_global(drag_path.sample_baked((from + 0.02) * length))
	return (camera.unproject_position(end) - camera.unproject_position(start)) / 0.02


## Moves the slider and the seam together during the closing tween.
func _set_zipper_progress(progress: float) -> void:
	_progress = progress
	_apply_zipper_pose()


## Applies the same path progress to the slider pose and both rows of teeth.
func _apply_zipper_pose() -> void:
	release_animation.seek(_progress * _release_length(), true)
	for row: MeshInstance3D in zipper_rows:
		row.set_instance_shader_parameter(&"unzip_progress", _progress)
	var length: float = drag_path.get_baked_length()
	var distance: float = _progress * length
	slider.position = drag_path.sample_baked(distance)
	var row_offset: Vector3 = zipper_slider_row.get_instance_shader_parameter(&"unzip_offset")
	var parking_offset: Vector3 = global_basis.inverse() * (zipper_slider_row.global_basis * row_offset)
	slider.position += parking_offset * smoothstep(0.96, 1.0, _progress)
	var start: Vector3 = drag_path.sample_baked(maxf(distance - 0.007, 0.0))
	var end: Vector3 = drag_path.sample_baked(minf(distance + 0.007, length))
	var tangent: Vector3 = start.direction_to(end)
	var outward: Vector3 = Vector3.UP
	match zipper_face:
		ZipperFace.ROUTE_RIGHT:
			outward = tangent.cross(Vector3.UP)
		ZipperFace.ROUTE_LEFT:
			outward = Vector3.UP.cross(tangent)
	slider.basis = Basis(outward.cross(tangent), tangent, -outward)


func _release_length() -> float:
	return release_animation.get_animation(&"Release").length
