extends Node

## Headless checks for the settings page, audio buses and saved preferences.

const MAIN_SCENE: PackedScene = preload("res://scenes/world/main.tscn")
const PLAYER_SCENE: PackedScene = preload("res://scenes/player/player.tscn")
const AMBIENCE_SCENE: PackedScene = preload("res://scenes/world/outdoor_ambience.tscn")

var _failures: int = 0
var _initial_volumes: Dictionary[StringName, float] = {}
var _initial_frame_rate: int = 0
var _initial_vsync: bool = true
var _initial_fullscreen: bool = false


func _ready() -> void:
	_remember_current_settings()
	_check_audio_buses()
	_check_scene_bus_assignments()
	await _check_settings_page()
	_restore_current_settings()
	print("SETTINGS MENU RESULT: %s" % ("PASS" if _failures == 0 else "FAIL (%d)" % _failures))
	get_tree().quit(0 if _failures == 0 else 1)


func _check(condition: bool, message: String) -> void:
	if condition:
		print("OK   ", message)
	else:
		_failures += 1
		push_error("FAIL " + message)


func _remember_current_settings() -> void:
	for bus_name: StringName in GameSettings.AUDIO_BUSES:
		_initial_volumes[bus_name] = Settings.get_bus_volume(bus_name)
	_initial_frame_rate = Settings.frame_rate
	_initial_vsync = Settings.vsync_enabled
	_initial_fullscreen = Settings.fullscreen_enabled


func _check_audio_buses() -> void:
	for bus_name: StringName in GameSettings.AUDIO_BUSES:
		_check(AudioServer.get_bus_index(String(bus_name)) >= 0, "audio bus exists: %s" % bus_name)
	_check(AudioServer.get_bus_index("SFX") != AudioServer.get_bus_index("Ambience"),
			"effects and ambience are separate buses")


func _check_scene_bus_assignments() -> void:
	var player: Node = PLAYER_SCENE.instantiate()
	_check((player.get_node("Footsteps/SoftSteps") as AudioStreamPlayer3D).bus == &"SFX",
			"footsteps play through the SFX bus")
	_check((player.get_node("%InspectionAudio") as AudioStreamPlayer).bus == &"SFX",
			"inspection swishes play through the SFX bus")
	player.free()

	var ambience: AudioStreamPlayer = AMBIENCE_SCENE.instantiate()
	_check(ambience.bus == &"Ambience", "outdoor ambience plays through the Ambience bus")
	ambience.free()


func _check_settings_page() -> void:
	var world: Node3D = MAIN_SCENE.instantiate()
	add_child(world)
	await get_tree().process_frame
	world.call("set_paused", true)
	var hud: CanvasLayer = world.get_node("HUD")
	var pause_page: VBoxContainer = hud.get_node("%PausePage")
	var settings_button: Button = hud.get_node("%SettingsButton")
	var menu: SettingsMenu = hud.get_node("%SettingsMenu")
	_check(pause_page.visible and not menu.visible, "pause menu starts on its primary page")
	_check(world.get_node("AircraftRumble").bus == &"Ambience", "aircraft rumble uses the Ambience bus")
	_check(world.get_node("LandingThud").bus == &"SFX", "landing thud uses the SFX bus")

	settings_button.pressed.emit()
	_check(menu.visible and not pause_page.visible, "settings button swaps the pause page")
	var tabs: TabContainer = menu.get_node("%Tabs")
	_check(tabs.get_tab_title(0) == "ЗВУК" and tabs.get_tab_title(1) == "ГРАФИКА",
			"settings page exposes audio and graphics tabs")

	var master_slider: HSlider = menu.get_node("%MasterSlider")
	var master_value: Label = menu.get_node("%MasterValue")
	master_slider.value = 0.35
	_check(is_equal_approx(Settings.get_bus_volume(&"Master"), 0.35),
			"master slider updates the Master bus")
	_check(master_value.text == "35%", "master slider refreshes its percentage")
	var master_index: int = AudioServer.get_bus_index("Master")
	_check(is_equal_approx(AudioServer.get_bus_volume_db(master_index), linear_to_db(0.35)),
			"master volume reaches AudioServer")

	var effects_slider: HSlider = menu.get_node("%EffectsSlider")
	effects_slider.value = 0.0
	_check(AudioServer.is_bus_mute(AudioServer.get_bus_index("SFX")),
			"zero effects volume mutes the SFX bus")
	var ambience_slider: HSlider = menu.get_node("%AmbienceSlider")
	ambience_slider.value = 0.55
	_check(is_equal_approx(Settings.get_bus_volume(&"Ambience"), 0.55),
			"ambience slider is independent from effects")

	var frame_option: OptionButton = menu.get_node("%FrameRateOption")
	var sixty_index: int = _find_frame_rate_index(frame_option, 60)
	_check(sixty_index >= 0, "frame-rate list offers 60 FPS")
	frame_option.select(sixty_index)
	frame_option.item_selected.emit(sixty_index)
	_check(Settings.frame_rate == 60 and Engine.max_fps == 60, "frame-rate choice reaches Engine.max_fps")
	var unlimited_index: int = _find_frame_rate_index(frame_option, 0)
	_check(unlimited_index >= 0 and frame_option.get_item_text(unlimited_index) == "Не ограничено",
			"frame-rate list offers an unlimited mode")

	var vsync_check: CheckButton = menu.get_node("%VSyncCheck")
	vsync_check.button_pressed = not Settings.vsync_enabled
	_check(Settings.vsync_enabled == vsync_check.button_pressed, "V-Sync toggle updates the preference")
	var fullscreen_check: CheckButton = menu.get_node("%FullscreenCheck")
	fullscreen_check.button_pressed = not Settings.fullscreen_enabled
	_check(Settings.fullscreen_enabled == fullscreen_check.button_pressed,
			"fullscreen toggle updates the preference")

	settings_button.pressed.emit()
	var pause_event: InputEventAction = InputEventAction.new()
	pause_event.action = &"pause"
	pause_event.pressed = true
	world.call("_unhandled_input", pause_event)
	_check(not menu.visible and pause_page.visible and get_tree().paused,
			"ESC returns to the pause page without resuming the game")

	settings_button.pressed.emit()
	var close_button: Button = menu.get_node("%CloseButton")
	close_button.pressed.emit()
	_check(not menu.visible and pause_page.visible, "back button returns to the pause page")
	_check(FileAccess.file_exists(GameSettings.CONFIG_PATH), "settings are saved to user://")

	var config: ConfigFile = ConfigFile.new()
	_check(config.load(GameSettings.CONFIG_PATH) == OK, "saved settings can be read back")
	if config.load(GameSettings.CONFIG_PATH) == OK:
		_check(is_equal_approx(float(config.get_value("audio", "Ambience", -1.0)), 0.55),
				"saved file keeps the ambience level")
		_check(int(config.get_value("video", "frame_rate", -1)) == 60,
				"saved file keeps the frame-rate choice")

	world.call("set_paused", false)
	world.queue_free()
	await get_tree().process_frame


func _find_frame_rate_index(option: OptionButton, max_fps: int) -> int:
	for index: int in range(option.item_count):
		if int(option.get_item_metadata(index)) == max_fps:
			return index
	return -1


func _restore_current_settings() -> void:
	for bus_name: StringName in _initial_volumes:
		Settings.set_bus_volume(bus_name, _initial_volumes[bus_name])
	Settings.set_frame_rate(_initial_frame_rate)
	Settings.set_vsync(_initial_vsync)
	Settings.set_fullscreen(_initial_fullscreen)
	Settings.save_settings()
