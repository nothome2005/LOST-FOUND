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
	cam.fov = 48.0
	hangar.add_child(cam)
	cam.make_current()

	var pb: Node3D = hangar.get_node("Equipment/Pegboard")
	var p: Vector3 = pb.global_position
	# Pegboard is at x=3.88, y=1.12, z=0, facing -X (into hangar)
	cam.global_position = p + Vector3(-1.65, 0.55, 0.30)
	cam.look_at(p + Vector3(0.0, 0.50, 0.0))

	for i in range(15):
		await process_frame

	var img: Image = root.get_texture().get_image()
	if img != null:
		img.save_png(ProjectSettings.globalize_path("res://_DevTest/screenshots/pegboard_after.png"))

	hangar.queue_free()
	await process_frame
	quit.call_deferred(0)
