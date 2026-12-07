class_name VisualStyleApplier
extends MeshInstance3D

## Applies the active VisualStylePreset from Settings to the fullscreen WarehouseStyle quad
## and listens for runtime preset hotkeys ([ / ] or F6 / F7 to cycle, \ or F8 to reset).

const LUGGAGE_STENCIL_MAT: Material = preload("res://resources/style_presets/materials/luggage_stencil_write.tres")
const LUGGAGE_STENCIL_GROUP: StringName = &"luggage_stencil_mesh"

## Optional decorative luggage roots outside BaggageBase (e.g., menu vortex items) that also receive luggage stencil.
@export var extra_luggage_roots: Array[Node] = []

var _original_material: Material
var _settings: GameSettings


func _ready() -> void:
	_original_material = material_override
	for extra_root: Node in extra_luggage_roots:
		register_luggage_visual(extra_root)
	_settings = get_node_or_null("/root/Settings") as GameSettings
	if _settings != null:
		if not _settings.visual_style_changed.is_connected(_on_visual_style_changed):
			_settings.visual_style_changed.connect(_on_visual_style_changed)
		_apply_style(_settings.visual_style_id)


static func is_luggage_stencil_active(tree: SceneTree) -> bool:
	if tree == null or tree.root == null:
		return false
	var settings_node: GameSettings = tree.root.get_node_or_null("Settings") as GameSettings
	if settings_node == null:
		return false
	var preset: VisualStylePreset = settings_node.get_active_visual_style_preset()
	return preset != null and preset.requires_luggage_stencil


static func get_idle_luggage_overlay(geom: GeometryInstance3D) -> Material:
	if geom != null and geom.is_in_group(LUGGAGE_STENCIL_GROUP) and is_luggage_stencil_active(geom.get_tree()):
		return LUGGAGE_STENCIL_MAT
	return null


static func register_luggage_visual(root_node: Node) -> void:
	if not is_instance_valid(root_node):
		return
	var active: bool = is_luggage_stencil_active(root_node.get_tree())
	if root_node is GeometryInstance3D:
		_register_geometry(root_node as GeometryInstance3D, active)
	for child: Node in root_node.find_children("*", "GeometryInstance3D", true, false):
		_register_geometry(child as GeometryInstance3D, active)


static func _register_geometry(geom: GeometryInstance3D, active: bool) -> void:
	if geom == null:
		return
	if not geom.is_in_group(LUGGAGE_STENCIL_GROUP):
		geom.add_to_group(LUGGAGE_STENCIL_GROUP)
	_set_geometry_stencil_overlay(geom, active)


static func _set_geometry_stencil_overlay(geom: GeometryInstance3D, active: bool) -> void:
	if not is_instance_valid(geom):
		return
	# Preserve focus highlight overlay while hovered; FocusHighlight restores LUGGAGE_STENCIL_MAT on exit.
	if geom.material_overlay == null or geom.material_overlay == LUGGAGE_STENCIL_MAT:
		geom.material_overlay = LUGGAGE_STENCIL_MAT if active else null


func _exit_tree() -> void:
	if _settings != null and _settings.visual_style_changed.is_connected(_on_visual_style_changed):
		_settings.visual_style_changed.disconnect(_on_visual_style_changed)


func _unhandled_input(event: InputEvent) -> void:
	if _settings == null:
		return
	if event.is_action_pressed(&"visual_style_next", false):
		_settings.cycle_visual_style(1)
		_settings.save_settings()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"visual_style_prev", false):
		_settings.cycle_visual_style(-1)
		_settings.save_settings()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed(&"visual_style_reset", false):
		_settings.reset_visual_style()
		_settings.save_settings()
		get_viewport().set_input_as_handled()


func _on_visual_style_changed(style_id: StringName) -> void:
	_apply_style(style_id)


func _apply_style(style_id: StringName) -> void:
	if _settings == null:
		return
	var preset: VisualStylePreset = _settings.get_visual_style_preset(style_id)
	var stencil_active: bool = preset != null and preset.requires_luggage_stencil
	_sync_luggage_stencil_group(stencil_active)
	if preset == null or preset.id == &"original":
		visible = true
		material_override = _original_material if _original_material != null else (preset.material if preset != null else null)
		return
	if preset.material == null:
		visible = false
		return
	visible = true
	material_override = preset.material


func _sync_luggage_stencil_group(active: bool) -> void:
	var tree: SceneTree = get_tree()
	if tree == null:
		return
	for node: Node in tree.get_nodes_in_group(LUGGAGE_STENCIL_GROUP):
		_set_geometry_stencil_overlay(node as GeometryInstance3D, active)
