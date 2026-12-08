extends SceneTree

const MAIN_SCENE_PATH: String = "res://scenes/world/main.tscn"
const ORIGINAL_MAT_PATH: String = "res://resources/materials/world/warehouse_style.tres"
const SHOT_DIR: String = "res://_DevTest/screenshots/"
const NEW_STYLE_IDS: Array[StringName] = [&"grounded_pbr", &"painted_animation", &"aviation_cyanotype"]


func _initialize() -> void:
	_run.call_deferred()


func _wait_frames(count: int) -> void:
	for _i: int in range(count):
		await process_frame


func _capture(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	var err: Error = image.save_png(SHOT_DIR + filename + ".png")
	if err != OK:
		printerr("FAIL: Could not save screenshot ", filename, " err=", err)
	else:
		print("CAPTURE: ", filename)


func _press_action(action: StringName) -> void:
	var ev_down: InputEventAction = InputEventAction.new()
	ev_down.action = action
	ev_down.pressed = true
	Input.parse_input_event(ev_down)
	await process_frame
	var ev_up: InputEventAction = InputEventAction.new()
	ev_up.action = action
	ev_up.pressed = false
	Input.parse_input_event(ev_up)
	await process_frame


func _run() -> void:
	print("KEYCODES CHECK: [=%d ]=%d \\=%d F6=%d F7=%d F8=%d" % [
		KEY_BRACKETLEFT, KEY_BRACKETRIGHT, KEY_BACKSLASH, KEY_F6, KEY_F7, KEY_F8
	])

	var settings: GameSettings = root.get_node_or_null("Settings") as GameSettings
	if settings == null:
		printerr("FAIL: Settings autoload not found")
		quit(1)
		return

	var presets: Array[VisualStylePreset] = settings.get_visual_style_presets()
	var missing_style: bool = false
	for style_id: StringName in NEW_STYLE_IDS:
		var preset: VisualStylePreset = settings.get_visual_style_preset(style_id)
		if preset == null or preset.id != style_id or not preset.material is ShaderMaterial or not presets.has(preset):
			printerr("FAIL: Selectable shader preset missing: ", style_id)
			missing_style = true
	if missing_style:
		quit(1)
		return

	settings.reset_visual_style()
	settings.save_settings()

	var packed: PackedScene = load(MAIN_SCENE_PATH) as PackedScene
	var world: Node3D = packed.instantiate() as Node3D
	root.add_child(world)
	current_scene = world
	await _wait_frames(30)

	var style_quad: MeshInstance3D = world.get_node_or_null("%WarehouseStyle") as MeshInstance3D
	if style_quad == null:
		printerr("FAIL: WarehouseStyle node not found in main.tscn")
		quit(1)
		return

	if style_quad.material_override == null or style_quad.material_override.resource_path != ORIGINAL_MAT_PATH:
		printerr("FAIL: Default material is not warehouse_style.tres: ", style_quad.material_override)
		quit(1)
		return
	print("PASS: Default preset uses untouched warehouse_style.tres")

	var player: CharacterBody3D = world.get_node("Player") as CharacterBody3D
	var camera: Camera3D = player.get_node("%Camera3D") as Camera3D
	var hud: CanvasLayer = world.get_node("%HUD") as CanvasLayer
	print("PRESET COUNT: ", presets.size())

	# View 1: Interior Hangar overview (luggage pile, conveyor, workbench, CRT, walls, windows)
	player.position = Vector3(0.0, 0.05, 5.2)
	player.velocity = Vector3.ZERO
	camera.look_at(Vector3(-0.3, 1.5, -2.5))
	await _wait_frames(15)

	for preset: VisualStylePreset in presets:
		settings.set_visual_style(preset.id)
		await _wait_frames(6)
		if preset.id in NEW_STYLE_IDS and (not style_quad.visible or style_quad.material_override != preset.material):
			printerr("FAIL: Active fullscreen material does not match ", preset.id)
			quit(1)
			return
		await _capture("style_interior_" + String(preset.id))

	# View 2: Exterior sunlit yard view (sky, hangar exterior, concrete yard, sunlight)
	player.position = Vector3(14.5, 0.05, 10.5)
	player.velocity = Vector3.ZERO
	camera.look_at(Vector3(3.0, 2.8, 2.0))
	await _wait_frames(45)

	for preset: VisualStylePreset in presets:
		settings.set_visual_style(preset.id)
		await _wait_frames(6)
		await _capture("style_exterior_" + String(preset.id))

	# Test runtime hotkeys (cycle next through all + wrap + prev + reset)
	settings.reset_visual_style()
	await _wait_frames(4)
	for step_idx: int in range(presets.size()):
		await _press_action(&"visual_style_next")
		await _wait_frames(3)
		var expected_idx: int = (step_idx + 1) % presets.size()
		if settings.get_active_visual_style_index() != expected_idx:
			printerr("FAIL: visual_style_next expected index ", expected_idx, " got ", settings.get_active_visual_style_index())
			quit(1)
			return
	print("PASS: visual_style_next cycles through all presets and wraps cleanly")

	await _press_action(&"visual_style_next")
	await _wait_frames(3)
	var toast_label: Label = hud.get_node_or_null("%HudToastLabel") as Label
	if toast_label == null or not toast_label.visible:
		printerr("FAIL: HUD toast label did not appear on style switch")
		quit(1)
		return
	print("PASS: HUD toast displayed -> ", toast_label.text)

	await _press_action(&"visual_style_prev")
	await _wait_frames(3)
	if settings.visual_style_id != &"original":
		printerr("FAIL: visual_style_prev did not return to original")
		quit(1)
		return
	print("PASS: visual_style_prev steps backward cleanly")

	# Switch to cartoon then test instant reset hotkey
	settings.set_visual_style(&"cartoon_toon")
	await _wait_frames(3)
	await _press_action(&"visual_style_reset")
	await _wait_frames(3)
	if settings.visual_style_id != &"original" or not style_quad.visible or style_quad.material_override.resource_path != ORIGINAL_MAT_PATH:
		printerr("FAIL: visual_style_reset did not restore original warehouse_style.tres")
		quit(1)
		return
	print("PASS: visual_style_reset restores untouched original style immediately")

	# Verify Settings -> Graphics UI layout
	world.call("set_paused", true)
	await _wait_frames(20)
	var settings_btn: Button = hud.get_node("%SettingsButton") as Button
	settings_btn.emit_signal("pressed")
	await _wait_frames(20)
	var settings_menu: Node = hud.get_node("%SettingsMenu")
	var tabs: TabContainer = settings_menu.get_node("%Tabs") as TabContainer
	tabs.current_tab = 1
	await _wait_frames(20)
	await _capture("style_settings_graphics")

	# Leave user settings cleanly on original
	settings.reset_visual_style()
	settings.save_settings()
	print("STYLE PRESETS VERIFICATION COMPLETE!")
	quit(0)
