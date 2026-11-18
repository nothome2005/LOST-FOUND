extends SceneTree

## Read-only imported baggage bounds and workbench clearance diagnostic.

const BAG_NAMES: Array[String] = [
	"duck_bag", "travel_duffel", "metal_case", "leather_trunk", "spinner_suitcase"
]
const SLOT: Vector3 = Vector3(0.16, 0.916, 0.057)
const SAMPLE_COUNT: int = 120


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var hangar: Node3D = load("res://scenes/world/hangar.tscn").instantiate() as Node3D
	root.add_child(hangar)
	var bench: Node3D = hangar.get_node("Equipment/Workbench") as Node3D
	# Apply the requested orientation only to this diagnostic instance.
	bench.rotation = Vector3(0.0, PI / 2.0, 0.0)
	print("BENCH_GLOBAL ", bench.global_transform, " SLOT_WORLD ", bench.to_global(SLOT))
	var obstacles: Dictionary[String, AABB] = {}
	for obstacle_path: String in [
		"Equipment/Workbench/BodyCollision", "Equipment/Workbench/MatCollision",
		"Equipment/Workbench/RearStopCollision", "Architecture/Walls/RightCollision"
	]:
		var collider: CollisionShape3D = hangar.get_node(obstacle_path) as CollisionShape3D
		var box: BoxShape3D = collider.shape as BoxShape3D
		var local_box: AABB = AABB(-box.size * 0.5, box.size)
		var bench_box: AABB = (bench.global_transform.affine_inverse() * collider.global_transform) * local_box
		if collider.name == &"RightCollision":
			print("WALL_GLOBAL ", collider.global_transform, " WALL_CENTER_IN_BENCH ", bench.to_local(collider.global_position), " BOX_CENTER_IN_BENCH ", bench_box.get_center())
		obstacles[String(collider.name)] = bench_box
		_print_bounds("OBSTACLE " + String(collider.name), bench_box)
	for bag_name: String in BAG_NAMES:
		var bag: Node3D = load("res://scenes/baggage/%s.tscn" % bag_name).instantiate() as Node3D
		root.add_child(bag)
		var meshes: Array[MeshInstance3D] = []
		_collect_meshes_and_paths(bag, bag, meshes)
		var player: AnimationPlayer = bag.get_node("Model/AnimationPlayer") as AnimationPlayer
		print("BAG ", bag_name, " meshes=", meshes.size(), " animations=", player.get_animation_list())
		_print_bounds("CLOSED default", _bounds(bag, meshes))
		assert(player.has_animation("Open"), "Expected imported Open clip")
		var clip: Animation = player.get_animation("Open")
		print("OPEN_LENGTH ", clip.length)
		player.play("Open")
		player.seek(0.0, true)
		player.advance(0.0)
		_print_bounds("CLOSED Open@0", _bounds(bag, meshes))
		player.seek(clip.length, true)
		player.advance(0.0)
		_print_bounds("OPEN final", _bounds(bag, meshes))
		for yaw: float in [0.0, PI, PI / 2.0, -PI / 2.0]:
			var placement: Transform3D = Transform3D(Basis(Vector3.UP, yaw), SLOT)
			_print_bounds("PLACED yaw=%.1f" % rad_to_deg(yaw), placement * _bounds(bag, meshes))
			var hits: Dictionary[String, String] = {}
			var sweep: AABB
			for sample: int in range(SAMPLE_COUNT + 1):
				var time: float = clip.length * float(sample) / float(SAMPLE_COUNT)
				player.play("Open")
				player.seek(time, true)
				player.advance(0.0)
				var frame: AABB = placement * _bounds(bag, meshes)
				sweep = frame if sample == 0 else sweep.merge(frame)
				for mesh: MeshInstance3D in meshes:
					var mesh_box: AABB = (placement * bag.global_transform.affine_inverse() * mesh.global_transform) * mesh.get_aabb()
					for obstacle: String in obstacles:
						if mesh_box.intersects(obstacles[obstacle]) and not hits.has(obstacle):
							hits[obstacle] = "t=%.4f mesh=%s" % [time, bag.get_path_to(mesh)]
			_print_bounds("SWEEP yaw=%.1f" % rad_to_deg(yaw), sweep)
			print("MESH_AABB_HITS yaw=", rad_to_deg(yaw), " ", hits)
		bag.free()
	hangar.free()
	quit()


func _collect_meshes_and_paths(node: Node, bag: Node3D, meshes: Array[MeshInstance3D]) -> void:
	if node is MeshInstance3D:
		var mesh: MeshInstance3D = node as MeshInstance3D
		if mesh.mesh != null:
			meshes.append(mesh)
			if mesh.skin != null:
				print("SKIN_WARNING ", bag.get_path_to(mesh))
	if String(node.name) in ["PullTab", "Dial01", "Dial02", "Dial03"]:
		print("REFERENCE ", bag.name, " ", bag.get_path_to(node))
	for child: Node in node.get_children():
		_collect_meshes_and_paths(child, bag, meshes)


func _bounds(bag: Node3D, meshes: Array[MeshInstance3D]) -> AABB:
	assert(not meshes.is_empty(), "No mesh geometry")
	var inverse: Transform3D = bag.global_transform.affine_inverse()
	var result: AABB
	for index: int in meshes.size():
		var mesh: MeshInstance3D = meshes[index]
		var box: AABB = (inverse * mesh.global_transform) * mesh.get_aabb()
		result = box if index == 0 else result.merge(box)
	return result


func _print_bounds(label: String, box: AABB) -> void:
	print(label, " min=", _vector(box.position), " max=", _vector(box.end),
		" center=", _vector(box.get_center()), " size=", _vector(box.size))


func _vector(value: Vector3) -> String:
	return "(%.6f,%.6f,%.6f)" % [value.x, value.y, value.z]
