class_name VisualStyleApplier
extends MeshInstance3D

## Applies the active VisualStylePreset from Settings to the fullscreen WarehouseStyle quad
## and listens for runtime preset hotkeys ([ / ] or F6 / F7 to cycle, \ or F8 to reset).

var _original_material: Material
var _settings: GameSettings


func _ready() -> void:
	_original_material = material_override
	_settings = get_node_or_null("/root/Settings") as GameSettings
	if _settings != null:
		if not _settings.visual_style_changed.is_connected(_on_visual_style_changed):
			_settings.visual_style_changed.connect(_on_visual_style_changed)
		_apply_style(_settings.visual_style_id)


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
	if preset == null or preset.id == &"original":
		visible = true
		material_override = _original_material if _original_material != null else (preset.material if preset != null else null)
		return
	if preset.material == null:
		visible = false
		return
	visible = true
	material_override = preset.material
