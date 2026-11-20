extends SceneTree

const BAGS: Array[Dictionary] = [
	{
		"name": "spinner_suitcase",
		"pile": "res://scenes/items/spinner_suitcase_pile.tscn",
		"glb": "res://assets/3d/baggage/spinner_suitcase/spinner_suitcase.glb"
	},
	{
		"name": "duck_bag",
		"pile": "res://scenes/items/duck_bag_pile.tscn",
		"glb": "res://assets/3d/baggage/duck_bag/duck_bag.glb"
	},
	{
		"name": "travel_duffel",
		"pile": "res://scenes/items/travel_duffel_pile.tscn",
		"glb": "res://assets/3d/baggage/travel_duffel/travel_duffel.glb"
	},
	{
		"name": "leather_trunk",
		"pile": "res://scenes/items/leather_trunk_pile.tscn",
		"glb": "res://assets/3d/baggage/leather_trunk/leather_trunk.glb"
	},
	{
		"name": "metal_case",
		"pile": "res://scenes/items/metal_case_pile.tscn",
		"glb": "res://assets/3d/baggage/metal_case/metal_case.glb"
	}
]

func _initialize() -> void:
	print("Checking GLB alignment with Pile meshes...")
	for b in BAGS:
		var pile_scene: PackedScene = load(b["pile"])
		var glb_scene: PackedScene = load(b["glb"])
		var pile_node: Node3D = pile_scene.instantiate() as Node3D
		var glb_node: Node3D = glb_scene.instantiate() as Node3D

		var pile_mesh: MeshInstance3D = pile_node.get_node("Mesh") as MeshInstance3D
		var pile_aabb: AABB = pile_mesh.mesh.get_aabb()

		var glb_aabb: AABB = AABB()
		var first: bool = true
		for child in glb_node.find_children("*", "MeshInstance3D", true, false):
			var mi: MeshInstance3D = child as MeshInstance3D
			var sub_aabb: AABB = mi.transform * mi.mesh.get_aabb()
			if first:
				glb_aabb = sub_aabb
				first = false
			else:
				glb_aabb = glb_aabb.merge(sub_aabb)

		print("[%s]:" % b["name"])
		print("  Pile AABB: %s" % str(pile_aabb))
		print("  GLB  AABB: %s" % str(glb_aabb))
		print("  Size diff: %v" % (glb_aabb.size - pile_aabb.size))
		print("  Pos  diff: %v" % (glb_aabb.position - pile_aabb.position))

		pile_node.queue_free()
		glb_node.queue_free()

	quit(0)
