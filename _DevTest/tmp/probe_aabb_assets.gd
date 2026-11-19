extends SceneTree


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var paths: Array[String] = [
		"res://assets/3d/baggage/leather_trunk/leather_trunk.glb",
		"res://assets/3d/baggage/duck_bag/duck_bag.glb",
		"res://assets/3d/baggage/metal_case/metal_case.glb",
		"res://assets/3d/baggage/spinner_suitcase/spinner_suitcase.glb",
		"res://assets/3d/baggage/travel_duffel/travel_duffel.glb",
		"res://assets/3d/props/cardboard_box/cardboard_box.glb",
		"res://assets/3d/props/cardboard_box_open/cardboard_box_open.glb",
		"res://assets/3d/props/wooden_pallet/wooden_pallet.glb",
		"res://assets/3d/props/steel_drum/steel_drum.glb",
		"res://assets/3d/archive/archive_cage/archive_cage.glb",
		"res://assets/3d/equipment/baggage_cart/baggage_cart.glb",
	]
	for path: String in paths:
		var root: Node3D = load(path).instantiate()
		var box: AABB = AABB()
		var first: bool = true
		for mesh_instance: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
			var local: AABB = mesh_instance.transform * mesh_instance.get_aabb()
			box = local if first else box.merge(local)
			first = false
		print("%s | pos=%s size=%s" % [path.get_file(), box.position, box.size])
		root.queue_free()
	quit()
