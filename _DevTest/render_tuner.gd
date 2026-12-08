extends Control

## Live in-game post-process render tuner for VisualStyleApplier materials.
## Supports saving/loading custom presets (user://render_tuner_presets.cfg)
## and always allows resetting back to untouched original defaults.
## Toggle with F4 or the top-right "Render (F4)" button.

const CUSTOM_PRESETS_PATH: String = "user://render_tuner_presets.cfg"
const BACKUPS_PATH: String = "user://render_tuner_backups.cfg"
const MoonControls = preload("res://_DevTest/render_tuner_moon.gd")

@onready var _open_btn: Button = %OpenButton
@onready var _panel: PanelContainer = %TunerPanel
@onready var _preset_option: OptionButton = %PresetOption
@onready var _delete_preset_btn: Button = %DeletePresetButton
@onready var _preset_name_edit: LineEdit = %PresetNameEdit
@onready var _filter_edit: LineEdit = %FilterEdit
@onready var _material_label: Label = %MaterialLabel
@onready var _params_box: VBoxContainer = %ParamsContainer
@onready var _status_label: Label = %StatusLabel
@onready var _moon_controls: MoonControls = %MoonControls

var _settings: GameSettings
var _applier: VisualStyleApplier
var _active_materials: Array[ShaderMaterial] = []
var _session_base_snapshots: Dictionary = {} # mat_key -> Dictionary(uniform -> value)
var _param_rows: Array[Dictionary] = [] # {row: Control, header: Control, name: String, group: String}
var _group_headers: Array[Dictionary] = [] # {header: Control, group: String}
var _was_mouse_captured: bool = false

var _presets: Array[VisualStylePreset] = []
var _custom_presets: Dictionary = {} # name -> {base_id: String, passes: Array[Dictionary]}
var _option_entries: Array[Dictionary] = [] # {kind: "builtin"|"custom", id: String}
var _active_custom_name: String = ""
var _pending_custom_apply: String = ""


func _ready() -> void:
	_panel.visible = false
	_settings = get_node_or_null("/root/Settings") as GameSettings
	if _settings != null and not _settings.visual_style_changed.is_connected(_on_visual_style_changed):
		_settings.visual_style_changed.connect(_on_visual_style_changed)
	_load_custom_presets()
	_populate_presets()
	call_deferred(&"_refresh_target")


func _exit_tree() -> void:
	if _settings != null and _settings.visual_style_changed.is_connected(_on_visual_style_changed):
		_settings.visual_style_changed.disconnect(_on_visual_style_changed)


func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var key_event: InputEventKey = event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return
	if key_event.keycode == KEY_F4:
		toggle_panel()
		get_viewport().set_input_as_handled()
	elif key_event.keycode == KEY_ESCAPE and _panel.visible:
		close_panel()
		get_viewport().set_input_as_handled()


func toggle_panel() -> void:
	if _panel.visible:
		close_panel()
	else:
		open_panel()


func open_panel() -> void:
	_panel.visible = true
	_was_mouse_captured = (Input.mouse_mode == Input.MOUSE_MODE_CAPTURED)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_refresh_target()


func close_panel() -> void:
	_panel.visible = false
	if _was_mouse_captured:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _on_open_button_pressed() -> void:
	toggle_panel()


func _on_close_button_pressed() -> void:
	close_panel()


func _on_visual_style_changed(_style_id: StringName) -> void:
	if _pending_custom_apply.is_empty():
		_active_custom_name = ""
	_sync_preset_selection()
	call_deferred(&"_refresh_target")


func _populate_presets() -> void:
	_preset_option.clear()
	_presets.clear()
	_option_entries.clear()
	if _settings != null:
		_presets = _settings.get_visual_style_presets()
		for preset: VisualStylePreset in _presets:
			var idx: int = _preset_option.item_count
			_preset_option.add_item(preset.display_name, idx)
			_option_entries.append({"kind": "builtin", "id": String(preset.id)})

	var custom_names: Array = _custom_presets.keys()
	custom_names.sort()
	if not custom_names.is_empty():
		_preset_option.add_separator("Saved Custom Presets")
		_option_entries.append({"kind": "separator", "id": ""})
		for cname_var: Variant in custom_names:
			var cname: String = str(cname_var)
			var idx: int = _preset_option.item_count
			_preset_option.add_item("★ " + cname, idx)
			_option_entries.append({"kind": "custom", "id": cname})

	_sync_preset_selection()


func _sync_preset_selection() -> void:
	if not _active_custom_name.is_empty():
		for i: int in _option_entries.size():
			var entry: Dictionary = _option_entries[i]
			if entry["kind"] == "custom" and entry["id"] == _active_custom_name:
				if _preset_option.selected != i:
					_preset_option.select(i)
				_delete_preset_btn.disabled = false
				return
	_delete_preset_btn.disabled = true
	if _settings == null:
		return
	var active_id: String = String(_settings.visual_style_id)
	for i: int in _option_entries.size():
		var entry: Dictionary = _option_entries[i]
		if entry["kind"] == "builtin" and entry["id"] == active_id:
			if _preset_option.selected != i:
				_preset_option.select(i)
			return


func _on_preset_option_item_selected(index: int) -> void:
	if _settings == null or index < 0 or index >= _option_entries.size():
		return
	var entry: Dictionary = _option_entries[index]
	if entry["kind"] == "builtin":
		_active_custom_name = ""
		_pending_custom_apply = ""
		_delete_preset_btn.disabled = true
		var target_id: StringName = StringName(entry["id"])
		if _settings.visual_style_id == target_id:
			_refresh_target()
			_restore_session_base_to_active()
			_rebuild_params_ui()
		else:
			_settings.set_visual_style(target_id)
			_settings.save_settings()
	elif entry["kind"] == "custom":
		var cname: String = str(entry["id"])
		_apply_custom_preset(cname)


func _apply_custom_preset(cname: String) -> void:
	if not _custom_presets.has(cname):
		return
	var data: Dictionary = _custom_presets[cname]
	var base_id: StringName = StringName(str(data.get("base_id", "original")))
	_active_custom_name = cname
	_pending_custom_apply = cname
	_delete_preset_btn.disabled = false
	_preset_name_edit.text = cname
	if _settings != null and _settings.visual_style_id != base_id:
		_settings.set_visual_style(base_id)
		_settings.save_settings()
	else:
		call_deferred(&"_refresh_target")
	_set_status("Loaded custom preset: " + cname)


func _on_filter_edit_text_changed(new_text: String) -> void:
	_apply_filter(new_text)


func _refresh_target() -> void:
	_applier = _find_visual_style_applier(get_tree().root)
	_active_materials.clear()
	if _applier != null and _applier.visible:
		var mat: Material = _applier.material_override
		while mat != null:
			if mat is ShaderMaterial:
				var smat: ShaderMaterial = mat as ShaderMaterial
				_active_materials.append(smat)
				_ensure_material_snapshots(smat)
			mat = mat.next_pass

	var world: World3D = get_viewport().find_world_3d()
	_moon_controls.bind_environment(world.environment if world != null else null)
	if _moon_controls.sky_material != null:
		_active_materials.append(_moon_controls.sky_material)
		_ensure_material_snapshots(_moon_controls.sky_material)

	if not _pending_custom_apply.is_empty():
		var cname: String = _pending_custom_apply
		_pending_custom_apply = ""
		_apply_custom_passes(cname)
	elif _active_custom_name.is_empty():
		_restore_session_base_to_active()

	_sync_preset_selection()
	_rebuild_params_ui()


func _apply_custom_passes(cname: String) -> void:
	if not _custom_presets.has(cname):
		return
	var data: Dictionary = _custom_presets[cname]
	var passes: Array = data.get("passes", [])
	for i: int in mini(_active_materials.size(), passes.size()):
		var smat: ShaderMaterial = _active_materials[i]
		var pdict: Dictionary = passes[i]
		for uname: String in pdict:
			smat.set_shader_parameter(uname, pdict[uname])


func _restore_session_base_to_active() -> void:
	for smat: ShaderMaterial in _active_materials:
		var key: String = _material_key(smat)
		if _session_base_snapshots.has(key):
			var snap: Dictionary = _session_base_snapshots[key]
			for uname: String in snap:
				smat.set_shader_parameter(uname, snap[uname])


func _material_key(smat: ShaderMaterial) -> String:
	if not smat.resource_path.is_empty():
		return smat.resource_path
	return str(smat.get_instance_id())


func _ensure_material_snapshots(smat: ShaderMaterial) -> void:
	var key: String = _material_key(smat)
	if not _session_base_snapshots.has(key):
		_session_base_snapshots[key] = _capture_snapshot(smat)
	if not smat.resource_path.is_empty():
		_ensure_disk_backup(smat)


func _ensure_disk_backup(smat: ShaderMaterial) -> void:
	var cfg: ConfigFile = ConfigFile.new()
	cfg.load(BACKUPS_PATH)
	var section: String = smat.resource_path
	if cfg.has_section(section):
		return
	var snap: Dictionary = _capture_snapshot(smat)
	for uname: String in snap:
		cfg.set_value(section, uname, snap[uname])
	cfg.save(BACKUPS_PATH)


func _find_visual_style_applier(root: Node) -> VisualStyleApplier:
	if root is VisualStyleApplier:
		return root as VisualStyleApplier
	for child: Node in root.get_children():
		var found: VisualStyleApplier = _find_visual_style_applier(child)
		if found != null:
			return found
	return null


func _capture_snapshot(smat: ShaderMaterial) -> Dictionary:
	var snap: Dictionary = {}
	if smat == null or smat.shader == null:
		return snap
	for info: Dictionary in smat.shader.get_shader_uniform_list(false):
		var uname: String = str(info.get("name", ""))
		var utype: int = int(info.get("type", TYPE_NIL))
		if uname.is_empty() or utype == TYPE_OBJECT or utype == TYPE_NIL:
			continue
		var uval: Variant = smat.get_shader_parameter(uname)
		if uval == null:
			uval = RenderingServer.shader_get_parameter_default(smat.shader.get_rid(), uname)
		if uval != null:
			snap[uname] = uval
	return snap


func _rebuild_params_ui() -> void:
	_moon_controls.sync_values()
	for child: Node in _params_box.get_children():
		child.queue_free()
	_param_rows.clear()
	_group_headers.clear()

	if _applier == null:
		_material_label.text = "VisualStyleApplier not found in scene"
		return
	if _active_materials.is_empty():
		_material_label.text = "Active: Raw PBR (no post-process ShaderMaterial)"
		return

	var names: PackedStringArray = []
	for smat: ShaderMaterial in _active_materials:
		var path_str: String = smat.resource_path.get_file() if not smat.resource_path.is_empty() else smat.resource_name
		names.append(path_str)
	_material_label.text = "Active: " + " + ".join(names)

	for mat_idx: int in _active_materials.size():
		var smat: ShaderMaterial = _active_materials[mat_idx]
		if smat.shader == null or smat == _moon_controls.sky_material:
			continue
		if _active_materials.size() > 1:
			var pass_lbl: Label = Label.new()
			var pass_title: String = smat.resource_path.get_file() if not smat.resource_path.is_empty() else ("Pass %d" % mat_idx)
			pass_lbl.text = "=== %s ===" % pass_title
			pass_lbl.add_theme_color_override(&"font_color", Color(0.65, 0.85, 1.0))
			_params_box.add_child(pass_lbl)

		var current_group: String = "General"
		var current_header: Control = null
		for info: Dictionary in smat.shader.get_shader_uniform_list(true):
			var usage: int = int(info.get("usage", 0))
			var uname: String = str(info.get("name", ""))
			if (usage & PROPERTY_USAGE_GROUP) != 0:
				current_group = uname
				current_header = _create_group_header(current_group)
				_params_box.add_child(current_header)
				_group_headers.append({"header": current_header, "group": current_group})
				continue
			var utype: int = int(info.get("type", TYPE_NIL))
			if utype == TYPE_OBJECT or utype == TYPE_NIL:
				continue
			var row: Control = _create_param_row(smat, info)
			if row != null:
				_params_box.add_child(row)
				_param_rows.append({
					"row": row,
					"header": current_header,
					"name": uname,
					"group": current_group,
				})

	_apply_filter(_filter_edit.text)


func _create_group_header(group_name: String) -> Control:
	var lbl: Label = Label.new()
	lbl.text = "▸ " + group_name
	lbl.add_theme_color_override(&"font_color", Color(1.0, 0.85, 0.42))
	lbl.add_theme_font_size_override(&"font_size", 14)
	return lbl


func _create_param_row(smat: ShaderMaterial, info: Dictionary) -> Control:
	var uname: String = str(info.get("name", ""))
	var utype: int = int(info.get("type", TYPE_NIL))
	var hint_str: String = str(info.get("hint_string", ""))
	var current_val: Variant = smat.get_shader_parameter(uname)
	if current_val == null and smat.shader != null:
		current_val = RenderingServer.shader_get_parameter_default(smat.shader.get_rid(), uname)
	if current_val == null:
		current_val = _default_for_type(utype)

	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 6)

	var name_lbl: Label = Label.new()
	name_lbl.text = uname
	name_lbl.custom_minimum_size = Vector2(165, 0)
	name_lbl.size_flags_horizontal = Control.SIZE_FILL
	name_lbl.clip_text = true
	name_lbl.tooltip_text = uname
	name_lbl.add_theme_font_size_override(&"font_size", 12)
	row.add_child(name_lbl)

	match utype:
		TYPE_BOOL:
			var cb: CheckBox = CheckBox.new()
			cb.button_pressed = bool(current_val)
			cb.toggled.connect(func(v: bool) -> void:
				smat.set_shader_parameter(uname, v)
			)
			row.add_child(cb)
		TYPE_INT:
			var range_vals: Vector3 = _parse_range(hint_str, 0.0, 16.0, 1.0)
			var slider: HSlider = HSlider.new()
			slider.min_value = range_vals.x
			slider.max_value = range_vals.y
			slider.step = maxf(1.0, range_vals.z)
			slider.value = float(int(current_val))
			slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			slider.custom_minimum_size = Vector2(110, 0)

			var spin: SpinBox = SpinBox.new()
			spin.min_value = range_vals.x
			spin.max_value = range_vals.y
			spin.step = slider.step
			spin.value = float(int(current_val))
			spin.custom_minimum_size = Vector2(74, 0)

			slider.value_changed.connect(func(v: float) -> void:
				var iv: int = int(roundf(v))
				if int(spin.value) != iv:
					spin.set_value_no_signal(float(iv))
				smat.set_shader_parameter(uname, iv)
			)
			spin.value_changed.connect(func(v: float) -> void:
				var iv: int = int(roundf(v))
				if int(slider.value) != iv:
					slider.set_value_no_signal(float(iv))
				smat.set_shader_parameter(uname, iv)
			)
			row.add_child(slider)
			row.add_child(spin)
		TYPE_FLOAT:
			var range_vals: Vector3 = _parse_range(hint_str, -10.0, 80.0, 0.01)
			var slider: HSlider = HSlider.new()
			slider.min_value = range_vals.x
			slider.max_value = range_vals.y
			slider.step = range_vals.z
			slider.value = float(current_val)
			slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			slider.custom_minimum_size = Vector2(110, 0)

			var spin: SpinBox = SpinBox.new()
			spin.min_value = range_vals.x
			spin.max_value = range_vals.y
			spin.step = range_vals.z
			spin.value = float(current_val)
			spin.custom_minimum_size = Vector2(74, 0)

			slider.value_changed.connect(func(v: float) -> void:
				if not is_equal_approx(spin.value, v):
					spin.set_value_no_signal(v)
				smat.set_shader_parameter(uname, v)
			)
			spin.value_changed.connect(func(v: float) -> void:
				if not is_equal_approx(slider.value, v):
					slider.set_value_no_signal(v)
				smat.set_shader_parameter(uname, v)
			)
			row.add_child(slider)
			row.add_child(spin)
		TYPE_COLOR:
			var picker: ColorPickerButton = ColorPickerButton.new()
			picker.color = current_val as Color if current_val is Color else Color.WHITE
			picker.custom_minimum_size = Vector2(110, 24)
			picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			picker.color_changed.connect(func(c: Color) -> void:
				smat.set_shader_parameter(uname, c)
			)
			row.add_child(picker)
		TYPE_VECTOR3:
			var vec: Vector3 = current_val as Vector3 if current_val is Vector3 else Vector3.ZERO
			for axis: int in 3:
				var spin: SpinBox = SpinBox.new()
				spin.min_value = -10.0
				spin.max_value = 10.0
				spin.step = 0.01
				spin.value = vec[axis]
				spin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				spin.value_changed.connect(func(v: float) -> void:
					var cur: Variant = smat.get_shader_parameter(uname)
					var next_v: Vector3 = cur as Vector3 if cur is Vector3 else vec
					next_v[axis] = v
					smat.set_shader_parameter(uname, next_v)
				)
				row.add_child(spin)
		_:
			row.queue_free()
			return null

	return row


func _parse_range(hint_str: String, def_min: float, def_max: float, def_step: float) -> Vector3:
	if hint_str.is_empty():
		return Vector3(def_min, def_max, def_step)
	var parts: PackedStringArray = hint_str.split(",")
	var r_min: float = float(parts[0]) if parts.size() >= 1 and parts[0].is_valid_float() else def_min
	var r_max: float = float(parts[1]) if parts.size() >= 2 and parts[1].is_valid_float() else def_max
	var r_step: float = float(parts[2]) if parts.size() >= 3 and parts[2].is_valid_float() else def_step
	if r_step <= 0.0:
		r_step = def_step
	return Vector3(r_min, r_max, r_step)


func _default_for_type(utype: int) -> Variant:
	match utype:
		TYPE_BOOL:
			return false
		TYPE_INT:
			return 0
		TYPE_FLOAT:
			return 0.0
		TYPE_COLOR:
			return Color.WHITE
		TYPE_VECTOR3:
			return Vector3.ZERO
	return null


func _apply_filter(query: String) -> void:
	var q: String = query.strip_edges().to_lower()
	var visible_headers: Dictionary = {}
	for entry: Dictionary in _param_rows:
		var row: Control = entry["row"] as Control
		var pname: String = str(entry["name"]).to_lower()
		var pgroup: String = str(entry["group"]).to_lower()
		var show_row: bool = q.is_empty() or pname.contains(q) or pgroup.contains(q)
		row.visible = show_row
		if show_row and entry["header"] != null:
			visible_headers[entry["header"]] = true
	for h_entry: Dictionary in _group_headers:
		var hdr: Control = h_entry["header"] as Control
		hdr.visible = q.is_empty() or visible_headers.has(hdr)


func _on_save_preset_button_pressed() -> void:
	var cname: String = _preset_name_edit.text.strip_edges()
	if cname.is_empty():
		_set_status("Enter a preset name first")
		return
	var base_id: String = String(_settings.visual_style_id) if _settings != null else "original"
	var passes: Array[Dictionary] = []
	for smat: ShaderMaterial in _active_materials:
		passes.append(_capture_snapshot(smat))
	_custom_presets[cname] = {
		"base_id": base_id,
		"passes": passes,
	}
	_save_custom_presets()
	_active_custom_name = cname
	_populate_presets()
	_set_status("Saved custom preset: " + cname)


func _on_delete_preset_button_pressed() -> void:
	if _active_custom_name.is_empty() or not _custom_presets.has(_active_custom_name):
		return
	var removed: String = _active_custom_name
	_custom_presets.erase(removed)
	_save_custom_presets()
	_active_custom_name = ""
	_populate_presets()
	_restore_session_base_to_active()
	_rebuild_params_ui()
	_set_status("Deleted custom preset: " + removed)


func _on_revert_button_pressed() -> void:
	if not _active_custom_name.is_empty() and _custom_presets.has(_active_custom_name):
		_apply_custom_passes(_active_custom_name)
		_rebuild_params_ui()
		_set_status("Reverted to saved preset: " + _active_custom_name)
	else:
		_restore_session_base_to_active()
		_rebuild_params_ui()
		_set_status("Reverted to preset values")


func _on_default_button_pressed() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	var has_backup: bool = (cfg.load(BACKUPS_PATH) == OK)
	for smat: ShaderMaterial in _active_materials:
		var section: String = smat.resource_path
		if has_backup and not section.is_empty() and cfg.has_section(section):
			for uname: String in cfg.get_section_keys(section):
				var val: Variant = cfg.get_value(section, uname)
				smat.set_shader_parameter(uname, val)
		elif smat.shader != null:
			for info: Dictionary in smat.shader.get_shader_uniform_list(false):
				var uname: String = str(info.get("name", ""))
				if not uname.is_empty():
					var def_val: Variant = RenderingServer.shader_get_parameter_default(smat.shader.get_rid(), uname)
					if def_val != null:
						smat.set_shader_parameter(uname, def_val)
	_rebuild_params_ui()
	_set_status("Reset to untouched original defaults")


func _on_save_button_pressed() -> void:
	var saved_paths: PackedStringArray = []
	for smat: ShaderMaterial in _active_materials:
		if smat.resource_path.is_empty():
			continue
		_ensure_disk_backup(smat)
		var err: Error = ResourceSaver.save(smat, smat.resource_path)
		if err == OK:
			saved_paths.append(smat.resource_path.get_file())
			_session_base_snapshots[_material_key(smat)] = _capture_snapshot(smat)
		else:
			_set_status("Save failed (%d): %s" % [err, smat.resource_path])
			return
	if saved_paths.is_empty():
		_set_status("Nothing to save (in-memory material)")
	else:
		_set_status("Saved to disk: " + ", ".join(saved_paths))


func _on_copy_button_pressed() -> void:
	var lines: PackedStringArray = []
	for smat: ShaderMaterial in _active_materials:
		if smat.shader == null:
			continue
		var header: String = smat.resource_path if not smat.resource_path.is_empty() else smat.resource_name
		lines.append("# " + header)
		for info: Dictionary in smat.shader.get_shader_uniform_list(false):
			var uname: String = str(info.get("name", ""))
			var utype: int = int(info.get("type", TYPE_NIL))
			if utype == TYPE_OBJECT or utype == TYPE_NIL or uname.is_empty():
				continue
			var val: Variant = smat.get_shader_parameter(uname)
			lines.append("shader_parameter/%s = %s" % [uname, var_to_str(val)])
	DisplayServer.clipboard_set("\n".join(lines))
	_set_status("Copied shader parameters to clipboard")


func _load_custom_presets() -> void:
	_custom_presets.clear()
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(CUSTOM_PRESETS_PATH) != OK:
		return
	for cname: String in cfg.get_sections():
		var base_id: String = str(cfg.get_value(cname, "base_id", "original"))
		var passes: Variant = cfg.get_value(cname, "passes", [])
		if passes is Array:
			_custom_presets[cname] = {
				"base_id": base_id,
				"passes": passes,
			}


func _save_custom_presets() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	for cname: String in _custom_presets:
		var data: Dictionary = _custom_presets[cname]
		cfg.set_value(cname, "base_id", data.get("base_id", "original"))
		cfg.set_value(cname, "passes", data.get("passes", []))
	cfg.save(CUSTOM_PRESETS_PATH)


func _set_status(msg: String) -> void:
	if _status_label != null:
		_status_label.text = msg
