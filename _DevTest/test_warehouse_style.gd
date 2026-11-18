extends SceneTree

const MAIN_SCENE: String = "res://scenes/world/main.tscn"
const SCREENSHOTS: String = "res://_DevTest/screenshots/"

var _failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


## Checks that the real Forward+ frame responds to live material edits.
func _run() -> void:
	if DisplayServer.get_name() == "headless":
		print("SKIP: Warehouse style needs a Forward+ window for framebuffer checks")
		quit()
		return
	root.size = Vector2i(1024, 576)
	if change_scene_to_file(MAIN_SCENE) != OK:
		printerr("FAIL: Could not load the main scene")
		quit(1)
		return
	await scene_changed
	var style: MeshInstance3D = current_scene.get_node_or_null("%WarehouseStyle") as MeshInstance3D
	if style == null or not style.visible or not style.material_override is ShaderMaterial:
		printerr("FAIL: Main must start with a visible WarehouseStyle shader material")
		quit(1)
		return

	var player: CharacterBody3D = current_scene.get_node_or_null("%Player") as CharacterBody3D
	var camera: Camera3D = root.get_camera_3d()
	var hud: CanvasLayer = current_scene.get_node("%HUD") as CanvasLayer
	hud.hide()
	paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	player.position = Vector3(0.35, 0.05, 5.55)
	camera.look_at(Vector3(-1.4, 1.1, -0.6))

	var material: ShaderMaterial = style.material_override as ShaderMaterial
	if "--capture" in OS.get_cmdline_user_args():
		await _save_comparison(style)

	# Keep frame history from changing while testing the material's bypass.
	var world_environment: Environment = root.world_3d.environment
	world_environment.volumetric_fog_temporal_reprojection_enabled = false
	world_environment.ssil_enabled = false
	style.hide()
	# Let the initial camera, lightmaps and environment buffers settle.
	var original: Image = await _capture(32)
	style.show()
	var styled: Image = await _capture()
	_check_difference("Default style changes the 3D frame", original, styled, 0.003)

	material.set_shader_parameter(&"style_mix", 0.0)
	var bypassed: Image = await _capture()
	_check_match("Live bypass restores the original frame", original, bypassed)
	material.set_shader_parameter(&"style_mix", 1.0)

	var switches: Array[StringName] = [
		&"outline_enabled", &"toon_enabled", &"grade_enabled", &"vignette_enabled"
	]
	for effect: StringName in switches:
		material.set_shader_parameter(effect, false)
	var neutral: Image = await _capture()
	_check_match("Disabling all groups restores the original frame", original, neutral)

	for effect: StringName in switches:
		material.set_shader_parameter(effect, true)
		var isolated: Image = await _capture()
		_check_difference("%s responds during gameplay" % effect, neutral, isolated, 0.001)
		material.set_shader_parameter(effect, false)

	quit(0 if _failures == 0 else 1)


## Captures the comparison with the game's original lighting and fog settings.
func _save_comparison(style: MeshInstance3D) -> void:
	style.hide()
	var original: Image = await _capture(12)
	style.show()
	var styled: Image = await _capture(12)
	if original.save_png(SCREENSHOTS + "warehouse_style_before.png") != OK:
		_failures += 1
		printerr("FAIL: could not save the original frame")
	if styled.save_png(SCREENSHOTS + "warehouse_style_after.png") != OK:
		_failures += 1
		printerr("FAIL: could not save the styled frame")


## Waits for the renderer to submit the edited material and complete the frame.
func _capture(frame_count: int = 4) -> Image:
	for frame: int in range(frame_count):
		await RenderingServer.frame_post_draw
	return root.get_texture().get_image()


## Measures the average RGB difference over a grid of viewport pixels.
func _difference(first: Image, second: Image) -> float:
	var difference: float = 0.0
	var samples: int = 0
	for y: int in range(4, first.get_height(), 7):
		for x: int in range(4, first.get_width(), 7):
			var delta: Color = first.get_pixel(x, y) - second.get_pixel(x, y)
			difference += absf(delta.r) + absf(delta.g) + absf(delta.b)
			samples += 3
	return difference / float(samples)


func _check_difference(label: String, first: Image, second: Image, minimum: float) -> void:
	var difference: float = _difference(first, second)
	if difference < minimum:
		_failures += 1
		printerr("FAIL: ", label, " (", difference, ")")
	else:
		print("PASS: ", label, " (", difference, ")")


func _check_match(label: String, first: Image, second: Image) -> void:
	var difference: float = _difference(first, second)
	if difference > 0.002:
		_failures += 1
		printerr("FAIL: ", label, " (", difference, ")")
	else:
		print("PASS: ", label, " (", difference, ")")
