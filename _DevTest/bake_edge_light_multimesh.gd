extends SceneTree

## Collapses the 38 runway edge light instances in hangar_yard into one MultiMesh
## resource, preserving each fixture's pose and the GLB's four surfaces.
##
## Run: godot --headless --path . --script res://_DevTest/bake_edge_light_multimesh.gd

const YARD: String = "res://scenes/world/hangar_yard.tscn"
const GLB: String = "res://assets/3d/environment/runway_edge_light/runway_edge_light.glb"
const OUTPUT: String = "res://resources/meshes/yard_edge_lights.res"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var yard: Node3D = (load(YARD) as PackedScene).instantiate() as Node3D
	root.add_child(yard)
	var background: Node3D = yard.get_node("Background") as Node3D
	var fixtures: Array[Node3D] = []
	for node: Node in background.find_children("EdgeLight*", "Node3D", true, false):
		fixtures.append(node as Node3D)
	fixtures.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.name < b.name)

	var glb: Node3D = (load(GLB) as PackedScene).instantiate() as Node3D
	root.add_child(glb)
	var geometry: MeshInstance3D = glb.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D

	var multimesh: MultiMesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = geometry.mesh
	multimesh.instance_count = fixtures.size()
	for index: int in range(fixtures.size()):
		multimesh.set_instance_transform(index, fixtures[index].transform)

	if ResourceSaver.save(multimesh, OUTPUT) != OK:
		printerr("FAIL: could not save %s" % OUTPUT)
		quit(1)
		return
	print("EDGE LIGHT MULTIMESH: %d instances, %d surfaces, saved %s"
			% [fixtures.size(), geometry.mesh.get_surface_count(), OUTPUT])
	quit(0)