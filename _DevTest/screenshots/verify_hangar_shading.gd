extends SceneTree

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var main_scene: PackedScene = load("res://scenes/world/main.tscn")
	var world: Node3D = main_scene.instantiate()
	root.add_child(world)
	current_scene = world
	var stage: String = "before" if "--before" in OS.get_cmdline_user_args() else "after"
	if stage == "after" and not _verify_surface_materials(world.get_node("Hangar")):
		quit(1)
		return
	if DisplayServer.get_name() == "headless":
		quit(0)
		return
	var player: CharacterBody3D = world.get_node("%Player")
	var camera: Camera3D = player.get_node("%Camera3D")
	var hud: CanvasLayer = world.get_node("%HUD")
	hud.hide()
	await create_timer(2.0).timeout
	player.position = Vector3(0.9, 0.05, 5.6)
	player.velocity = Vector3.ZERO
	camera.look_at(Vector3(0.15, 1.55, -1.6))
	var wide: Image = await _capture("hangar_shading_%s" % stage)
	player.position = Vector3(1.2, 0.05, 1.6)
	player.velocity = Vector3.ZERO
	camera.look_at(Vector3(3.25, 1.13, 0.32))
	await _capture("workbench_shading_%s" % stage)
	var shadow: float = _average_luma(wide, Rect2(0.32, 0.13, 0.24, 0.12))
	var window: float = _average_luma(wide, Rect2(0.76, 0.20, 0.05, 0.10))
	print("Luminance at roof %.3f, window %.3f, ratio %.2f" % [shadow, window, window / shadow])
	if shadow < 0.115 or shadow > 0.23 or window <= 0.60:
		printerr("FAIL: Roof midtones should stay readable while the glazing stays bright.")
		quit(1)
		return
	print("PASS: Roof midtones remain readable against bright glazing in the gameplay render.")
	quit()


func _verify_surface_materials(hangar: Node3D) -> bool:
	var expected: PackedStringArray = [
		"hangar_concrete", "hangar_cladding", "hangar_lane_paint", "scanner_enamel", "workbench_wood"
	]
	var found: Dictionary[String, bool] = {}
	for node: Node in hangar.find_children("*", "MeshInstance3D", true, false):
		var instance: MeshInstance3D = node as MeshInstance3D
		if instance.mesh == null:
			continue
		for index: int in instance.mesh.get_surface_count():
			var material: ShaderMaterial = instance.get_active_material(index) as ShaderMaterial
			if material != null:
				found[material.resource_path] = true
	for name: String in expected:
		if not found.has("res://resources/materials/world/%s.tres" % name):
			printerr("FAIL: Missing surface material in the hangar: %s" % name)
			return false
	print("PASS: All five weathered materials are bound to the gameplay meshes.")
	return true


func _capture(filename: String) -> Image:
	await create_timer(1.9).timeout
	await RenderingServer.frame_post_draw
	var screenshot: Image = root.get_texture().get_image()
	screenshot.save_png("res://_DevTest/screenshots/%s.png" % filename)
	return screenshot


func _average_luma(screenshot: Image, normalized_region: Rect2) -> float:
	var size: Vector2 = Vector2(screenshot.get_size())
	var region: Rect2i = Rect2i(normalized_region.position * size, normalized_region.size * size)
	var sum: float = 0.0
	for y: int in range(region.position.y, region.end.y):
		for x: int in range(region.position.x, region.end.x):
			sum += screenshot.get_pixel(x, y).get_luminance()
	return sum / region.get_area()
