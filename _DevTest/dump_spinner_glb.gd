extends SceneTree

func _initialize() -> void:
	var glb: PackedScene = load("res://assets/3d/baggage/spinner_suitcase/spinner_suitcase.glb")
	var node: Node = glb.instantiate()
	_dump(node, 0)
	node.queue_free()
	quit(0)

func _dump(n: Node, depth: int) -> void:
	var indent: String = "  ".repeat(depth)
	var extra: String = ""
	if n is MeshInstance3D:
		var mi: MeshInstance3D = n as MeshInstance3D
		extra = " (Mesh: %s, surfaces=%d)" % [mi.mesh.resource_name, mi.mesh.get_surface_count()]
	print("%s- %s [%s]%s" % [indent, n.name, n.get_class(), extra])
	for c in n.get_children():
		_dump(c, depth + 1)
