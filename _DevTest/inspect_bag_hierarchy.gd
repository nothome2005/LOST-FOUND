@tool
extends SceneTree

func _init() -> void:
	var bags = [
		"spinner_suitcase",
		"duck_bag",
		"leather_trunk",
		"metal_case",
		"travel_duffel"
	]
	for b in bags:
		var glb_path = "res://assets/3d/baggage/%s/%s.glb" % [b, b]
		var scn: PackedScene = load(glb_path) as PackedScene
		if scn == null:
			continue
		var inst: Node3D = scn.instantiate() as Node3D
		root.add_child(inst)
		print("\n================== ", b, " ==================")
		_print_nodes(inst, "")
		inst.queue_free()
	quit(0)

func _print_nodes(node: Node, indent: String) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		print(indent, node.name, " (MeshInstance3D) pos=", node.position, " rot=", node.rotation, " aabb=", mi.get_aabb())
	else:
		print(indent, node.name, " pos=", node.position, " rot=", node.rotation)
	for child in node.get_children():
		_print_nodes(child, indent + "  ")
