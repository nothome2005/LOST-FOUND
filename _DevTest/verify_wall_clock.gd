extends SceneTree

## Verifies the hangar wall clock against the local system time and clears the flight board.

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var hangar_scene: PackedScene = load("res://scenes/world/hangar.tscn")
	var hangar: Node3D = hangar_scene.instantiate()
	root.add_child(hangar)
	current_scene = hangar
	await physics_frame
	await physics_frame
	var clock: Node3D = hangar.get_node("SetDressing/WallClock")
	var hour_hand: Node3D = clock.get_node("Model/WallClock/HourHand")
	var minute_hand: Node3D = clock.get_node("Model/WallClock/MinuteHand")
	var second_hand: Node3D = clock.get_node("Model/WallClock/SecondHand")
	var time: Dictionary = Time.get_time_dict_from_system()
	var expected_hour: float = TAU * (fmod(time.hour, 12) / 12.0 + time.minute / 720.0 + time.second / 43200.0)
	var expected_minute: float = TAU * (time.minute / 60.0 + time.second / 3600.0)
	var expected_second: float = TAU * time.second / 60.0
	var hour_ok: bool = absf(angle_difference(expected_hour, hour_hand.rotation.z)) < 0.01
	var minute_ok: bool = absf(angle_difference(expected_minute, minute_hand.rotation.z)) < 0.01
	var second_ok: bool = absf(angle_difference(expected_second, second_hand.rotation.z)) < 0.01
	print("TIME %02d:%02d:%02d  hour=%s minute=%s second=%s" % [
		time.hour, time.minute, time.second,
		"OK" if hour_ok else "FAIL", "OK" if minute_ok else "FAIL", "OK" if second_ok else "FAIL"])

	var clock_box: AABB = _global_meshes_aabb(clock)
	var board_box: AABB = _global_meshes_aabb(hangar.get_node("Equipment/FlightBoard"))
	var gap: float = clock_box.position.x - board_box.end.x
	var clear: bool = gap > 0.05
	print("CLOCK X %.3f..%.3f  BOARD X %.3f..%.3f  GAP %.3f  %s" % [
		clock_box.position.x, clock_box.end.x, board_box.position.x, board_box.end.x,
		gap, "CLEAR" if clear else "OVERLAP"])

	await _capture("wall_clock_closeup", Vector3(2.1, 2.45, -1.35), 55.0)
	await _capture("wall_clock_eye", Vector3(2.4, 1.7, -2.4), 40.0)
	await _capture("wall_clock_front", Vector3(1.7, 3.35, -4.35), 18.0)
	var second_before: float = second_hand.rotation.z
	await create_timer(1.4).timeout
	var advanced: bool = absf(angle_difference(second_before, second_hand.rotation.z)) > 0.01
	print("SECOND HAND %s" % ("TICKING" if advanced else "STUCK"))
	await _capture("wall_clock_closeup_later", Vector3(2.1, 2.45, -1.35), 55.0)

	var passed: bool = hour_ok and minute_ok and second_ok and clear and advanced
	print("WALL CLOCK: %s" % ("PASS" if passed else "FAIL"))
	quit(0 if passed else 1)


func _global_meshes_aabb(node: Node) -> AABB:
	var merged: AABB = AABB()
	var has_box: bool = false
	for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		var world_box: AABB = _transform_aabb(mesh.get_aabb(), mesh.global_transform)
		merged = world_box if not has_box else merged.merge(world_box)
		has_box = true
	return merged


func _transform_aabb(box: AABB, transform: Transform3D) -> AABB:
	var result: AABB = AABB(transform * box.position, Vector3.ZERO)
	for index: int in range(8):
		result = result.expand(transform * box.get_endpoint(index))
	return result


func _capture(filename: String, camera_position: Vector3, camera_fov: float) -> void:
	var camera := Camera3D.new()
	camera.fov = camera_fov
	camera.position = camera_position
	root.add_child(camera)
	camera.look_at(Vector3(1.7, 3.35, -5.885))
	camera.make_current()
	root.size = Vector2i(1280, 720)
	for index: int in range(4):
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://_DevTest/screenshots/" + filename + ".png")
	var time: Dictionary = Time.get_time_dict_from_system()
	print("CAPTURE: %s at %02d:%02d:%02d" % [filename, time.hour, time.minute, time.second])
	camera.queue_free()
