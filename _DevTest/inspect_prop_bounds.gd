extends SceneTree
## Prints world-space AABB of each new yard prop by accumulating parent transforms.

const PROPS: Array[String] = [
	"res://assets/3d/props/cable_reel/cable_reel.glb",
	"res://assets/3d/props/tyre_stack/tyre_stack.glb",
	"res://assets/3d/props/wheel_chocks/wheel_chocks.glb",
	"res://assets/3d/props/jersey_barrier/jersey_barrier.glb",
	"res://assets/3d/props/fence_sign/fence_sign.glb",
	"res://assets/3d/props/baggage_tug/baggage_tug.glb",
]


func world_xform(node: Node3D) -> Transform3D:
	var acc: Transform3D = node.transform
	var parent: Node = node.get_parent()
	while parent is Node3D:
		acc = (parent as Node3D).transform * acc
		parent = parent.get_parent()
	return acc


func _init() -> void:
	for path: String in PROPS:
		var packed: PackedScene = load(path)
		var instance: Node3D = packed.instantiate()
		var bounds: AABB = AABB()
		var first: bool = true
		var stack: Array[Node] = [instance]
		while stack.size() > 0:
			var node: Node = stack.pop_back()
			if node is MeshInstance3D:
				var mesh_instance: MeshInstance3D = node
				var box: AABB = world_xform(mesh_instance) * mesh_instance.get_aabb()
				bounds = box if first else bounds.merge(box)
				first = false
			stack.append_array(node.get_children())
		print(path.get_file(), " pos=", bounds.position, " size=", bounds.size)
		instance.free()
	quit()