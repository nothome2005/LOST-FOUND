extends SceneTree

func _init() -> void:
	var bags: Array[String] = [
		"res://assets/3d/baggage/spinner_suitcase/spinner_suitcase.glb",
		"res://assets/3d/baggage/duck_bag/duck_bag.glb",
		"res://assets/3d/baggage/travel_duffel/travel_duffel.glb",
		"res://assets/3d/baggage/metal_case/metal_case.glb",
		"res://assets/3d/baggage/leather_trunk/leather_trunk.glb",
	]
	for path: String in bags:
		print("Bag: ", path.get_file())
		var scn: PackedScene = load(path)
		var bag: Node3D = scn.instantiate()
		for i: int in range(1, 5):
			var slot_name: String = "LootSlot0%d" % i
			var slot_node: Node3D = bag.find_child(slot_name, true, false) as Node3D
			if slot_node != null:
				print("  ", slot_name, " pos=", slot_node.position, " rot=", slot_node.rotation_degrees)
		bag.free()
	quit(0)
