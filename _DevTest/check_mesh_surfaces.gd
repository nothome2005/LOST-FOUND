@tool
extends SceneTree

func _init() -> void:
	var bag_scenes: Dictionary = {
		"SpinnerSuitcase": "res://scenes/items/spinner_suitcase_pile.tscn",
		"DuckBag": "res://scenes/items/duck_bag_pile.tscn",
		"LeatherTrunk": "res://scenes/items/leather_trunk_pile.tscn",
		"MetalCase": "res://scenes/items/metal_case_pile.tscn",
		"TravelDuffel": "res://scenes/items/travel_duffel_pile.tscn",
	}

	for name: String in bag_scenes:
		var scene: PackedScene = load(bag_scenes[name]) as PackedScene
		var bag: RigidBody3D = scene.instantiate() as RigidBody3D
		root.add_child(bag)
		await process_frame

		var mesh_inst: MeshInstance3D = bag.get_node("%Mesh") as MeshInstance3D
		var aabb: AABB = mesh_inst.get_aabb()
		var mesh_top_y: float = mesh_inst.position.y + aabb.position.y + aabb.size.y
		var mesh_front_z: float = mesh_inst.position.z + aabb.position.z # min z
		var mount_lid: Marker3D = bag.get_node("%TagMountLid") as Marker3D
		var mount_handle: Marker3D = bag.get_node("%TagMountHandle") as Marker3D

		print("\n=== ", name, " ===")
		print("  Mesh AABB: pos=", aabb.position, " size=", aabb.size)
		print("  Mesh Top Y: ", mesh_top_y)
		print("  TagMountLid Y: ", mount_lid.position.y, " (diff: ", mount_lid.position.y - mesh_top_y, ")")
		print("  TagMountHandle: pos=", mount_handle.position, " Mesh Min Z=", mesh_front_z)

		bag.queue_free()

	quit(0)
