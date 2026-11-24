extends Node

## Exercises the launch scene with mouse and keyboard events delivered to its viewport.

const WORLD_PATH: String = "res://scenes/world/main.tscn"
const SHOT_DIR: String = "res://_DevTest/screenshots/"


func _ready() -> void:
	_run.call_deferred()


func _run() -> void:
	var packed: PackedScene = load(String(ProjectSettings.get_setting("application/run/main_scene")))
	var menu: Node = packed.instantiate()
	get_tree().root.add_child(menu)
	get_tree().current_scene = menu
	var play: Button = menu.get_node_or_null("%StartButton") as Button
	if not _check(play != null and play.is_visible_in_tree() and play.get_viewport() == get_viewport(),
			"Play is directly interactive over the vortex in the main viewport."):
		return
	var music: AudioStreamPlayer = menu.get_node_or_null("%MusicPlayer") as AudioStreamPlayer
	if not _check(music != null and music.stream != null and music.bus == &"Music" and music.autoplay and music.stream.loop,
			"MusicPlayer is attached to %MusicPlayer with looping stream on the Music bus."):
		return
	if not _check(_has_centered_flat_buttons(menu), "Menu buttons use flat theme styles with centered text."):
		return
	var style: MeshInstance3D = menu.get_node_or_null("%WarehouseStyle") as MeshInstance3D
	if not _check(style != null and style.is_visible_in_tree()
			and style.material_override == load("res://resources/materials/world/warehouse_style.tres"),
			"The flying props are rendered with the shared gameplay style."):
		return
	var secondary: Button = menu.get_node("%SettingsButton") as Button
	var play_style: StyleBoxFlat = play.get_theme_stylebox(&"normal") as StyleBoxFlat
	var secondary_style: StyleBoxFlat = secondary.get_theme_stylebox(&"normal") as StyleBoxFlat
	var tilt: float = absf(play.get_global_transform().get_rotation())
	if not _check(tilt > deg_to_rad(2.0) and tilt < deg_to_rad(8.0)
			and play_style.bg_color.get_luminance() > secondary_style.bg_color.get_luminance() + 0.2,
			"Main actions are lightly tilted and Play has a lighter fill than Settings."):
		return
	var items: Node3D = menu.get_node("%VortexItems") as Node3D
	var suitcase: Node3D = items.get_node("SpinnerSuitcase") as Node3D
	var cone: Node3D = items.get_node("TrafficCone") as Node3D
	var initial_suitcase: Transform3D = suitcase.transform
	var initial_cone: Transform3D = cone.transform
	await get_tree().create_timer(0.65).timeout
	if not _check(suitcase.position.distance_to(initial_suitcase.origin) > 0.08
			and cone.position.distance_to(initial_cone.origin) > 0.08
			and not suitcase.basis.is_equal_approx(initial_suitcase.basis)
			and not cone.basis.is_equal_approx(initial_cone.basis),
			"Two different game models orbit and tumble in the running menu."):
		return

	if "--verify-exit" in OS.get_cmdline_user_args():
		print("Clicking Exit.")
		_click(menu.get_node("%QuitButton") as Button)
		await get_tree().create_timer(0.5).timeout
		_check(false, "Exit terminates the game when clicked.")
		return

	await _capture("vortex_menu")
	var front_menu: Control = menu.get_node("%FrontMenu") as Control
	var settings: CanvasLayer = menu.get_node("%SettingsLayer") as CanvasLayer
	var settings_page: SettingsMenu = menu.get_node("%SettingsMenu") as SettingsMenu
	var settings_button: Button = menu.get_node("%SettingsButton") as Button
	_click(settings_button)
	if not _check(settings.visible and settings_page.master_slider.has_focus() and not front_menu.visible,
			"Clicking Settings opens the existing page and focuses its audio controls."):
		return
	await _capture("vortex_menu_settings")
	_click(settings_page.close_button)
	if not _check(not settings.visible and front_menu.visible and settings_button.has_focus(),
			"Closing Settings returns focus to the main menu."):
		return

	var about: CanvasLayer = menu.get_node("%AboutLayer") as CanvasLayer
	var about_button: Button = menu.get_node("%AboutButton") as Button
	_click(about_button)
	if not _check(about.visible and not front_menu.visible, "Clicking About opens the game information."):
		return
	_press_action(&"ui_cancel")
	if not _check(not about.visible and about_button.has_focus(), "Escape dismisses About."):
		return

	var fade: ColorRect = menu.get_node("%FadeRect") as ColorRect
	if "--keyboard-play" in OS.get_cmdline_user_args():
		play.grab_focus()
		_press_action(&"ui_accept")
	else:
		_click(play)
	await get_tree().create_timer(0.9).timeout
	var camera: Camera3D = menu.get_node("%Camera3D") as Camera3D
	if not _check(camera.position.length() > 0.3, "Activating Play starts the dive into the vortex."):
		return
	await _capture("vortex_menu_dive")
	await get_tree().scene_changed
	var current_scene: Node = get_tree().current_scene
	if not _check(current_scene != null and current_scene.scene_file_path == WORLD_PATH,
			"Play launches the actual game scene."):
		return
	if not _check(is_instance_valid(fade) and fade.is_visible_in_tree() and is_equal_approx(fade.modulate.a, 1.0),
			"The viewport stays covered as the game scene replaces the menu."):
		return
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var frame: Image = get_viewport().get_texture().get_image()
		var center: Vector2i = frame.get_size() / 2
		if not _check(frame.get_pixelv(center).get_luminance() < 0.005,
				"The first rendered game frame is covered by the black fade."):
			return
	await get_tree().create_timer(1.2).timeout
	if _check(not is_instance_valid(fade), "The fade clears after the game becomes visible."):
		get_tree().quit(0)


func _has_centered_flat_buttons(menu: Node) -> bool:
	for button_path: String in ["%StartButton", "%SettingsButton", "%QuitButton", "%AboutButton"]:
		var button: Button = menu.get_node(button_path) as Button
		if button.alignment != HORIZONTAL_ALIGNMENT_CENTER:
			return false
		for state: StringName in [&"normal", &"hover", &"pressed"]:
			var style: StyleBoxFlat = button.get_theme_stylebox(state) as StyleBoxFlat
			if style == null or not is_equal_approx(style.get_margin(SIDE_TOP), style.get_margin(SIDE_BOTTOM)) \
					or not is_equal_approx(style.get_margin(SIDE_LEFT), style.get_margin(SIDE_RIGHT)):
				return false
	return true


func _click(button: Button) -> void:
	var point: Vector2 = button.get_global_transform_with_canvas() * (button.size * 0.5)
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	get_viewport().push_input(motion, true)
	for pressed: bool in [true, false]:
		var event: InputEventMouseButton = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		event.pressed = pressed
		event.position = point
		event.global_position = point
		get_viewport().push_input(event, true)


func _press_action(action: StringName) -> void:
	for pressed: bool in [true, false]:
		var event: InputEventAction = InputEventAction.new()
		event.action = action
		event.pressed = pressed
		get_viewport().push_input(event, true)


func _capture(basename: String) -> void:
	if "--capture-menu" not in OS.get_cmdline_user_args():
		return
	await RenderingServer.frame_post_draw
	var image: Image = get_viewport().get_texture().get_image()
	if image != null:
		var filename: String = "%s%s_%dx%d.png" % [SHOT_DIR, basename, image.get_width(), image.get_height()]
		if image.save_png(filename) == OK:
			print("CAPTURED ", filename)


func _check(condition: bool, message: String) -> bool:
	if condition:
		print("OK ", message)
	else:
		push_error(message)
		get_tree().quit(1)
	return condition
