class_name GameSettings
extends Node

## Owns user preferences: independent bus levels, frame cap, V-Sync and window mode.
## Preferences are applied immediately and stored in user://settings.cfg.

signal bus_volume_changed(bus_name: StringName, volume: float)
signal frame_rate_changed(max_fps: int)
signal vsync_changed(enabled: bool)
signal fullscreen_changed(enabled: bool)
signal visual_style_changed(style_id: StringName)
## Emitted when the player selects a different sky in Graphics.
signal cloud_style_changed(style: int)
signal secrets_changed
## Updates automatic cards and markers in the current shift.
signal tutorial_hints_changed(enabled: bool)

## Whether gameplay may show automatic tutorial cards and markers.
var show_tutorial_hints: bool = true
## Stable field-manual IDs discovered in the local profile.
var seen_tutorial_steps: Array[StringName] = []

## Stable option IDs used by the Graphics menu and settings.cfg.
enum CloudStyle { CLEAR = 0, CIRRUS = 1, CUMULUS = 2, OVERCAST = 3 }

const CONFIG_PATH: String = "user://settings.cfg"
const AUDIO_BUSES: Array[StringName] = [&"Master", &"Music", &"SFX", &"Ambience"]
const PROFILE: SettingsProfile = preload("res://resources/settings/settings_profile.tres")
const STYLE_CATALOG: VisualStyleCatalog = preload("res://resources/style_presets/visual_style_catalog.tres")

const SECRET_EVENT_DEFS: Array[Dictionary] = [
	{
		"id": &"black_mesa",
		"title": "Black Mesa Transit (Half-Life / Portal)",
		"default_chance": 0.15,
		"items": [&"crowbar", &"companion_cube", &"portal_device"],
	},
	{
		"id": &"wasteland_courier",
		"title": "Vault-Tec Parcel (Fallout)",
		"default_chance": 0.15,
		"items": [&"pip_wrist", &"nuka_flask"],
	},
	{
		"id": &"zone_artifact",
		"title": "Zone Contraband (S.T.A.L.K.E.R.)",
		"default_chance": 0.15,
		"items": [&"anomaly_detector", &"stalker_bolt"],
	},
	{
		"id": &"retro_arcade",
		"title": "Pocket & 8-Bit (Pokemon / Dendy)",
		"default_chance": 0.18,
		"items": [&"pocket_ball", &"retro_cartridge"],
	},
	{
		"id": &"secret_directive",
		"title": "Classified SB Directives",
		"default_chance": 0.25,
		"items": [],
	},
]

## Linear levels keyed by audio bus name.
var bus_volumes: Dictionary[StringName, float] = {}
## Current frame cap; 0 means unlimited.
var frame_rate: int = 0
## Whether the renderer waits for the monitor refresh.
var vsync_enabled: bool = true
## Whether the main window occupies the whole screen.
var fullscreen_enabled: bool = false
## Active post-processing visual style preset ID.
var visual_style_id: StringName = &"original"
## Selected look for the airfield sky.
var cloud_style: int = CloudStyle.CLEAR
## Master toggle for Easter-egg secret events during shifts.
var secrets_enabled: bool = true
## Per-event spawn probability (0.0 .. 1.0).
var secret_event_chances: Dictionary[StringName, float] = {}

var _initialized: bool = false


func _ready() -> void:
	_ensure_audio_buses()
	_load_settings()
	_apply_audio()
	_apply_display()
	_initialized = true


func _exit_tree() -> void:
	if _initialized:
		save_settings()


## Frame caps offered in the menu; 0 stands for unlimited.
func get_frame_rate_options() -> Array[int]:
	return PROFILE.frame_rate_options


func get_bus_volume(bus_name: StringName) -> float:
	return float(bus_volumes.get(bus_name, _default_volume(bus_name)))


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


## Returns all selectable visual style presets in catalog order.
func get_visual_style_presets() -> Array[VisualStylePreset]:
	return STYLE_CATALOG.presets


## Returns the VisualStylePreset matching the given ID (or the active preset when empty).
func get_visual_style_preset(style_id: StringName = &"") -> VisualStylePreset:
	var lookup: StringName = visual_style_id if style_id == &"" else style_id
	return STYLE_CATALOG.get_preset(lookup)


## Returns the active VisualStylePreset resource.
func get_active_visual_style_preset() -> VisualStylePreset:
	return STYLE_CATALOG.get_preset(visual_style_id)


## Returns the 0-based index of the active visual style preset.
func get_active_visual_style_index() -> int:
	return STYLE_CATALOG.get_index_by_id(visual_style_id)


## Switches to the given visual style preset ID and notifies listeners.
func set_visual_style(style_id: StringName) -> void:
	var resolved: VisualStylePreset = STYLE_CATALOG.get_preset(style_id)
	var target_id: StringName = resolved.id if resolved != null else &"original"
	if visual_style_id == target_id:
		return
	visual_style_id = target_id
	visual_style_changed.emit(visual_style_id)


## Applies a sky option by its stable ID.
func set_cloud_style(style: int) -> void:
	var resolved: int = _resolve_cloud_style(style)
	if cloud_style == resolved:
		return
	cloud_style = resolved
	cloud_style_changed.emit(cloud_style)


## Advances the active visual style preset by step (wraps around) and returns it.
func cycle_visual_style(step: int) -> VisualStylePreset:
	var presets: Array[VisualStylePreset] = STYLE_CATALOG.presets
	if presets.is_empty():
		return null
	var count: int = presets.size()
	var current: int = STYLE_CATALOG.get_index_by_id(visual_style_id)
	var next_index: int = posmod(current + step, count)
	var next_preset: VisualStylePreset = presets[next_index]
	if next_preset != null:
		set_visual_style(next_preset.id)
	return next_preset


## Restores the untouched default visual style immediately.
func reset_visual_style() -> void:
	set_visual_style(PROFILE.default_visual_style)


## Applies and persists the tutorial preference immediately.
func set_show_tutorial_hints(enabled: bool) -> void:
	if show_tutorial_hints == enabled:
		return
	show_tutorial_hints = enabled
	save_settings()
	tutorial_hints_changed.emit(enabled)


## Unlocks a page once and persists its ID immediately.
func mark_tutorial_step_seen(step: StringName) -> void:
	if seen_tutorial_steps.has(step):
		return
	seen_tutorial_steps.append(step)
	save_settings()


## Writes the current values so the next launch restores them.
func save_settings() -> void:
	var config: ConfigFile = ConfigFile.new()
	for bus_name: StringName in AUDIO_BUSES:
		config.set_value("audio", String(bus_name), get_bus_volume(bus_name))
	config.set_value("video", "frame_rate", frame_rate)
	config.set_value("video", "vsync", vsync_enabled)
	config.set_value("video", "fullscreen", fullscreen_enabled)
	config.set_value("video", "visual_style", String(visual_style_id))
	config.set_value("video", "cloud_style", cloud_style)
	config.set_value("tutorial", "show_hints", show_tutorial_hints)
	config.set_value("tutorial", "seen_steps", seen_tutorial_steps)
	config.set_value("secrets", "enabled", secrets_enabled)
	for def: Dictionary in SECRET_EVENT_DEFS:
		var ev_id: StringName = def["id"] as StringName
		config.set_value("secrets", String(ev_id), get_secret_chance(ev_id))
	var error: Error = config.save(CONFIG_PATH)
	if error != OK:
		push_warning("Could not save settings to %s (error %d)." % [CONFIG_PATH, error])


func _load_settings() -> void:
	frame_rate = PROFILE.default_frame_rate
	vsync_enabled = PROFILE.default_vsync
	fullscreen_enabled = PROFILE.default_fullscreen
	visual_style_id = PROFILE.default_visual_style
	cloud_style = CloudStyle.CLEAR
	for bus_name: StringName in AUDIO_BUSES:
		bus_volumes[bus_name] = _default_volume(bus_name)
	secrets_enabled = true
	for def: Dictionary in SECRET_EVENT_DEFS:
		secret_event_chances[def["id"] as StringName] = float(def["default_chance"])

	var config: ConfigFile = ConfigFile.new()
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
	for bus_name: StringName in AUDIO_BUSES:
		var fallback: float = _default_volume(bus_name)
		var stored: float = float(config.get_value("audio", String(bus_name), fallback))
		bus_volumes[bus_name] = clampf(stored, 0.0, 1.0)
	var stored_rate: int = int(config.get_value("video", "frame_rate", PROFILE.default_frame_rate))
	frame_rate = stored_rate if PROFILE.frame_rate_options.has(stored_rate) else PROFILE.default_frame_rate
	vsync_enabled = bool(config.get_value("video", "vsync", PROFILE.default_vsync))
	fullscreen_enabled = bool(config.get_value("video", "fullscreen", PROFILE.default_fullscreen))
	var stored_style: StringName = StringName(String(config.get_value("video", "visual_style", String(PROFILE.default_visual_style))))
	var resolved_style: VisualStylePreset = STYLE_CATALOG.get_preset(stored_style)
	visual_style_id = resolved_style.id if resolved_style != null else PROFILE.default_visual_style
	cloud_style = _resolve_cloud_style(config.get_value("video", "cloud_style", CloudStyle.CLEAR))
	secrets_enabled = bool(config.get_value("secrets", "enabled", true))
	for def: Dictionary in SECRET_EVENT_DEFS:
		var ev_id: StringName = def["id"] as StringName
		var fallback_ch: float = float(def["default_chance"])
		secret_event_chances[ev_id] = clampf(float(config.get_value("secrets", String(ev_id), fallback_ch)), 0.0, 1.0)


## Treats missing, malformed, and unknown IDs like a fresh install.
func _resolve_cloud_style(value: Variant) -> int:
	if value is int and value >= CloudStyle.CLEAR and value <= CloudStyle.OVERCAST:
		return value
	return CloudStyle.CLEAR


func is_secrets_enabled() -> bool:
	return secrets_enabled


func set_secrets_enabled(enabled: bool) -> void:
	if secrets_enabled == enabled:
		return
	secrets_enabled = enabled
	secrets_changed.emit()


func get_secret_chance(event_id: StringName) -> float:
	return float(secret_event_chances.get(event_id, 0.0))


func set_secret_chance(event_id: StringName, chance: float) -> void:
	var clamped: float = clampf(chance, 0.0, 1.0)
	if is_equal_approx(get_secret_chance(event_id), clamped):
		return
	secret_event_chances[event_id] = clamped
	secrets_changed.emit()


func get_secret_event_definitions() -> Array[Dictionary]:
	return SECRET_EVENT_DEFS


## Rolls configured secret events and returns any triggered Easter-egg item IDs.
func roll_secret_item_ids() -> Array[StringName]:
	var rolled: Array[StringName] = []
	if not secrets_enabled:
		return rolled
	for def: Dictionary in SECRET_EVENT_DEFS:
		var items: Array = def["items"] as Array
		if items.is_empty():
			continue
		var ev_id: StringName = def["id"] as StringName
		if randf() < get_secret_chance(ev_id):
			rolled.append(items[randi() % items.size()] as StringName)
	return rolled


func _ensure_audio_buses() -> void:
	for bus_name: StringName in AUDIO_BUSES:
		if AudioServer.get_bus_index(String(bus_name)) >= 0:
			continue
		var index: int = AudioServer.bus_count
		AudioServer.add_bus(index)
		AudioServer.set_bus_name(index, String(bus_name))
		AudioServer.set_bus_send(index, &"Master")


func _apply_audio() -> void:
	for bus_name: StringName in AUDIO_BUSES:
		_apply_bus_volume(bus_name)


func _apply_bus_volume(bus_name: StringName) -> void:
	var index: int = AudioServer.get_bus_index(String(bus_name))
	if index < 0:
		return
	var volume: float = clampf(get_bus_volume(bus_name), 0.0, 1.0)
	AudioServer.set_bus_mute(index, volume <= 0.001)
	AudioServer.set_bus_volume_db(index, linear_to_db(maxf(volume, 0.001)))


func _apply_display() -> void:
	Engine.max_fps = frame_rate
	_apply_vsync()
	_apply_window_mode()


func _apply_vsync() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var mode: DisplayServer.VSyncMode = DisplayServer.VSYNC_ENABLED if vsync_enabled else DisplayServer.VSYNC_DISABLED
	DisplayServer.window_set_vsync_mode(mode)


func _apply_window_mode() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var mode: DisplayServer.WindowMode = DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen_enabled else DisplayServer.WINDOW_MODE_WINDOWED
	DisplayServer.window_set_mode(mode)


func _default_volume(bus_name: StringName) -> float:
	match bus_name:
		&"Music":
			return PROFILE.music_volume
		&"SFX":
			return PROFILE.effects_volume
		&"Ambience":
			return PROFILE.ambience_volume
		_:
			return PROFILE.master_volume
