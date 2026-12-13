extends SceneTree

## Verify the actual imported surfaces, including bags placed away from the origin.
func _initialize() -> void:
	_run.call_deferred()


## Triangle coordinates in millimetres relative to the fitting's loop seat.
func _surface(node: Node3D, space: Transform3D) -> PackedVector3Array:
	var faces: PackedVector3Array = []
	for child: Node in node.find_children("*", "MeshInstance3D", true, false):
		var part: MeshInstance3D = child as MeshInstance3D
		if part.is_visible_in_tree():
			var local: Transform3D = space * part.global_transform
			faces.append_array(local.scaled(Vector3.ONE * 1000.0) * part.mesh.get_faces())
	return faces


## Return the nearest surface above or below the centre of the loop.
func _hit(faces: PackedVector3Array, direction: Vector3) -> float:
	var nearest: float = INF
	for i: int in range(0, faces.size(), 3):
		var hit: Variant = Geometry3D.segment_intersects_triangle(Vector3.ZERO, direction * 32.0,
			faces[i], faces[i + 1], faces[i + 2])
		if hit is Vector3:
			nearest = minf(nearest, (hit as Vector3).length())
	return nearest


## Test both actual shipment variants on all supported closures.
func _run() -> void:
	var failures: int = 0
	for kind: String in ["duck_bag", "spinner_suitcase", "travel_duffel", "metal_case"]:
		for name: String in ["Padlock", "Seal"]:
			var bag: Suitcase = (load("res://scenes/items/%s.tscn" % kind) as PackedScene).instantiate()
			bag.freeze = true
			bag.position = Vector3(2, 1, -3)
			bag.rotation = Vector3(0.18, 0.72, 0.27)
			root.add_child(bag)
			var lock: BaggageLock = bag.puzzle.get_node("%" + name) as BaggageLock
			# Standalone tests have no sorting operation to configure the shipment.
			bag.puzzle.configure(bag.opening, 3 if name == "Padlock" else 10)
			if not lock.visible or not bag.opening.locks.has(lock):
				printerr("Missing %s on %s" % [name, kind])
				failures += 1
				bag.free()
				continue
			var host: BaggageLock = bag.opening.attachment_host
			if not host:
				host = bag.opening.locks[0]
			var space: Transform3D = lock.global_transform.translated_local(lock.loop_center).affine_inverse()
			var fitting: PackedVector3Array = _surface(lock, space)
			var hardware: PackedVector3Array = _surface(host, space)
			var top: float = _hit(fitting, Vector3.UP)
			var rail: float = _hit(hardware, Vector3.UP)
			var bottom: float = _hit(fitting, Vector3.DOWN)
			var lower: float = _hit(hardware, Vector3.DOWN)
			print("%s %s upper clearance %.3f mm" % [kind, name, top - rail])
			if not host.is_blocked() or top <= rail or bottom <= lower or top - rail > 2.0 or bottom > 30:
				failures += 1
			bag.free()
	print("FIT FAILURES: ", failures)
	quit(1 if failures else 0)
