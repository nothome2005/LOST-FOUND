extends SceneTree

const WORLD_PATH: String = "res://scenes/world/main.tscn"
const DAY_SKY: Sky = preload("res://resources/world/morning_sky.tres")
const NIGHT_ENVIRONMENT: Environment = preload("res://resources/world/cyanotype_airfield_environment.tres")

var _failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


## Drives the actual graphics control while a gameplay scene is loaded.
func _run() -> void:
	var settings: GameSettings = root.get_node("Settings") as GameSettings
	var previous_style: StringName = settings.visual_style_id
	settings.reset_visual_style()
	if change_scene_to_file(WORLD_PATH) != OK:
		printerr("FAIL: Could not load gameplay")
		quit(1)
		return
	await scene_changed
	var blender: EnvironmentBlender = current_scene.get_node("Hangar/WorldEnvironment") as EnvironmentBlender
	var menu: Control = current_scene.get_node("HUD").get_node("%SettingsMenu") as Control
	var clouds: OptionButton = menu.get_node_or_null("%CloudStyleOption") as OptionButton
	if clouds == null or clouds.item_count != 4:
		printerr("FAIL: Graphics must offer clear, cirrus, cumulus, and overcast skies")
		settings.set_visual_style(previous_style)
		quit(1)
		return
	var previous_clouds: int = clouds.selected
	_select(clouds, 0)
	_check(blender.environment.sky == DAY_SKY, "Clear uses the original sky resource")
	var covers: Array[Texture2D] = []
	for index: int in range(1, clouds.item_count):
		_select(clouds, index)
		var material: ProceduralSkyMaterial = blender.environment.sky.sky_material as ProceduralSkyMaterial
		var cover: Texture2D = material.sky_cover
		_check(cover != null and not covers.has(cover), "%s has its own cloud cover" % clouds.get_item_text(index))
		covers.append(cover)
	_check((DAY_SKY.sky_material as ProceduralSkyMaterial).sky_cover == null, "Shared clear sky remains cloudless")
	await create_timer(0.75).timeout
	var config: ConfigFile = ConfigFile.new()
	_check(config.load(GameSettings.CONFIG_PATH) == OK and config.get_value("video", "cloud_style", -1) == 3,
			"Graphics menu saves the selected sky")
	var reloaded: GameSettings = GameSettings.new()
	reloaded.call("_load_settings")
	_check(reloaded.cloud_style == GameSettings.CloudStyle.OVERCAST, "A new settings instance restores the saved selection")
	reloaded.free()

	settings.set_visual_style(&"aviation_cyanotype")
	var night: ShaderMaterial = blender.environment.sky.sky_material as ShaderMaterial
	var night_base: ShaderMaterial = NIGHT_ENVIRONMENT.sky.sky_material as ShaderMaterial
	_check(night != null and night != night_base and night.get_shader_parameter(&"cloud_cover") == covers[2]
			and night.get_shader_parameter(&"clouds_enabled") == true,
			"Cyanotype's moon shader also receives the selected cloud cover")
	_check(night.get_shader_parameter(&"moon_full") == night_base.get_shader_parameter(&"moon_full"),
			"Night clouds retain the authored moon texture")
	_select(clouds, 0)
	_check(blender.environment.sky == NIGHT_ENVIRONMENT.sky, "Clear restores the original night sky")
	_select(clouds, previous_clouds)
	settings.set_visual_style(previous_style)
	settings.save_settings()
	unload_current_scene()
	await process_frame
	quit(0 if _failures == 0 else 1)


## Simulates the signal emitted when a player selects an option from the popup.
func _select(control: OptionButton, index: int) -> void:
	control.select(index)
	control.item_selected.emit(index)


## Collects failures so the test can restore the player's settings before exiting.
func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: ", message)
	else:
		_failures += 1
		printerr("FAIL: ", message)
