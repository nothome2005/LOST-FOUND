extends SceneTree

const GLB: String = "res://assets/3d/environment/runway_edge_light/runway_edge_light.glb"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var packed: PackedScene = load(GLB) as PackedScene
	var instance: Node3D = packed.instantiate() as Node3D
	root.add_child(instance)
	print("ROOT %s" % instance.name)
	for node: Node in instance.find_children("*", "", true, false):
		var line: String = "  %s (%s)" % [node.get_path(), node.get_class()]
		if node is MeshInstance3D:
			var geometry: MeshInstance3D = node as MeshInstance3D
			line += " surfaces=%d cast=%d" % [geometry.mesh.get_surface_count(), geometry.cast_shadow]
			for surface: int in range(geometry.mesh.get_surface_count()):
				var material: BaseMaterial3D = geometry.get_active_material(surface) as BaseMaterial3D
				var arrays: Array = geometry.mesh.surface_get_arrays(surface)
				var tris: int = (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
				if material != null:
					line += " | surf%d tris=%d mat=%s emission=%s metallic=%.2f" % [
						surface, tris, material.resource_path.get_file(),
						str(material.emission_enabled), material.metallic]
				else:
					line += " | surf%d tris=%d mat=null" % [surface, tris]
		elif node is Light3D:
			line += " LIGHT!"
		print(line)
	var yard: PackedScene = load("res://scenes/world/hangar_yard.tscn") as PackedScene
	var yard_node: Node3D = yard.instantiate() as Node3D
	root.add_child(yard_node)
	var background: Node3D = yard_node.get_node("Background") as Node3D
	print("BACKGROUND transform=%s" % str(background.transform))
	print("EDGE count=%d" % background.find_children("EdgeLight*", "", true, false).size())
	quit(0)