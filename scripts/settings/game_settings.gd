class_name GameSettings
extends Node

## Owns user preferences: independent bus levels, frame cap, V-Sync and window mode.

signal bus_volume_changed(bus_name: StringName, volume: float)
signal frame_rate_changed(max_fps: int)
signal vsync_changed(enabled: bool)
signal fullscreen_changed(enabled: bool)
signal visual_style_changed(style_id: StringName)
signal cloud_style_changed(style: int)
signal enhanced_lighting_changed(enabled: bool)
signal secrets_changed
signal tutorial_hints_changed(enabled: bool)
signal ending_unlocked(ending_id: StringName)

enum CloudStyle { CLEAR = 0, CIRRUS = 1, CUMULUS = 2, OVERCAST = 3 }

const CONFIG_PATH: String = "user://settings.cfg"
const AUDIO_BUSES: Array[StringName] = [&"Master", &"Music", &"SFX", &"Ambience"]
const PROFILE: SettingsProfile = preload("res://resources/settings/settings_profile.tres")
const STYLE_CATALOG: VisualStyleCatalog = preload("res://resources/style_presets/visual_style_catalog.tres")

var show_tutorial_hints: bool = true
var seen_tutorial_steps: Array[StringName] = []
var unlocked_endings: Array[StringName] = []
var bus_volumes: Dictionary[StringName, float] = {}
var frame_rate: int = 0
var vsync_enabled: bool = true
var fullscreen_enabled: bool = false
var visual_style_id: StringName = &"original"
var cloud_style: int = CloudStyle.OVERCAST
var enhanced_lighting: bool = false
var secrets_enabled: bool = true
var secret_event_chances: Dictionary[StringName, float] = {}
var _initialized: bool = false


func _ready() -> void:
	_ensure_audio_buses()
	_load_settings()
	for bus_name: StringName in AUDIO_BUSES:
		_apply_bus_volume(bus_name)
	Engine.max_fps = frame_rate
	_apply_vsync()
	_apply_window_mode()
	_initialized = true


func _exit_tree() -> void:
	if _initialized:
		save_settings()


func get_frame_rate_options() -> Array[int]: return PROFILE.frame_rate_options
func get_bus_volume(bus_name: StringName) -> float: return float(bus_volumes.get(bus_name, _default_volume(bus_name)))
func get_visual_style_presets() -> Array[VisualStylePreset]: return STYLE_CATALOG.presets
func get_visual_style_preset(style_id: StringName = &"") -> VisualStylePreset: return STYLE_CATALOG.get_preset(visual_style_id if style_id == &"" else style_id)
func get_active_visual_style_preset() -> VisualStylePreset: return STYLE_CATALOG.get_preset(visual_style_id)
func get_active_visual_style_index() -> int: return STYLE_CATALOG.get_index_by_id(visual_style_id)
func reset_visual_style() -> void: set_visual_style(PROFILE.default_visual_style)
func is_secrets_enabled() -> bool: return secrets_enabled
func get_secret_chance(event_id: StringName) -> float: return float(secret_event_chances.get(event_id, 0.0))
func get_secret_event_definitions() -> Array[Dictionary]: return PROFILE.secret_events


func set_bus_volume(bus_name: StringName, volume: float) -> void:
	var clamped: float = clampf(volume, 0.0, 1.0)
	if is_equal_approx(get_bus_volume(bus_name), clamped):
		return
	bus_volumes[bus_name] = clamped
	_apply_bus_volume(bus_name)
	bus_volume_changed.emit(bus_name, clamped)


func set_frame_rate(max_fps: int) -> void:
	if frame_rate == max_fps:
		return
	frame_rate = max_fps
	Engine.max_fps = frame_rate
	frame_rate_changed.emit(frame_rate)


func set_vsync(enabled: bool) -> void:
	if vsync_enabled == enabled:
		return
	vsync_enabled = enabled
	_apply_vsync()
	vsync_changed.emit(vsync_enabled)


func set_fullscreen(enabled: bool) -> void:
	if fullscreen_enabled == enabled:
		return
	fullscreen_enabled = enabled
	_apply_window_mode()
	fullscreen_changed.emit(fullscreen_enabled)


func set_visual_style(style_id: StringName) -> void:
	var resolved: VisualStylePreset = STYLE_CATALOG.get_preset(style_id)
	var target_id: StringName = resolved.id if resolved != null else &"original"
	if visual_style_id == target_id:
		return
	visual_style_id = target_id
	visual_style_changed.emit(visual_style_id)


func set_cloud_style(style: int) -> void:
	var resolved: int = _resolve_cloud_style(style)
	if cloud_style == resolved:
		return
	cloud_style = resolved
	cloud_style_changed.emit(cloud_style)


func set_enhanced_lighting(enabled: bool) -> void:
	if enhanced_lighting == enabled:
		return
	enhanced_lighting = enabled
	enhanced_lighting_changed.emit(enhanced_lighting)


func cycle_visual_style(step: int) -> VisualStylePreset:
	var presets: Array[VisualStylePreset] = STYLE_CATALOG.presets
	if presets.is_empty():
		return null
	var next_preset: VisualStylePreset = presets[posmod(STYLE_CATALOG.get_index_by_id(visual_style_id) + step, presets.size())]
	if next_preset != null:
		set_visual_style(next_preset.id)
	return next_preset


func set_show_tutorial_hints(enabled: bool) -> void:
	if show_tutorial_hints == enabled:
		return
	show_tutorial_hints = enabled
	save_settings()
	tutorial_hints_changed.emit(enabled)


func mark_tutorial_step_seen(step: StringName) -> void:
	if not seen_tutorial_steps.has(step):
		seen_tutorial_steps.append(step)
		save_settings()


func mark_ending_unlocked(ending_id: StringName) -> void:
	if ending_id == &"" or unlocked_endings.has(ending_id):
		return
	unlocked_endings.append(ending_id)
	save_settings()
	ending_unlocked.emit(ending_id)


func is_ending_unlocked(ending_id: StringName) -> bool:
	return unlocked_endings.has(ending_id)


func set_secrets_enabled(enabled: bool) -> void:
	if secrets_enabled == enabled:
		return
	secrets_enabled = enabled
	secrets_changed.emit()


func set_secret_chance(event_id: StringName, chance: float) -> void:
	var clamped: float = clampf(chance, 0.0, 1.0)
	if is_equal_approx(get_secret_chance(event_id), clamped):
		return
	secret_event_chances[event_id] = clamped
	secrets_changed.emit()


func roll_secret_item_ids() -> Array[StringName]:
	var rolled: Array[StringName] = []
	if not secrets_enabled:
		return rolled
	for def: Dictionary in PROFILE.secret_events:
		var items: Array = def["items"] as Array
		if not items.is_empty() and randf() < get_secret_chance(def["id"] as StringName):
			rolled.append(items[randi() % items.size()] as StringName)
	return rolled


func save_settings() -> void:
	var config := ConfigFile.new()
	for bus_name: StringName in AUDIO_BUSES:
		config.set_value("audio", String(bus_name), get_bus_volume(bus_name))
	config.set_value("video", "frame_rate", frame_rate)
	config.set_value("video", "vsync", vsync_enabled)
	config.set_value("video", "fullscreen", fullscreen_enabled)
	config.set_value("video", "visual_style", String(visual_style_id))
	config.set_value("video", "cloud_style", cloud_style)
	config.set_value("video", "enhanced_lighting", enhanced_lighting)
	config.set_value("tutorial", "show_hints", show_tutorial_hints)
	config.set_value("tutorial", "seen_steps", seen_tutorial_steps)
	config.set_value("endings", "unlocked", unlocked_endings)
	config.set_value("secrets", "enabled", secrets_enabled)
	for def: Dictionary in PROFILE.secret_events:
		var ev_id: StringName = def["id"] as StringName
		config.set_value("secrets", String(ev_id), get_secret_chance(ev_id))
	var err: Error = config.save(CONFIG_PATH)
	if err != OK:
		push_warning("Could not save settings to %s (error %d)." % [CONFIG_PATH, err])


func _load_settings() -> void:
	frame_rate = PROFILE.default_frame_rate
	vsync_enabled = PROFILE.default_vsync
	fullscreen_enabled = PROFILE.default_fullscreen
	visual_style_id = PROFILE.default_visual_style
	cloud_style = CloudStyle.OVERCAST
	enhanced_lighting = PROFILE.default_enhanced_lighting
	secrets_enabled = true
	for bus_name: StringName in AUDIO_BUSES:
		bus_volumes[bus_name] = _default_volume(bus_name)
	for def: Dictionary in PROFILE.secret_events:
		secret_event_chances[def["id"] as StringName] = float(def["default_chance"])

	var config := ConfigFile.new()
	if config.load(CONFIG_PATH) != OK:
		return
	show_tutorial_hints = bool(config.get_value("tutorial", "show_hints", true))
	var stored_steps: Variant = config.get_value("tutorial", "seen_steps", [])
	if stored_steps is Array:
		for step: Variant in stored_steps:
			if step is StringName or step is String:
				var id: StringName = StringName(step)
				if id != &"" and not seen_tutorial_steps.has(id):
					seen_tutorial_steps.append(id)
	var stored_endings: Variant = config.get_value("endings", "unlocked", [])
	if stored_endings is Array:
		for entry: Variant in stored_endings:
			if entry is StringName or entry is String:
				var eid: StringName = StringName(entry)
				if eid != &"" and not unlocked_endings.has(eid):
					unlocked_endings.append(eid)
	for bus_name: StringName in AUDIO_BUSES:
		bus_volumes[bus_name] = clampf(float(config.get_value("audio", String(bus_name), _default_volume(bus_name))), 0.0, 1.0)
	var stored_rate: int = int(config.get_value("video", "frame_rate", PROFILE.default_frame_rate))
	frame_rate = stored_rate if PROFILE.frame_rate_options.has(stored_rate) else PROFILE.default_frame_rate
	vsync_enabled = bool(config.get_value("video", "vsync", PROFILE.default_vsync))
	fullscreen_enabled = bool(config.get_value("video", "fullscreen", PROFILE.default_fullscreen))
	var resolved_style: VisualStylePreset = STYLE_CATALOG.get_preset(StringName(String(config.get_value("video", "visual_style", String(PROFILE.default_visual_style)))))
	visual_style_id = resolved_style.id if resolved_style != null else PROFILE.default_visual_style
	cloud_style = _resolve_cloud_style(config.get_value("video", "cloud_style", CloudStyle.OVERCAST))
	enhanced_lighting = bool(config.get_value("video", "enhanced_lighting", PROFILE.default_enhanced_lighting))
	secrets_enabled = bool(config.get_value("secrets", "enabled", true))
	for def: Dictionary in PROFILE.secret_events:
		var ev_id: StringName = def["id"] as StringName
		secret_event_chances[ev_id] = clampf(float(config.get_value("secrets", String(ev_id), float(def["default_chance"]))), 0.0, 1.0)


func _resolve_cloud_style(value: Variant) -> int:
	return value if (value is int and value >= CloudStyle.CLEAR and value <= CloudStyle.OVERCAST) else CloudStyle.OVERCAST


func _ensure_audio_buses() -> void:
	for bus_name: StringName in AUDIO_BUSES:
		if AudioServer.get_bus_index(String(bus_name)) >= 0:
			continue
		var index: int = AudioServer.bus_count
		AudioServer.add_bus(index)
		AudioServer.set_bus_name(index, String(bus_name))
		AudioServer.set_bus_send(index, &"Master")


func _apply_bus_volume(bus_name: StringName) -> void:
	var index: int = AudioServer.get_bus_index(String(bus_name))
	if index < 0:
		return
	var volume: float = clampf(get_bus_volume(bus_name), 0.0, 1.0)
	AudioServer.set_bus_mute(index, volume <= 0.001)
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(volume, 0.001)))


func _apply_vsync() -> void:
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync_enabled else DisplayServer.VSYNC_DISABLED)


func _apply_window_mode() -> void:
	if DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen_enabled else DisplayServer.WINDOW_MODE_WINDOWED)


func _default_volume(bus_name: StringName) -> float:
	match bus_name:
		&"Music": return PROFILE.music_volume
		&"SFX": return PROFILE.effects_volume
		&"Ambience": return PROFILE.ambience_volume
		_: return PROFILE.master_volume
