extends SceneTree

const GLBS: Array[String] = [
	"res://assets/3d/baggage/spinner_suitcase/spinner_suitcase.glb",
	"res://assets/3d/baggage/duck_bag/duck_bag.glb",
	"res://assets/3d/baggage/travel_duffel/travel_duffel.glb",
	"res://assets/3d/baggage/leather_trunk/leather_trunk.glb",
	"res://assets/3d/baggage/metal_case/metal_case.glb",
]

func _initialize() -> void:
	for path in GLBS:
		var scene: PackedScene = load(path)
		var inst: Node = scene.instantiate()
		print("\n=== GLB: ", path.get_file(), " ===")
		_dump_tree(inst, "")
		inst.free()
	quit(0)

func _dump_tree(node: Node, indent: String) -> void:
	var extra: String = ""
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		extra = " (mesh=%s, surfaces=%d)" % [mi.mesh.resource_name if mi.mesh else "none", mi.mesh.get_surface_count() if mi.mesh else 0]
	print(indent, "- ", node.name, " [", node.get_class(), "]", extra)
	for child in node.get_children():
		_dump_tree(child, indent + "  ")
