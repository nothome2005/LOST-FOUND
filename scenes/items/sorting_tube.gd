class_name SortingTube
extends StaticBody3D

## Pneumatic sorting tube on the workbench with a motorized iris diaphragm.

enum TubeMode { PERMITTED = 0, PROHIBITED = 1 }

signal item_sorted(item_id: StringName, correct_tube: bool)
signal find_sorted(item: FindItem, correct_tube: bool)

const IRIS_ANIMATION: StringName = &"IrisOpen"
const IRIS_AUDIO_COOLDOWN_MSEC: int = 140
const RIM_IDLE_ENERGY: float = 1.25
const RIM_OPEN_ENERGY: float = 2.25
const GLOW_IDLE_ENERGY: float = 0.06
const GLOW_OPEN_ENERGY: float = 0.24

@export var mode: TubeMode = TubeMode.PERMITTED
@export_range(0, 100, 1, "suffix:CR") var mismatch_penalty: int = 15

@export_group("Materials")
@export var housing_material: Material
@export var blades_material: Material
@export var collar_material: Material
@export var throat_material: Material
@export var permitted_rim_material: Material
@export var prohibited_rim_material: Material
@export var permitted_label_material: Material
@export var prohibited_label_material: Material
@export var permitted_pipe_material: Material
@export var prohibited_pipe_material: Material

@export_group("Verdict Effects")
@export var accepted_stamp: QuadMesh
@export var rejected_stamp: QuadMesh

@onready var _model: Node3D = %Model
@onready var _suction_zone: Area3D = %SuctionZone
@onready var _proximity_zone: Area3D = %ProximityZone
@onready var _approach: Marker3D = %IntakeApproach
@onready var _throat: Marker3D = %ThroatTarget
@onready var _airflow: GPUParticles3D = %Airflow
@onready var _rim_glow: OmniLight3D = %RimGlow
@onready var _suction_audio: AudioStreamPlayer3D = %SuctionAudio
@onready var _error_audio: AudioStreamPlayer3D = %ErrorAudio
@onready var _iris_audio: AudioStreamPlayer3D = %IrisAudio
@onready var _suction_open_timer: Timer = %SuctionOpenTimer
@onready var _verdict_stamp: CPUParticles3D = %VerdictStamp

var _iris_anim: AnimationPlayer
var _rim_mat_instance: StandardMaterial3D
var _proximity_sources: Array[Node] = []
var _aim_hovered: bool = false
var _iris_open: bool = false
var _last_iris_audio_msec: int = 0
var _glow_tween: Tween


func _ready() -> void:
	add_to_group("sorting_tube")
	set_physics_process(false)
	if _suction_zone != null and not _suction_zone.body_entered.is_connected(_on_suction_body_entered):
		_suction_zone.body_entered.connect(_on_suction_body_entered)
	if _proximity_zone != null:
		for pair: Array in [
			[_proximity_zone.body_entered, _on_proximity_entered],
			[_proximity_zone.body_exited, _on_proximity_exited],
			[_proximity_zone.area_entered, _on_proximity_entered],
			[_proximity_zone.area_exited, _on_proximity_exited],
		]:
			if not (pair[0] as Signal).is_connected(pair[1] as Callable):
				(pair[0] as Signal).connect(pair[1] as Callable)
	if _suction_open_timer != null and not _suction_open_timer.timeout.is_connected(_refresh_iris_state):
		_suction_open_timer.timeout.connect(_refresh_iris_state)
	if _model != null:
		_iris_anim = _model.find_child("AnimationPlayer", true, false) as AnimationPlayer
		if _iris_anim != null and _iris_anim.has_animation(IRIS_ANIMATION):
			_iris_anim.play(IRIS_ANIMATION)
			_iris_anim.seek(0.0, true)
			_iris_anim.stop()
	_apply_mode_visuals()


func _on_item_sorted(_item_id: StringName, correct: bool) -> void:
	_verdict_stamp.mesh = accepted_stamp if correct else rejected_stamp
	_verdict_stamp.restart()


func get_intake_target() -> Marker3D: return _approach
func get_aperture_center() -> Vector3: return to_global(Vector3(0.0, 0.185, 0.024))
func is_busy_sucking() -> bool: return _suction_open_timer != null and not _suction_open_timer.is_stopped()
func is_iris_open() -> bool: return _iris_open
func get_tube_name() -> String: return "Red Tube (Reject)" if mode == TubeMode.PROHIBITED else "Green Tube (Accept)"
func get_deposit_prompt() -> String: return "E  ·  Vacuum into " + get_tube_name()


func _apply_mode_visuals() -> void:
	var is_red: bool = mode == TubeMode.PROHIBITED
	var base_rim: Material = prohibited_rim_material if is_red else permitted_rim_material
	if base_rim != null:
		_rim_mat_instance = base_rim.duplicate() as StandardMaterial3D
		if _rim_mat_instance != null:
			_rim_mat_instance.emission_energy_multiplier = RIM_IDLE_ENERGY
	var mat_map: Dictionary = {
		"RimOutline": _rim_mat_instance,
		"Nameplate": prohibited_label_material if is_red else permitted_label_material,
		"PipeAccent": prohibited_pipe_material if is_red else permitted_pipe_material,
		"Housing": housing_material,
		"Collar": collar_material,
		"Throat": throat_material,
		"IrisBlade_": blades_material,
	}
	if _model != null:
		for node: Node in _model.find_children("*", "MeshInstance3D", true, false):
			for prefix: String in mat_map:
				if node.name.begins_with(prefix) and mat_map[prefix] != null:
					(node as MeshInstance3D).material_override = mat_map[prefix]
					break
	if _rim_glow != null:
		_rim_glow.light_color = Color(0.95, 0.2, 0.16, 1.0) if is_red else Color(0.2, 0.9, 0.45, 1.0)
		_rim_glow.light_energy = GLOW_IDLE_ENERGY


func _physics_process(_delta: float) -> void:
	if _proximity_sources.is_empty():
		set_physics_process(false)
		return
	_refresh_self_and_siblings()


func _get_sibling_tubes() -> Array[SortingTube]:
	var siblings: Array[SortingTube] = []
	var parent_node: Node = get_parent()
	if parent_node == null or not is_inside_tree():
		return siblings
	for node: Node in get_tree().get_nodes_in_group("sorting_tube"):
		if node is SortingTube and node != self and node.get_parent() == parent_node:
			siblings.append(node as SortingTube)
	return siblings


func _refresh_self_and_siblings() -> void:
	_refresh_iris_state()
	for sibling: SortingTube in _get_sibling_tubes():
		sibling._refresh_iris_state()


func set_aim_hovered(hovered: bool) -> void:
	if _aim_hovered != hovered:
		_aim_hovered = hovered
		_refresh_self_and_siblings()


func _resolve_find_from_node(node: Node) -> FindItem:
	if node is FindItem:
		return node as FindItem
	return node.get_parent() as FindItem if (node is Area3D and node.get_parent() is FindItem) else null


func _is_valid_find(item: FindItem) -> bool:
	return is_instance_valid(item) and not item.is_queued_for_deletion() and not item.is_in_group("intake_bin") and not item.has_meta(&"sucked_by_tube")


func _on_proximity_entered(node: Node) -> void:
	if not _is_valid_find(_resolve_find_from_node(node)):
		return
	if not _proximity_sources.has(node):
		_proximity_sources.append(node)
	set_physics_process(true)
	_refresh_self_and_siblings()


func _on_proximity_exited(node: Node) -> void:
	_proximity_sources.erase(node)
	if _proximity_sources.is_empty():
		set_physics_process(false)
	_refresh_self_and_siblings()


func _has_exclusive_nearby_item() -> bool:
	var my_center: Vector3 = get_aperture_center()
	var siblings: Array[SortingTube] = _get_sibling_tubes()
	for idx: int in range(_proximity_sources.size() - 1, -1, -1):
		var src: Node = _proximity_sources[idx]
		if not is_instance_valid(src) or not src.is_inside_tree():
			_proximity_sources.remove_at(idx)
			continue
		var item: FindItem = _resolve_find_from_node(src)
		if not _is_valid_find(item):
			continue
		var my_dist: float = item.global_position.distance_squared_to(my_center)
		var blocked: bool = false
		for sibling: SortingTube in siblings:
			if item.global_position.distance_squared_to(sibling.get_aperture_center()) < my_dist:
				blocked = true
				break
		if not blocked:
			return true
	if _proximity_sources.is_empty():
		set_physics_process(false)
	return false


func _refresh_iris_state() -> void:
	var siblings: Array[SortingTube] = _get_sibling_tubes()
	var sibling_priority: bool = false
	for sibling: SortingTube in siblings:
		if sibling.is_busy_sucking() or (sibling._aim_hovered and not _aim_hovered):
			sibling_priority = true
			break
	var should_open: bool = is_busy_sucking() or (not sibling_priority and (_aim_hovered or _has_exclusive_nearby_item()))
	if should_open == _iris_open:
		return
	_iris_open = should_open
	if _iris_open:
		for sibling: SortingTube in siblings:
			if sibling._iris_open and not sibling.is_busy_sucking():
				sibling._set_iris_open_visuals(false)
	_set_iris_open_visuals(_iris_open)


func _set_iris_open_visuals(open: bool) -> void:
	_iris_open = open
	if _iris_anim != null and _iris_anim.has_animation(IRIS_ANIMATION):
		_iris_anim.play(IRIS_ANIMATION, -1.0, 1.7 if _iris_open else -1.4, not _iris_open and not _iris_anim.is_playing())
	var now: int = Time.get_ticks_msec()
	if _iris_audio != null and _iris_audio.stream != null and now - _last_iris_audio_msec >= IRIS_AUDIO_COOLDOWN_MSEC:
		_last_iris_audio_msec = now
		_iris_audio.pitch_scale = randf_range(1.18, 1.28) if _iris_open else randf_range(0.88, 0.96)
		_iris_audio.play()
	if _glow_tween != null and _glow_tween.is_running():
		_glow_tween.kill()
	_glow_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if _rim_glow != null:
		_glow_tween.tween_property(_rim_glow, "light_energy", GLOW_OPEN_ENERGY if _iris_open else GLOW_IDLE_ENERGY, 0.18)
	if _rim_mat_instance != null:
		_glow_tween.tween_property(_rim_mat_instance, "emission_energy_multiplier", RIM_OPEN_ENERGY if _iris_open else RIM_IDLE_ENERGY, 0.18)


func is_over_tube(point: Vector3) -> bool:
	var local: Vector3 = to_local(point)
	var dz: float = local.z - 0.024
	return local.y >= 0.08 and local.y <= 0.34 and (local.x * local.x + dz * dz) <= (0.105 * 0.105)


func _on_suction_body_entered(body: Node3D) -> void:
	if body is FindItem:
		_try_suck_entered_body.call_deferred(body as FindItem)


func _try_suck_entered_body(item: FindItem) -> void:
	if _is_valid_find(item) and not item.freeze:
		suck_item(item)


func suck_item(item: FindItem) -> bool:
	if not _is_valid_find(item):
		return false
	item.set_meta(&"sucked_by_tube", true)
	item.cancel_pickup_tween()
	if _suction_open_timer != null:
		_suction_open_timer.start()
	_refresh_iris_state()
	item.freeze = true
	item.collision_layer = 0
	item.collision_mask = 0
	if item.grip_area != null:
		item.grip_area.collision_layer = 0
	if item.get_parent() != self:
		item.reparent(self, true)
	if _suction_audio != null:
		_suction_audio.pitch_scale = randf_range(0.95, 1.08)
		_suction_audio.play()
	if _airflow != null:
		_airflow.restart()
		_airflow.emitting = true

	var approach_pos: Vector3 = _approach.global_position if _approach != null else to_global(Vector3(0, 0.27, 0.024))
	var throat_pos: Vector3 = _throat.global_position if _throat != null else to_global(Vector3(0, 0.13, 0.024))
	var pull: Tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	pull.tween_property(item, "global_position", approach_pos, 0.09).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
	pull.tween_property(item, "global_position", throat_pos, 0.15).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	pull.parallel().tween_property(item, "scale", item.scale * 0.15, 0.15).set_ease(Tween.EASE_IN)
	pull.parallel().tween_property(item, "rotation_degrees:y", item.rotation_degrees.y + 220.0, 0.15)
	pull.tween_callback(_finish_suction.bind(item))
	return true


func _finish_suction(item: FindItem) -> void:
	if not is_instance_valid(item) or item.is_queued_for_deletion():
		return
	var item_id: StringName = item.item_id
	var item_name: String = item.display_name
	var base_val: int = item.item_data.base_value if item.item_data != null else 10
	item.queue_free()

	var d_mgr: DirectiveEconomy = get_node_or_null("/root/Directives") as DirectiveEconomy
	if d_mgr == null:
		item_sorted.emit(item_id, true)
		find_sorted.emit(item, true)
		return
	var is_prohibited: bool = d_mgr.is_item_prohibited(item_id)
	var correct: bool = (mode == TubeMode.PROHIBITED) == is_prohibited
	if not correct:
		d_mgr.record_sorting_error(item_id, item_name, mismatch_penalty, is_prohibited)
		if _error_audio != null:
			_error_audio.play()
	elif mode == TubeMode.PROHIBITED:
		d_mgr.confiscate_item(item_id, item_name)
	else:
		d_mgr.process_scrap_item(item_id, item_name, base_val)
	item_sorted.emit(item_id, correct)
	find_sorted.emit(item, correct)
