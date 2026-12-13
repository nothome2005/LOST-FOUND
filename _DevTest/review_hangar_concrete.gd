extends SceneTree

## Capture matching concrete close-ups under the hangar's own lights.
func _initialize() -> void:
	_capture.call_deferred()


## Use the real scene and the same eye height for both material revisions.
func _capture() -> void:
	var scene: PackedScene = load("res://scenes/world/hangar.tscn")
	var hangar: Node3D = scene.instantiate() as Node3D
	root.add_child(hangar)
	current_scene = hangar
	for model: String in ["hangar_floor", "hangar_wall", "hangar_window", "hangar_door"]:
		var name: String = "hangar_concrete" if model == "hangar_floor" else "hangar_plinth"
		var packed: PackedScene = load("res://assets/3d/environment/%s/%s.glb" % [model, model])
		var part: Node3D = packed.instantiate() as Node3D
		var bound: bool = _has_surface(part, name)
		part.free()
		if not bound:
			push_error("Missing imported concrete material on " + model)
			quit(1)
			return
		print(model, " uses ", name)
	if DisplayServer.get_name() == "headless":
		quit()
		return
	root.mode = Window.MODE_WINDOWED
	root.content_scale_size = Vector2i(1280, 720)
	root.size = root.content_scale_size
	var camera: Camera3D = Camera3D.new()
	hangar.add_child(camera)
	camera.make_current()
	camera.fov = 78.0
	var stage: String = "before" if "--before" in OS.get_cmdline_user_args() else "after"
	var lift: Node = hangar.find_child("ArchiveLiftSystem", true, false)
	var cycle: AnimationPlayer = lift.get_node("%AnimationPlayer") as AnimationPlayer
	if cycle == null or not cycle.has_animation(&"lift_cycle"):
		push_error("Archive lift cycle missing")
		quit(1)
		return
	for view: String in ["wall", "floor", "front", "detail", "cross", "open", "cage", "latch"]:
		match view:
			"wall":
				camera.position = Vector3(-2.48, 1.56, 2.92)
				camera.look_at(Vector3(-3.94, .43, 1.95))
			"floor":
				camera.position = Vector3(.2, 1.56, 4.5)
				camera.look_at(Vector3(-.5, 0, 3.2))
			"front":
				camera.position = Vector3(1.55, 1.56, 4.05)
				camera.look_at(Vector3(2.18, .54, 6))
			"detail":
				camera.position = Vector3(-2.91, .98, 1.11)
				camera.look_at(Vector3(-3.89, .34, .82))
			"cross":
				camera.position = Vector3(-2.6, .8, 1.09)
				camera.look_at(Vector3(-1.8, 0, 1.09))
			"open", "cage":
				cycle.play(&"lift_cycle")
				cycle.pause()
				cycle.seek(0.56 if view == "cage" else 0.0, true, true)
				camera.fov = 60.0
				camera.position = Vector3(-1.93, 1.60, -1.4)
				camera.look_at(Vector3(-2.50, 1.16, -3.85))
			"latch":
				camera.fov = 56.0
				camera.position = Vector3(-1.56, 1.52, -2.72)
				camera.look_at(Vector3(-1.85, 1.495, -3.75))
		for frame: int in range(12):
			await process_frame
		await RenderingServer.frame_post_draw
		var path: String = "res://_DevTest/screenshots/concrete_%s_%s.png" % [view, stage]
		if root.get_texture().get_image().save_png(path) != OK:
			quit(1)
			return
		print("Captured ", path)
	quit()


## Catch failed GLB material bindings before accepting any screenshots.
func _has_surface(hangar: Node3D, material_name: String) -> bool:
	var path: String = "res://resources/materials/world/%s.tres" % material_name
	for node: Node in hangar.find_children("*", "MeshInstance3D", true, false):
		var instance: MeshInstance3D = node as MeshInstance3D
		if instance.mesh == null:
			continue
		for surface: int in range(instance.mesh.get_surface_count()):
			var mat: ShaderMaterial = instance.get_active_material(surface) as ShaderMaterial
			if mat != null and mat.resource_path == path:
				return true
	return false
