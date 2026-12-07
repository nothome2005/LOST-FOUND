extends SceneTree


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var lm_probe := LightmapGI.new()
	print("LIGHTMAPGI_HAS_BAKE_METHOD=", lm_probe.has_method("bake"))
	lm_probe.free()

	var packed: PackedScene = load("res://scenes/world/hangar.tscn")
	assert(packed != null, "Failed to load hangar.tscn")
	var hangar: Node3D = packed.instantiate()
	root.add_child(hangar)

	var lm: LightmapGI = hangar.get_node("LightmapGI")
	print("LIGHTMAPGI quality=%d bounces=%d bounce_indirect=%.2f texel_scale=%.2f probes_subdiv=%d supersampling=%s directional=%s interior=%s" % [
		lm.quality, lm.bounces, lm.bounce_indirect_energy, lm.texel_scale,
		lm.generate_probes_subdiv, str(lm.supersampling), str(lm.directional), str(lm.interior)
	])

	var static_with_uv2: int = 0
	var static_without_uv2: int = 0
	var static_with_shadow_mesh: int = 0
	var glazing_ok: int = 0
	var window_opaque_ok: int = 0
	var archive_cage_static: int = 0
	var lamp_fixture_static: int = 0

	var stack: Array[Node] = [hangar]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c: Node in n.get_children():
			stack.append(c)
		if n is MeshInstance3D:
			var mi: MeshInstance3D = n
			var path_str: String = str(hangar.get_path_to(mi))
			var has_uv2: bool = _mesh_has_uv2(mi.mesh)
			if mi.gi_mode == GeometryInstance3D.GI_MODE_STATIC:
				if has_uv2:
					static_with_uv2 += 1
					if mi.mesh is ArrayMesh and (mi.mesh as ArrayMesh).shadow_mesh != null:
						static_with_shadow_mesh += 1
						print("  [ERR] STATIC_WITH_SHADOW_MESH: ", path_str)
				else:
					static_without_uv2 += 1
					print("  [WARN] STATIC_NO_UV2: ", path_str)
			if "RightRear" in path_str or "RightMiddle" in path_str:
				if mi.name.ends_with("Glazing"):
					if mi.gi_mode == GeometryInstance3D.GI_MODE_DISABLED and mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
						glazing_ok += 1
					else:
						print("  [ERR] Bad Glazing node: ", path_str)
				elif mi.gi_mode == GeometryInstance3D.GI_MODE_STATIC and has_uv2:
					window_opaque_ok += 1
			if "ArchiveCage" in path_str and mi.gi_mode == GeometryInstance3D.GI_MODE_STATIC and has_uv2:
				archive_cage_static += 1
			if ("BayLamp" in path_str or "WorkbenchLamp" in path_str or "DeskPendantLamp" in path_str or "WorkbenchDeskLamp" in path_str or "IncomingShelfLamp" in path_str) and mi.gi_mode == GeometryInstance3D.GI_MODE_STATIC:
				lamp_fixture_static += 1

	print("STATIC_MESHES_WITH_UV2=", static_with_uv2)
	print("STATIC_MESHES_WITHOUT_UV2=", static_without_uv2)
	print("STATIC_WITH_SHADOW_MESH=", static_with_shadow_mesh)
	print("WINDOW_OPAQUE_OK=%d WINDOW_GLAZING_OK=%d" % [window_opaque_ok, glazing_ok])
	print("ARCHIVE_CAGE_STATIC_WITH_UV2=%d LAMP_FIXTURE_STATIC=%d" % [archive_cage_static, lamp_fixture_static])

	print("=== LIGHTS IN HANGAR ===")
	var lighting: Node = hangar.get_node("Lighting")
	for c: Node in lighting.get_children():
		if c is Light3D:
			var l: Light3D = c
			print("  %s (%s): bake_mode=%d shadow=%s energy=%.2f" % [l.name, l.get_class(), l.light_bake_mode, str(l.shadow_enabled), l.light_energy])

	hangar.queue_free()
	quit(0)


func _mesh_has_uv2(mesh: Mesh) -> bool:
	if mesh == null:
		return false
	if mesh is PrimitiveMesh:
		return (mesh as PrimitiveMesh).add_uv2
	if mesh is ArrayMesh:
		var am: ArrayMesh = mesh
		if am.get_surface_count() == 0:
			return false
		for s: int in range(am.get_surface_count()):
			var arr: Array = am.surface_get_arrays(s)
			if arr.size() <= Mesh.ARRAY_TEX_UV2 or arr[Mesh.ARRAY_TEX_UV2] == null:
				return false
		return true
	return false
