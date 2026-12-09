extends SceneTree

const CYANOTYPE: StringName = &"aviation_cyanotype"
const YARD_POSITION: Vector3 = Vector3(14.5, 0.05, 10.5)
const HANGAR_POSITION: Vector3 = Vector3(0.0, 0.05, 4.5)

var _failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


## Checks the active world sky and directional light across style changes and zone crossings.
func _run() -> void:
	var settings: GameSettings = root.get_node("Settings") as GameSettings
	settings.reset_visual_style()
	if change_scene_to_file("res://scenes/world/main.tscn") != OK:
		printerr("FAIL: Could not load the gameplay scene")
		quit(1)
		return
	await scene_changed
	await physics_frame

	var player: CharacterBody3D = current_scene.get_node("%Player") as CharacterBody3D
	var blender: EnvironmentBlender = current_scene.get_node("Hangar/WorldEnvironment") as EnvironmentBlender
	if blender == null:
		printerr("FAIL: Could not find the gameplay WorldEnvironment")
		quit(1)
		return
	await _move_player(player, blender, YARD_POSITION)
	var day_sky: Sky = blender.environment.sky
	var day_ambient: float = blender.environment.ambient_light_energy
	var sun: DirectionalLight3D = blender.sun_light
	_check(sun.is_visible_in_tree(), "The daytime sun is active in Original")
	_check(not blender.environment.volumetric_fog_enabled, "Original renders the yard without volumetric fog")
	var day_rays: Node3D = current_scene.find_child("SunWindowRays", true, false) as Node3D
	_check(day_rays != null and day_rays.is_visible_in_tree(), "Original shows the sun shafts")

	settings.set_visual_style(CYANOTYPE)
	var night_sky: Sky = blender.environment.sky
	var night_ambient: float = blender.environment.ambient_light_energy
	var night_yard_fog: float = blender.environment.fog_density
	_check(night_sky != null and night_sky != day_sky, "Cyanotype supplies its own airfield sky")
	_check(not sun.is_visible_in_tree(), "The daytime sun is disabled in Cyanotype")
	var moon_rays: Node3D = current_scene.find_child("MoonWindowRays", true, false) as Node3D
	_check(moon_rays != null and moon_rays.is_visible_in_tree(), "Cyanotype shows its moon shafts")
	_check(day_rays == null or not day_rays.is_visible_in_tree(), "Cyanotype hides the sun shafts")
	_check(not blender.environment.volumetric_fog_enabled, "Cyanotype renders the yard without volumetric fog")
	_check(night_ambient < day_ambient, "The yard uses lower ambient light at night")

	await _move_player(player, blender, HANGAR_POSITION)
	_check(blender.environment.sky == night_sky, "The night sky is still visible from inside")
	_check(not blender.environment.volumetric_fog_enabled, "Entering the hangar leaves volumetric fog disabled")
	_check(not blender.interior_environment.volumetric_fog_enabled, "The authored interior has no volumetric fog")
	_check(blender.environment.fog_enabled and blender.environment.fog_density > night_yard_fog
			and is_equal_approx(blender.environment.fog_density, blender.interior_environment.fog_density),
			"Entering the hangar brings in its authored distance fog")
	_check(is_equal_approx(blender.environment.ambient_light_energy, blender.interior_environment.ambient_light_energy),
			"The hangar interior keeps its own ambient lighting")
	await _move_player(player, blender, YARD_POSITION)
	_check(is_equal_approx(blender.environment.ambient_light_energy, night_ambient),
			"Exiting the hangar restores the night yard's ambient light")
	_check(is_equal_approx(blender.environment.fog_density, night_yard_fog),
			"Exiting the hangar restores the night yard's fog density")

	settings.set_visual_style(&"grounded_pbr")
	_check(blender.environment.sky == day_sky and sun.is_visible_in_tree(),
			"Selecting a different style restores the daytime sky and sun")
	_check(day_rays != null and day_rays.is_visible_in_tree()
			and (not is_instance_valid(moon_rays) or not moon_rays.is_inside_tree()),
			"Returning to a daytime style restores only the sun shafts")
	settings.set_visual_style(CYANOTYPE)
	_check(blender.environment.sky == night_sky and not sun.is_visible_in_tree(), "Cyanotype can be selected again")
	settings.reset_visual_style()
	_check(blender.environment.sky == day_sky and sun.is_visible_in_tree(),
			"Reset restores Original's sky and sun")

	settings.set_visual_style(CYANOTYPE)
	if change_scene_to_file("res://scenes/world/main.tscn") != OK:
		printerr("FAIL: Could not reload gameplay with Cyanotype selected")
		quit(1)
		return
	await scene_changed
	var loaded: EnvironmentBlender = current_scene.get_node("Hangar/WorldEnvironment") as EnvironmentBlender
	var moon: DirectionalLight3D = current_scene.find_child("Moonlight", true, false) as DirectionalLight3D
	_check(loaded.environment.sky == night_sky and not loaded.sun_light.is_visible_in_tree()
			and moon != null and moon.is_visible_in_tree(), "Loading gameplay with Cyanotype starts at night")
	settings.reset_visual_style()
	quit(0 if _failures == 0 else 1)


## Lets the actual InteriorZone trigger and finish its lighting transition.
func _move_player(player: CharacterBody3D, blender: EnvironmentBlender, position: Vector3) -> void:
	player.global_position = position
	player.velocity = Vector3.ZERO
	await create_timer(blender.transition_duration + 0.25).timeout


func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: ", message)
	else:
		printerr("FAIL: ", message)
		_failures += 1
