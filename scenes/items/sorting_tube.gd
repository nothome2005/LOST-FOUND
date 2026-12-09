class_name SortingTube
extends StaticBody3D

## Pneumatic sorting tube on the workbench that vacuums FindItems into
## either the Permitted (green) or Contraband/Prohibited (red) chute.

enum TubeMode {
	PERMITTED = 0,
	PROHIBITED = 1,
}

signal item_sorted(item_id: StringName, correct_tube: bool)

@export var mode: TubeMode = TubeMode.PERMITTED
@export var permitted_rim_material: Material
@export var prohibited_rim_material: Material
@export_range(0, 100, 1, "suffix:CR") var mismatch_penalty: int = 15

@export_group("Verdict Effects")
## World-space stamp for a correctly routed item.
@export var accepted_stamp: QuadMesh
## World-space stamp for a sorting mistake.
@export var rejected_stamp: QuadMesh

@onready var _model: Node3D = %Model
@onready var _suction_zone: Area3D = %SuctionZone
@onready var _approach: Marker3D = %IntakeApproach
@onready var _throat: Marker3D = %ThroatTarget
@onready var _airflow: GPUParticles3D = %Airflow
@onready var _rim_glow: OmniLight3D = %RimGlow
@onready var _suction_audio: AudioStreamPlayer3D = %SuctionAudio
@onready var _error_audio: AudioStreamPlayer3D = %ErrorAudio
## Reused for each verdict, including consecutive items in the same tube.
@onready var _verdict_stamp: CPUParticles3D = %VerdictStamp


func _ready() -> void:
	add_to_group("sorting_tube")
	if _suction_zone != null and not _suction_zone.body_entered.is_connected(_on_suction_body_entered):
		_suction_zone.body_entered.connect(_on_suction_body_entered)
	_apply_mode_visuals()


## Displays the latest sorting result above the mouth of this tube.
func _on_item_sorted(_item_id: StringName, correct: bool) -> void:
	_verdict_stamp.mesh = accepted_stamp if correct else rejected_stamp
	_verdict_stamp.restart()


func _apply_mode_visuals() -> void:
	var is_red: bool = mode == TubeMode.PROHIBITED
	var rim_mat: Material = prohibited_rim_material if is_red else permitted_rim_material
	if _model != null and rim_mat != null:
		_apply_rim_material_recursive(_model, rim_mat)
	if _rim_glow != null:
		_rim_glow.light_color = Color(0.95, 0.2, 0.16, 1.0) if is_red else Color(0.2, 0.9, 0.45, 1.0)


func _apply_rim_material_recursive(node: Node, mat: Material) -> void:
	if node is MeshInstance3D and node.name.begins_with("RimOutline"):
		(node as MeshInstance3D).material_override = mat
	for child: Node in node.get_children():
		_apply_rim_material_recursive(child, mat)


## Human-readable name for HUD prompts.
func get_tube_name() -> String:
	return "Red Tube (Prohibited)" if mode == TubeMode.PROHIBITED else "Green Tube (Permitted)"


## Action prompt shown when aiming at this tube while holding a FindItem.
func get_deposit_prompt() -> String:
	return "E  ·  Vacuum into " + get_tube_name()


## Checks whether a world-space point is above or inside the tube's funnel mouth.
func is_over_tube(point: Vector3) -> bool:
	var local: Vector3 = to_local(point)
	var radial_sq: float = local.x * local.x + local.z * local.z
	return radial_sq <= (0.155 * 0.155) and local.y >= 0.05 and local.y <= 0.65


func _on_suction_body_entered(body: Node3D) -> void:
	if body is FindItem:
		_try_suck_entered_body.call_deferred(body as FindItem)


func _try_suck_entered_body(item: FindItem) -> void:
	if not is_instance_valid(item) or item.is_queued_for_deletion():
		return
	if item.is_in_group("intake_bin") or item.has_meta(&"sucked_by_tube"):
		return
	# Skip items still actively held/frozen by player carry or inside a closed bag
	if item.freeze:
		return
	suck_item(item)


## Vacuums a FindItem into the tube and evaluates it against active directives.
func suck_item(item: FindItem) -> bool:
	if not is_instance_valid(item) or item.is_queued_for_deletion():
		return false
	if item.is_in_group("intake_bin") or item.has_meta(&"sucked_by_tube"):
		return false
	item.set_meta(&"sucked_by_tube", true)
	item.cancel_pickup_tween()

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

	var approach_pos: Vector3 = _approach.global_position if _approach != null else to_global(Vector3(0, 0.34, 0))
	var throat_pos: Vector3 = _throat.global_position if _throat != null else to_global(Vector3(0, 0.16, 0))
	var start_scale: Vector3 = item.scale

	var pull: Tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	pull.tween_property(item, "global_position", approach_pos, 0.09).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_SINE)
	pull.tween_property(item, "global_position", throat_pos, 0.15).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	pull.parallel().tween_property(item, "scale", start_scale * 0.15, 0.15).set_ease(Tween.EASE_IN)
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
		return

	var is_prohibited: bool = d_mgr.is_item_prohibited(item_id)
	var correct: bool = false
	if mode == TubeMode.PROHIBITED:
		if is_prohibited:
			d_mgr.confiscate_item(item_id, item_name)
			correct = true
		else:
			d_mgr.record_sorting_error(item_id, item_name, mismatch_penalty, false)
			if _error_audio != null:
				_error_audio.play()
	else:
		if not is_prohibited:
			d_mgr.process_scrap_item(item_id, item_name, base_val)
			correct = true
		else:
			d_mgr.record_sorting_error(item_id, item_name, mismatch_penalty, true)
			if _error_audio != null:
				_error_audio.play()

	item_sorted.emit(item_id, correct)
