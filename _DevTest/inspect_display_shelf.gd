extends SceneTree

func _init() -> void:
	var path := "res://assets/3d/archive/display_shelf/display_shelf.glb"
	var packed: PackedScene = load(path)
	if packed == null:
		print("FAILED to load ", path)
		quit(1)
		return
	var inst: Node = packed.instantiate()
	print("ROOT: ", inst.name, " (", inst.get_class(), ")")
	_print_tree(inst, 1)
	quit(0)

func _print_tree(n: Node, depth: int) -> void:
	var indent := "  ".repeat(depth)
	var extra := ""
	if n is Node3D:
		extra = " pos=" + str(n.position) + " rot=" + str(n.rotation)
	if n is MeshInstance3D and n.mesh != null:
		extra += " aabb=" + str(n.mesh.get_aabb())
	print(indent, n.name, " (", n.get_class(), ")", extra)
	for c in n.get_children():
		_print_tree(c, depth + 1)
