extends SceneTree

const SHOT_DIR: String = "res://_DevTest/screenshots/"


func _initialize() -> void:
	_run.call_deferred()


func _wait_frames(count: int) -> void:
	for _i: int in range(count):
		await process_frame


func _capture(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	image.save_png(SHOT_DIR + filename + ".png")
	print("CAPTURE: " + filename)


func _measure_view(camera: Camera3D, pos: Vector3, look_target: Vector3, label: String, shot_name: String = "") -> int:
	camera.global_position = pos
	camera.look_at(look_target)
	await _wait_frames(3)
	await RenderingServer.frame_post_draw
	var vis_draws: int = root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
	var vis_objs: int = root.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE, Viewport.RENDER_INFO_OBJECTS_IN_FRAME)
	var shd_draws: int = root.get_render_info(Viewport.RENDER_INFO_TYPE_SHADOW, Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
	print("VIEW [%s]: visible(draws=%d, objs=%d), shadow_draws=%d" % [label, vis_draws, vis_objs, shd_draws])
	if not shot_name.is_empty():
		await _capture(shot_name)
	return vis_draws


func _run() -> void:
	print("occ_enabled=", ProjectSettings.get_setting("rendering/occlusion_culling/use_occlusion_culling"))
	print("bvh_quality=", ProjectSettings.get_setting("rendering/occlusion_culling/bvh_build_quality"))

	var packed: PackedScene = load("res://scenes/world/main.tscn") as PackedScene
	var world: Node3D = packed.instantiate() as Node3D
	root.add_child(world)
	current_scene = world
	await _wait_frames(8)

	var hangar: Node3D = world.get_node("Hangar")
	var door: HangarDoor = hangar.get_node("Architecture/Walls/RightFront") as HangarDoor
	var dl: Node3D = door.get_node("Model/HangarDoor/DoorLeaf") as Node3D
	var dm: MeshInstance3D = dl.get_node("DoorLeafMesh") as MeshInstance3D
	print("Door global_tr=", door.global_transform)
	print("DoorLeaf tr=", dl.transform, " mesh_tr=", dm.transform, " aabb=", dm.get_aabb())

	for node_name: String in ["LeftMiddle", "RearLeft", "FrontLeft", "RightMiddle", "RightFront"]:
		var w: Node3D = hangar.get_node("Architecture/Walls/" + node_name) as Node3D
		print("Wall ", node_name, " global_pos=", w.global_position, " rot_deg=", w.global_rotation_degrees)

	var player: CharacterBody3D = world.get_node("Player") as CharacterBody3D
	var camera: Camera3D = player.get_node("%Camera3D") as Camera3D
	world.get_node("HUD").visible = false
	camera.fov = 78.0

	var eye_y: float = 1.62
	var d_left: int = await _measure_view(camera, Vector3(0.0, eye_y, 0.0), Vector3(-4.0, eye_y, 0.0), "LeftWall_OCC_ON", "")
	var d_rear: int = await _measure_view(camera, Vector3(0.0, eye_y, 0.0), Vector3(0.0, eye_y, -6.0), "RearWall_OCC_ON", "")
	var d_front: int = await _measure_view(camera, Vector3(0.0, eye_y, 0.0), Vector3(0.4, eye_y, 6.0), "FrontWall_OCC_ON", "")
	var d_bench: int = await _measure_view(camera, Vector3(0.0, eye_y, 0.0), Vector3(2.65, 1.0, 0.0), "Workbench_OCC_ON", "")
	await _measure_view(camera, Vector3(0.0, eye_y, 0.0), Vector3(4.0, 2.8, 0.0), "Window_Out", "occ_after_window_check")
	await _measure_view(camera, Vector3(1.2, eye_y, 4.0), Vector3(4.0, 1.3, 4.0), "Door_Closed", "occ_after_door_closed")

	# Compare with occluders temporarily hidden to measure exact occlusion culling savings
	hangar.get_node("Architecture/Occluders").visible = false
	door.get_node("Occluders").visible = false
	for occ: Node in door.get_node("Model/HangarDoor/DoorLeaf").get_children():
		if occ is OccluderInstance3D:
			(occ as OccluderInstance3D).visible = false
	var d_left_off: int = await _measure_view(camera, Vector3(0.0, eye_y, 0.0), Vector3(-4.0, eye_y, 0.0), "LeftWall_OCC_OFF", "")
	var d_front_off: int = await _measure_view(camera, Vector3(0.0, eye_y, 0.0), Vector3(0.4, eye_y, 6.0), "FrontWall_OCC_OFF", "")
	var d_bench_off: int = await _measure_view(camera, Vector3(0.0, eye_y, 0.0), Vector3(2.65, 1.0, 0.0), "Workbench_OCC_OFF", "")

	hangar.get_node("Architecture/Occluders").visible = true
	door.get_node("Occluders").visible = true
	for occ: Node in door.get_node("Model/HangarDoor/DoorLeaf").get_children():
		if occ is OccluderInstance3D:
			(occ as OccluderInstance3D).visible = true

	# Open door and verify exterior becomes visible (not culled)
	door.toggle_door()
	var anim: AnimationPlayer = door.get_node("%AnimationPlayer")
	anim.seek(anim.current_animation_length - 0.001, true)
	anim.advance(0.002)
	await _wait_frames(3)
	await _measure_view(camera, Vector3(1.2, eye_y, 4.0), Vector3(4.0, 1.3, 4.0), "Door_Open", "occ_after_door_open")

	assert(ProjectSettings.get_setting("rendering/occlusion_culling/use_occlusion_culling") == true, "Occlusion culling must be enabled")
	assert(d_left <= d_left_off, "LeftWall visible draws should not exceed OFF (%d vs %d)" % [d_left, d_left_off])
	assert(d_front < d_front_off, "FrontWall should cull exterior objects (%d < %d)" % [d_front, d_front_off])
	print("OCCLUSION SUMMARY: Left %d->%d | Front %d->%d | Bench %d->%d | Rear=%d" % [
		d_left_off, d_left, d_front_off, d_front, d_bench_off, d_bench, d_rear
	])

	world.queue_free()
	quit(0)
