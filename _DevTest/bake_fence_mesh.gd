extends SceneTree

func _init() -> void:
	var packed: PackedScene = load("res://assets/3d/environment/chainlink_fence/chainlink_fence.glb")
	var instance: Node = packed.instantiate()
	var fence_mesh_node: MeshInstance3D = instance.get_node("ChainlinkFence/ChainlinkFenceMesh")
	var chain_mesh_node: MeshInstance3D = instance.get_node("ChainlinkFence/ChainMesh")
	
	var combined_mesh: ArrayMesh = ArrayMesh.new()
	
	# Append fence_mesh_node surfaces
	for s in range(fence_mesh_node.mesh.get_surface_count()):
		var st: SurfaceTool = SurfaceTool.new()
		st.create_from(fence_mesh_node.mesh, s)
		var mat = fence_mesh_node.get_active_material(s)
		st.set_material(mat)
		st.commit(combined_mesh)
		combined_mesh.surface_set_name(combined_mesh.get_surface_count() - 1, "fence_surf_" + str(s))
		combined_mesh.surface_set_material(combined_mesh.get_surface_count() - 1, mat)
	
	# Append chain_mesh_node surface with its transform pos=(0, 0.1, 0)
	var chain_xform: Transform3D = Transform3D.IDENTITY.translated(chain_mesh_node.position)
	for s in range(chain_mesh_node.mesh.get_surface_count()):
		var st: SurfaceTool = SurfaceTool.new()
		st.create_from(chain_mesh_node.mesh, s)
		# apply transform
		var arrays = chain_mesh_node.mesh.surface_get_arrays(s)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		for i in range(verts.size()):
			verts[i] = chain_xform * verts[i]
		arrays[Mesh.ARRAY_VERTEX] = verts
		var mat = chain_mesh_node.get_active_material(s)
		combined_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		combined_mesh.surface_set_name(combined_mesh.get_surface_count() - 1, "chain_surf_" + str(s))
		combined_mesh.surface_set_material(combined_mesh.get_surface_count() - 1, mat)

	print("Combined surfaces count: ", combined_mesh.get_surface_count())
	for s in range(combined_mesh.get_surface_count()):
		print("  surface ", s, ": name=", combined_mesh.surface_get_name(s), " mat=", combined_mesh.surface_get_material(s))
	
	var err: int = ResourceSaver.save(combined_mesh, "res://assets/3d/environment/chainlink_fence/chainlink_fence_mesh.res")
	print("Saved to assets/3d/environment/chainlink_fence/chainlink_fence_mesh.res, err=", err)
	instance.free()
	quit()
