class_name ClaimsBoardSheet
extends Node3D

## Interactive contraband notice sheet on the ClaimsBoard.
## Renders item 3D preview and status card only on state change (UPDATE_ONCE).

const ContrabandEntry = preload("res://scripts/resources/contraband_entry.gd")
const FindItemRegistry = preload("res://scripts/resources/find_item_registry.gd")

const COLOR_WANTED: Color = Color(0.7, 0.15, 0.12, 1.0)
const COLOR_CONFISCATED: Color = Color(0.122, 0.42, 0.212, 1.0)
const COLOR_PROGRESS_ACTIVE: Color = Color(0.09, 0.075, 0.06, 1.0)
const COLOR_PROGRESS_DONE: Color = Color(0.122, 0.42, 0.212, 1.0)

@onready var sub_viewport: SubViewport = %SubViewport
@onready var preview_viewport: SubViewport = %PreviewViewport
@onready var preview_camera: Camera3D = %PreviewCamera
@onready var stamp_banner: PanelContainer = %StampBanner
@onready var stamp_label: Label = %StampLabel
@onready var item_name_label: Label = %ItemNameLabel
@onready var progress_label: Label = %ProgressLabel
@onready var reward_label: Label = %RewardLabel
@onready var item_preview_root: Node3D = %ItemPreviewRoot
@onready var display_mesh: MeshInstance3D = %DisplayMesh

var current_entry: ContrabandEntry
var _preview_instance: Node3D
var _render_revision: int = 0
var _loaded_item_id: StringName = &""


func _ready() -> void:
	_configure_sheet_material()
	_make_dynamic_styles_unique()
	if current_entry != null:
		update_display()
	else:
		_disable_viewports()


func setup_entry(entry: ContrabandEntry) -> void:
	current_entry = entry
	if is_node_ready():
		update_display()


func update_display() -> void:
	if current_entry == null:
		visible = false
		_disable_viewports()
		return
	visible = true

	_apply_title(current_entry.display_name)
	_apply_metrics(current_entry)
	_apply_status_banner(current_entry.is_fulfilled)
	var needs_3d_render: bool = _load_3d_preview(current_entry.item_id)
	_schedule_refresh(needs_3d_render)


func _configure_sheet_material() -> void:
	if display_mesh == null or sub_viewport == null:
		return
	var base_mat: Material = display_mesh.get_active_material(0)
	var mat: StandardMaterial3D
	if base_mat is StandardMaterial3D:
		mat = base_mat.duplicate() as StandardMaterial3D
	else:
		mat = StandardMaterial3D.new()
	mat.albedo_texture = sub_viewport.get_texture()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	mat.roughness = 0.92
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	display_mesh.set_surface_override_material(0, mat)


func _make_dynamic_styles_unique() -> void:
	if stamp_banner != null:
		var style: StyleBox = stamp_banner.get_theme_stylebox(&"panel")
		if style != null:
			stamp_banner.add_theme_stylebox_override(&"panel", style.duplicate())
	for label: Label in [item_name_label, progress_label, stamp_label]:
		if label != null and label.label_settings != null:
			label.label_settings = label.label_settings.duplicate() as LabelSettings


func _apply_title(display_name: String) -> void:
	if item_name_label == null:
		return
	var upper: String = display_name.to_upper()
	item_name_label.text = upper
	if item_name_label.label_settings == null:
		return
	var len_chars: int = upper.length()
	if len_chars > 21:
		item_name_label.label_settings.font_size = 36
	elif len_chars > 13:
		item_name_label.label_settings.font_size = 40
	else:
		item_name_label.label_settings.font_size = 46


func _apply_metrics(entry: ContrabandEntry) -> void:
	if progress_label != null:
		progress_label.text = entry.get_progress_string()
		if progress_label.label_settings != null:
			progress_label.label_settings.font_color = (
				COLOR_PROGRESS_DONE if entry.is_fulfilled else COLOR_PROGRESS_ACTIVE
			)
	if reward_label != null:
		reward_label.text = "+%d CR" % entry.reward_per_unit


func _apply_status_banner(fulfilled: bool) -> void:
	if stamp_label != null:
		stamp_label.text = "CONFISCATED" if fulfilled else "WANTED"
		if stamp_label.label_settings != null:
			stamp_label.label_settings.font_size = 38 if fulfilled else 42
	if stamp_banner != null:
		var banner_style: StyleBoxFlat = stamp_banner.get_theme_stylebox(&"panel") as StyleBoxFlat
		if banner_style != null:
			banner_style.bg_color = COLOR_CONFISCATED if fulfilled else COLOR_WANTED


func _load_3d_preview(item_id: StringName) -> bool:
	if _loaded_item_id == item_id and is_instance_valid(_preview_instance):
		return false
	_loaded_item_id = item_id

	if _preview_instance != null:
		if _preview_instance.get_parent() != null:
			_preview_instance.get_parent().remove_child(_preview_instance)
		_preview_instance.queue_free()
		_preview_instance = null

	var data = FindItemRegistry.get_item_data(item_id)
	if data == null or data.model_path.is_empty():
		return true

	var glb_res: PackedScene = load(data.model_path) as PackedScene
	if glb_res == null:
		return true

	var model: Node3D = glb_res.instantiate() as Node3D
	if model == null:
		return true

	var pivot: Node3D = Node3D.new()
	pivot.rotation_degrees = Vector3(20.0, 35.0, 0.0)
	model.rotation_degrees = data.natural_rotation_deg
	pivot.add_child(model)
	item_preview_root.add_child(pivot)
	_preview_instance = pivot

	_fit_preview_to_camera(pivot)
	return true


func _fit_preview_to_camera(pivot: Node3D) -> void:
	if preview_camera == null or preview_viewport == null:
		return

	var cam_inv: Transform3D = preview_camera.transform.affine_inverse()
	var root_xform: Transform3D = cam_inv * pivot.transform
	var cam_aabb: AABB = _collect_transformed_aabb(pivot, root_xform)
	if cam_aabb.size.length_squared() < 0.000001:
		return

	var view_size: Vector2 = Vector2(preview_viewport.size)
	var aspect: float = view_size.x / maxf(view_size.y, 1.0)
	var cam_dist: float = preview_camera.transform.origin.length()
	var frustum_h: float = 2.0 * cam_dist * tan(deg_to_rad(preview_camera.fov) * 0.5)
	var frustum_w: float = frustum_h * aspect

	var scale_factor: float = minf(
		(frustum_w * 0.82) / maxf(cam_aabb.size.x, 0.001),
		(frustum_h * 0.82) / maxf(cam_aabb.size.y, 0.001)
	)
	pivot.scale = Vector3.ONE * scale_factor

	# Re-measure in camera space after scaling to center visually at the camera axis.
	var scaled_xform: Transform3D = cam_inv * pivot.transform
	var scaled_aabb: AABB = _collect_transformed_aabb(pivot, scaled_xform)
	var cam_center_offset: Vector3 = scaled_aabb.get_center()
	pivot.position -= preview_camera.transform.basis * Vector3(cam_center_offset.x, cam_center_offset.y, 0.0)


func _collect_transformed_aabb(node: Node, current_xform: Transform3D) -> AABB:
	var result: AABB = AABB()
	var has_aabb: bool = false

	if node is MeshInstance3D:
		var mesh_inst: MeshInstance3D = node as MeshInstance3D
		if mesh_inst.mesh != null:
			var local_aabb: AABB = current_xform * mesh_inst.get_aabb()
			result = local_aabb
			has_aabb = true

	for child: Node in node.get_children():
		var child_xform: Transform3D = current_xform
		if child is Node3D:
			child_xform = current_xform * (child as Node3D).transform
		var child_aabb: AABB = _collect_transformed_aabb(child, child_xform)
		if child_aabb.size.length_squared() > 0.0:
			result = result.merge(child_aabb) if has_aabb else child_aabb
			has_aabb = true

	return result


func _schedule_refresh(needs_3d_render: bool) -> void:
	_render_revision += 1
	var revision: int = _render_revision
	if needs_3d_render and preview_viewport != null:
		preview_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	if is_inside_tree():
		_refresh_outer_viewport(revision)


func _refresh_outer_viewport(revision: int) -> void:
	# Wait one frame so PreviewViewport finishes rendering and VBox layout settles.
	await get_tree().process_frame
	if not is_inside_tree() or revision != _render_revision:
		return
	if sub_viewport != null:
		sub_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


func _disable_viewports() -> void:
	if preview_viewport != null:
		preview_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if sub_viewport != null:
		sub_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
