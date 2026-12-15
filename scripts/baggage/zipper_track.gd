class_name ZipperTrack
extends RefCounted

## Handles Curve3D zipper drag projection, directional prompt arrows, and slider/teeth posing.


static func advance_progress(lock: BaggageLock, progress: float, motion: Vector2, camera: Camera3D) -> float:
	if motion.is_zero_approx() or lock.drag_path == null:
		return progress
	var steps: int = clampi(ceili(motion.length() / 5.0), 1, 64)
	var step: Vector2 = motion / float(steps)
	var next: float = progress
	for _sample: int in range(steps):
		var travel: Vector2 = screen_travel(lock, next, camera)
		if travel.length_squared() < 0.001:
			break
		var distance: float = maxf(travel.length(), 1.0)
		next = clampf(next + step.dot(travel.normalized()) / distance, 0.0, 1.0)
		if is_equal_approx(next, 1.0):
			next = 1.0
			break
	return 1.0 if next > 0.999 else next


static func get_drag_prompt(lock: BaggageLock, progress: float, camera: Camera3D) -> String:
	if camera == null:
		return "Drag zipper along the track"
	var direction: Vector2 = screen_travel(lock, progress, camera)
	var arrow: String = "→" if direction.x >= 0.0 else "←"
	if absf(direction.y) > absf(direction.x):
		arrow = "↓" if direction.y >= 0.0 else "↑"
	return "Pull %s  ·  %d%%" % [arrow, floori(progress * 100.0)]


static func screen_travel(lock: BaggageLock, progress: float, camera: Camera3D) -> Vector2:
	var from: float = clampf(progress - 0.01, 0.0, 0.98)
	var length: float = lock.drag_path.get_baked_length()
	var start: Vector3 = lock.to_global(lock.drag_path.sample_baked(from * length))
	var end: Vector3 = lock.to_global(lock.drag_path.sample_baked((from + 0.02) * length))
	return (camera.unproject_position(end) - camera.unproject_position(start)) / 0.02


static func apply_pose(lock: BaggageLock, progress: float) -> void:
	var release_len: float = lock.release_animation.get_animation(&"Release").length
	lock.release_animation.seek(progress * release_len, true)
	for row: MeshInstance3D in lock.zipper_rows:
		row.set_instance_shader_parameter(&"unzip_progress", progress)
	var length: float = lock.drag_path.get_baked_length()
	var distance: float = progress * length
	lock.slider.position = lock.drag_path.sample_baked(distance)
	var row_offset: Vector3 = lock.zipper_slider_row.get_instance_shader_parameter(&"unzip_offset")
	var parking_offset: Vector3 = lock.global_basis.inverse() * (lock.zipper_slider_row.global_basis * row_offset)
	lock.slider.position += parking_offset * smoothstep(0.96, 1.0, progress)
	var start: Vector3 = lock.drag_path.sample_baked(maxf(distance - 0.007, 0.0))
	var end: Vector3 = lock.drag_path.sample_baked(minf(distance + 0.007, length))
	var tangent: Vector3 = start.direction_to(end)
	var outward: Vector3 = Vector3.UP
	match lock.zipper_face:
		BaggageLock.ZipperFace.ROUTE_RIGHT:
			outward = tangent.cross(Vector3.UP)
		BaggageLock.ZipperFace.ROUTE_LEFT:
			outward = Vector3.UP.cross(tangent)
	lock.slider.basis = Basis(outward.cross(tangent), tangent, -outward)
