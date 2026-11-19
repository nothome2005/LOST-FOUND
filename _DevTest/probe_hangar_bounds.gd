extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var world: Node3D = load("res://scenes/world/main.tscn").instantiate()
	root.add_child(world)
	await physics_frame
	await physics_frame
	var yard: Node3D = world.get_node("Yard")
	var he: Node3D = yard.get_node("HangarExterior")
	var aabb := AABB()
	var first := true
	for child: Node in he.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = child as MeshInstance3D
		if mi.mesh == null:
			continue
		var box: AABB = mi.global_transform * mi.get_aabb()
		aabb = box if first else aabb.merge(box)
		first = false
	print("HANGAR AABB pos", aabb.position, "end", aabb.end)
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(Vector3(12, 1.7, 12), Vector3(18, 1.5, 10.5))
	var hit: Dictionary = world.get_world_3d().direct_space_state.intersect_ray(q)
	print("player view ray collider: ", hit.get("collider"))
	var q2: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(Vector3(12, 1.7, 12), Vector3(12, 1.7, 30))
	var hit2: Dictionary = world.get_world_3d().direct_space_state.intersect_ray(q2)
	print("north ray collider: ", hit2.get("collider"))
	quit(0)
