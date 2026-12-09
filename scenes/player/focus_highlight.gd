extends Node

## Renders a screen-space outer-contour highlight around the focused interactable object.
## Uses a dedicated SubViewport + render layer so only the composite outer silhouette is outlined,
## with zero GPU/CPU cost when nothing is focused.

const HIGHLIGHT_LAYER: int = 20

## Screen-space contour ShaderMaterial applied to the fullscreen HighlightRect.
@export var highlight_material: Material

@onready var _main_camera: Camera3D = %Camera3D
@onready var _highlight_viewport: SubViewport = %HighlightViewport
@onready var _highlight_camera: Camera3D = %HighlightCamera
@onready var _highlight_rect: ColorRect = %HighlightRect

var _meshes: Array[MeshInstance3D] = []


func _ready() -> void:
	set_process(false)
	_highlight_rect.visible = false
	_highlight_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if highlight_material is ShaderMaterial:
		_highlight_rect.material = highlight_material
		(highlight_material as ShaderMaterial).set_shader_parameter(&"mask_tex", _highlight_viewport.get_texture())
	var root_viewport: Viewport = get_viewport()
	if root_viewport != null and not root_viewport.size_changed.is_connected(_sync_viewport_size):
		root_viewport.size_changed.connect(_sync_viewport_size)
	_sync_viewport_size()


func _process(_delta: float) -> void:
	_sync_camera()


## Switches the outer-contour highlight to the newly focused target or clears it when null.
func set_focus(target: Node3D) -> void:
	_clear()
	if target == null:
		return
	if target is MeshInstance3D:
		var root_mesh: MeshInstance3D = target as MeshInstance3D
		root_mesh.set_layer_mask_value(HIGHLIGHT_LAYER, true)
		_meshes.append(root_mesh)
	for node: Node in target.find_children("*", "MeshInstance3D", true, false):
		var mesh: MeshInstance3D = node as MeshInstance3D
		if mesh == null:
			continue
		mesh.set_layer_mask_value(HIGHLIGHT_LAYER, true)
		_meshes.append(mesh)
	if _meshes.is_empty():
		return
	_sync_viewport_size()
	_sync_camera()
	_highlight_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_highlight_rect.visible = true
	set_process(true)


func _clear() -> void:
	for mesh: MeshInstance3D in _meshes:
		if is_instance_valid(mesh):
			mesh.set_layer_mask_value(HIGHLIGHT_LAYER, false)
	_meshes.clear()
	set_process(false)
	if is_instance_valid(_highlight_rect):
		_highlight_rect.visible = false
	if is_instance_valid(_highlight_viewport):
		_highlight_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED


func _sync_viewport_size() -> void:
	if not is_instance_valid(_highlight_viewport):
		return
	var root_viewport: Viewport = get_viewport()
	if root_viewport == null:
		return
	var target_size: Vector2i = Vector2i(root_viewport.get_visible_rect().size)
	target_size.x = maxi(target_size.x, 1)
	target_size.y = maxi(target_size.y, 1)
	if _highlight_viewport.size != target_size:
		_highlight_viewport.size = target_size


func _sync_camera() -> void:
	if not is_instance_valid(_main_camera) or not is_instance_valid(_highlight_camera):
		return
	_highlight_camera.global_transform = _main_camera.global_transform
	_highlight_camera.fov = _main_camera.fov
	_highlight_camera.near = _main_camera.near
	_highlight_camera.far = _main_camera.far
