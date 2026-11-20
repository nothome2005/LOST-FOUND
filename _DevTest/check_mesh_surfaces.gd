extends SceneTree

func _initialize() -> void:
	var mesh: Mesh = load("res://resources/meshes/pile/spinner_suitcase_pile.res")
	print("Surface count of spinner_suitcase_pile.res: ", mesh.get_surface_count())
	for s in range(mesh.get_surface_count()):
		print("  Surface %d material: %s" % [s, mesh.surface_get_material(s)])
		print("  Surface %d format: %d" % [s, mesh.surface_get_format(s)])
		var aabb: AABB = mesh.get_aabb()
		print("  Mesh AABB: %s" % str(aabb))

	quit(0)
