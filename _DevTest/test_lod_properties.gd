extends SceneTree

func _initialize() -> void:
	var mi: MeshInstance3D = MeshInstance3D.new()
	print("visibility_range_begin: ", mi.visibility_range_begin)
	print("visibility_range_end: ", mi.visibility_range_end)
	print("visibility_range_fade_mode: ", mi.visibility_range_fade_mode)

	mi.visibility_range_begin = 0.0
	mi.visibility_range_end = 2.5
	mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF

	print("Configured: begin=%f, end=%f, fade=%d" % [
		mi.visibility_range_begin, mi.visibility_range_end, mi.visibility_range_fade_mode
	])

	var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
	print("MMI visibility_range_begin: ", mmi.visibility_range_begin)
	print("MMI visibility_range_end: ", mmi.visibility_range_end)

	quit(0)
