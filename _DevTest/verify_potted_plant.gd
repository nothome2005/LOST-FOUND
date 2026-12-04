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
	cam.fov = 42.0
	hangar.add_child(cam)
	cam.make_current()

	# View 1: Close-up of IncomingShelfPlant from hangar interior (+X)
	var plant1: Node3D = hangar.get_node("SetDressing/IncomingShelfPlant")
	var p1: Vector3 = plant1.global_position
	cam.global_position = p1 + Vector3(0.58, 0.28, 0.42)
	cam.look_at(p1 + Vector3(0.0, 0.16, 0.0))

	for i in range(15):
		await process_frame

	var img1: Image = root.get_texture().get_image()
	if img1 != null:
		img1.save_png(ProjectSettings.globalize_path("res://_DevTest/screenshots/plant_hangar_incoming_after.png"))

	# View 2: TrashWallPlant from hangar interior (-X)
	var plant2: Node3D = hangar.get_node("SetDressing/TrashWallPlant")
	var p2: Vector3 = plant2.global_position
	cam.global_position = p2 + Vector3(-0.58, 0.25, -0.35)
	cam.look_at(p2 + Vector3(0.0, 0.15, 0.0))

	for i in range(10):
		await process_frame

	var img2: Image = root.get_texture().get_image()
	if img2 != null:
		img2.save_png(ProjectSettings.globalize_path("res://_DevTest/screenshots/plant_hangar_wall_after.png"))

	hangar.queue_free()
	await process_frame
	quit.call_deferred(0)
