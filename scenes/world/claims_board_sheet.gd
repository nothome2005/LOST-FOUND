class_name ClaimsBoardSheet
extends Node3D

## Interactive contraband notice sheet on the ClaimsBoard.
## Displays 3D preview photo of prohibited item, title, progress counter and status stamp.

const ContrabandEntry = preload("res://scripts/resources/contraband_entry.gd")
const FindItemRegistry = preload("res://scripts/resources/find_item_registry.gd")

@onready var sub_viewport: SubViewport = %SubViewport
@onready var item_name_label: Label = %ItemNameLabel
@onready var progress_label: Label = %ProgressLabel
@onready var reward_label: Label = %RewardLabel
@onready var stamp_label: Label = %StampLabel
@onready var item_preview_root: Node3D = %ItemPreviewRoot
@onready var display_mesh: MeshInstance3D = %DisplayMesh

var current_entry: ContrabandEntry
var _preview_instance: Node3D

func _ready() -> void:
	_ensure_nodes()
	if display_mesh != null and sub_viewport != null:
		var base_mat: Material = display_mesh.get_active_material(0)
		var mat: StandardMaterial3D
		if base_mat is StandardMaterial3D:
			mat = base_mat.duplicate() as StandardMaterial3D
		else:
			mat = StandardMaterial3D.new()
		mat.albedo_texture = sub_viewport.get_texture()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
		mat.roughness = 0.85
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		display_mesh.set_surface_override_material(0, mat)
	if current_entry != null:
		update_display()

func _ensure_nodes() -> void:
	if item_name_label == null:
		item_name_label = find_child("ItemNameLabel", true, false) as Label
	if progress_label == null:
		progress_label = find_child("ProgressLabel", true, false) as Label
	if reward_label == null:
		reward_label = find_child("RewardLabel", true, false) as Label
	if stamp_label == null:
		stamp_label = find_child("StampLabel", true, false) as Label
	if item_preview_root == null:
		item_preview_root = find_child("ItemPreviewRoot", true, false) as Node3D
	if display_mesh == null:
		display_mesh = find_child("DisplayMesh", true, false) as MeshInstance3D
	if sub_viewport == null:
		sub_viewport = find_child("SubViewport", true, false) as SubViewport

func setup_entry(entry: ContrabandEntry) -> void:
	current_entry = entry
	if is_node_ready():
		update_display()

func update_display() -> void:
	_ensure_nodes()
	if current_entry == null:
		visible = false
		return
	visible = true
	if item_name_label != null:
		item_name_label.text = current_entry.display_name.to_upper()
	if progress_label != null:
		progress_label.text = "CONFISCATED: %s" % current_entry.get_progress_string()
	if reward_label != null:
		reward_label.text = "+%d CR PER PIECE" % current_entry.reward_per_unit

	if stamp_label != null:
		if current_entry.is_fulfilled:
			stamp_label.text = "« CONFISCATED »"
			stamp_label.modulate = Color(0.12, 0.75, 0.25)
			stamp_label.rotation_degrees = -8.0
		else:
			stamp_label.text = "« WANTED »"
			stamp_label.modulate = Color(0.85, 0.15, 0.12)
			stamp_label.rotation_degrees = 0.0

	_load_3d_preview(current_entry.item_id)

func _load_3d_preview(item_id: StringName) -> void:
	if _preview_instance != null:
		_preview_instance.queue_free()
		_preview_instance = null

	var data = FindItemRegistry.get_item_data(item_id)
	if data == null or data.model_path.is_empty():
		return

	var glb_res: PackedScene = load(data.model_path) as PackedScene
	if glb_res == null:
		return

	_preview_instance = glb_res.instantiate() as Node3D
	if _preview_instance != null:
		item_preview_root.add_child(_preview_instance)
		_preview_instance.position = Vector3(0, -0.02, 0)
		_preview_instance.rotation_degrees = Vector3(15, 35, 0) + data.natural_rotation_deg
		# Automatic scaling to fit preview viewport
		var max_dim: float = maxf(data.collision_size.x, maxf(data.collision_size.y, data.collision_size.z))
		if max_dim > 0.01:
			var scale_factor: float = 0.22 / max_dim
			_preview_instance.scale = Vector3.ONE * scale_factor
