extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	root.size = Vector2i(1280, 720)
	var scene: PackedScene = load("res://scenes/world/hangar.tscn")
	var hangar: Node3D = scene.instantiate()
	root.add_child(hangar)
	current_scene = hangar

	var cam := Camera3D.new()
	cam.fov = 45.0
	hangar.add_child(cam)
	cam.make_current()

	# View 1: WorkbenchDeskLamp (front-side 3/4 view showing open shade & bulb)
	var dl: Node3D = hangar.get_node("SetDressing/WorkbenchDeskLamp")
	var p1: Vector3 = dl.global_position
	cam.global_position = p1 + Vector3(-0.55, 0.25, 0.35)
	cam.look_at(p1 + Vector3(0.0, 0.32, 0.0))

	for i in range(15):
		await process_frame

	var img1: Image = root.get_texture().get_image()
	if img1 != null:
		img1.save_png(ProjectSettings.globalize_path("res://_DevTest/screenshots/lamp_desk_after.png"))

	# View 2: WorkbenchLamp (pendant_lamp)
	var pl: Node3D = hangar.get_node("SetDressing/WorkbenchLamp")
	var p2: Vector3 = pl.global_position
	cam.global_position = p2 + Vector3(-1.1, -1.5, 0.9)
	cam.look_at(p2 + Vector3(0.0, -1.25, 0.0))

	for i in range(10):
		await process_frame

	var img2: Image = root.get_texture().get_image()
	if img2 != null:
		img2.save_png(ProjectSettings.globalize_path("res://_DevTest/screenshots/lamp_pendant_before.png"))

	hangar.queue_free()
	await process_frame
	quit.call_deferred(0)
