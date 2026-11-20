@tool
extends SceneTree

func _init() -> void:
	print("Generating correctly-wound 3D Baggage Tag Mesh...")

	var strap_mat: Material = load("res://resources/materials/baggage/baggage_tag_strap.tres") as Material
	var tag_mat: Material = load("res://resources/materials/baggage/baggage_tag.tres") as Material
	assert(strap_mat != null and tag_mat != null, "Materials must exist")

	var mesh: ArrayMesh = ArrayMesh.new()

	# --- Surface 0: Strap Loop ---
	var loop_st: SurfaceTool = SurfaceTool.new()
	loop_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	loop_st.set_material(strap_mat)

	var strap_w: float = 0.010  # 1 cm wide nylon strap
	var loop_pts: Array[Vector3] = [
		Vector3(0.0, 0.020, -0.01),      # Loop top
		Vector3(0.0, 0.015, 0.020),      # Loop curve
		Vector3(0.0, 0.005, 0.050),      # Strap descent
		Vector3(0.0, 0.000, 0.075),      # Eyelet entry
	]

	for i in range(loop_pts.size() - 1):
		var p0: Vector3 = loop_pts[i]
		var p1: Vector3 = loop_pts[i + 1]
		var v0: Vector3 = p0 + Vector3(-strap_w * 0.5, 0.0, 0.0)
		var v1: Vector3 = p0 + Vector3(strap_w * 0.5, 0.0, 0.0)
		var v2: Vector3 = p1 + Vector3(strap_w * 0.5, 0.0, 0.0)
		var v3: Vector3 = p1 + Vector3(-strap_w * 0.5, 0.0, 0.0)

		var normal: Vector3 = (v1 - v0).cross(v3 - v0).normalized()
		var u0: float = float(i) / float(loop_pts.size())
		var u1: float = float(i + 1) / float(loop_pts.size())

		# Triangle 1 (CCW)
		loop_st.set_normal(normal)
		loop_st.set_uv(Vector2(0.0, u0))
		loop_st.add_vertex(v0)

		loop_st.set_normal(normal)
		loop_st.set_uv(Vector2(0.0, u1))
		loop_st.add_vertex(v3)

		loop_st.set_normal(normal)
		loop_st.set_uv(Vector2(1.0, u1))
		loop_st.add_vertex(v2)

		# Triangle 2 (CCW)
		loop_st.set_normal(normal)
		loop_st.set_uv(Vector2(0.0, u0))
		loop_st.add_vertex(v0)

		loop_st.set_normal(normal)
		loop_st.set_uv(Vector2(1.0, u1))
		loop_st.add_vertex(v2)

		loop_st.set_normal(normal)
		loop_st.set_uv(Vector2(1.0, u0))
		loop_st.add_vertex(v1)

	loop_st.commit(mesh)

	# --- Surface 1: 3D Tag Card Box with CCW Winding ---
	# Width = 7 cm (hw = 0.035), Length = 15 cm (z_start = 0.07, z_end = 0.22)
	var card_st: SurfaceTool = SurfaceTool.new()
	card_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	card_st.set_material(tag_mat)

	var hw: float = 0.036
	var z_start: float = 0.070
	var z_end: float = 0.220
	var ht: float = 0.0025  # 2.5 mm half-thickness (5 mm total)

	# 1. Top face (+Y normal, strictly CCW seen from +Y)
	# Quad: v_bl (-hw, z_end), v_br (hw, z_end), v_tr (hw, z_start), v_tl (-hw, z_start)
	# Tri 1: v_bl -> v_br -> v_tr
	card_st.set_normal(Vector3.UP)
	card_st.set_uv(Vector2(0.0, 1.0))
	card_st.add_vertex(Vector3(-hw, ht, z_end))

	card_st.set_normal(Vector3.UP)
	card_st.set_uv(Vector2(1.0, 1.0))
	card_st.add_vertex(Vector3(hw, ht, z_end))

	card_st.set_normal(Vector3.UP)
	card_st.set_uv(Vector2(1.0, 0.0))
	card_st.add_vertex(Vector3(hw, ht, z_start))

	# Tri 2: v_bl -> v_tr -> v_tl
	card_st.set_normal(Vector3.UP)
	card_st.set_uv(Vector2(0.0, 1.0))
	card_st.add_vertex(Vector3(-hw, ht, z_end))

	card_st.set_normal(Vector3.UP)
	card_st.set_uv(Vector2(1.0, 0.0))
	card_st.add_vertex(Vector3(hw, ht, z_start))

	card_st.set_normal(Vector3.UP)
	card_st.set_uv(Vector2(0.0, 0.0))
	card_st.add_vertex(Vector3(-hw, ht, z_start))

	# 2. Bottom face (-Y normal, strictly CCW seen from -Y)
	# Seen from -Y: v_tl -> v_tr -> v_br
	card_st.set_normal(Vector3.DOWN)
	card_st.set_uv(Vector2(0.0, 0.0))
	card_st.add_vertex(Vector3(-hw, -ht, z_start))

	card_st.set_normal(Vector3.DOWN)
	card_st.set_uv(Vector2(1.0, 0.0))
	card_st.add_vertex(Vector3(hw, -ht, z_start))

	card_st.set_normal(Vector3.DOWN)
	card_st.set_uv(Vector2(1.0, 1.0))
	card_st.add_vertex(Vector3(hw, -ht, z_end))

	# Tri 2: v_tl -> v_br -> v_bl
	card_st.set_normal(Vector3.DOWN)
	card_st.set_uv(Vector2(0.0, 0.0))
	card_st.add_vertex(Vector3(-hw, -ht, z_start))

	card_st.set_normal(Vector3.DOWN)
	card_st.set_uv(Vector2(1.0, 1.0))
	card_st.add_vertex(Vector3(hw, -ht, z_end))

	card_st.set_normal(Vector3.DOWN)
	card_st.set_uv(Vector2(0.0, 1.0))
	card_st.add_vertex(Vector3(-hw, -ht, z_end))

	# 3. Side edges (left, right, bottom, top) with CCW winding
	# Left edge (-X normal): (-hw, ht, z_start) -> (-hw, ht, z_end) -> (-hw, -ht, z_end)
	card_st.set_normal(Vector3.LEFT)
	card_st.set_uv(Vector2(0.02, 0.5))
	card_st.add_vertex(Vector3(-hw, ht, z_start))
	card_st.add_vertex(Vector3(-hw, ht, z_end))
	card_st.add_vertex(Vector3(-hw, -ht, z_end))

	card_st.set_normal(Vector3.LEFT)
	card_st.set_uv(Vector2(0.02, 0.5))
	card_st.add_vertex(Vector3(-hw, ht, z_start))
	card_st.add_vertex(Vector3(-hw, -ht, z_end))
	card_st.add_vertex(Vector3(-hw, -ht, z_start))

	# Right edge (+X normal): (hw, ht, z_end) -> (hw, ht, z_start) -> (hw, -ht, z_start)
	card_st.set_normal(Vector3.RIGHT)
	card_st.set_uv(Vector2(0.98, 0.5))
	card_st.add_vertex(Vector3(hw, ht, z_end))
	card_st.add_vertex(Vector3(hw, ht, z_start))
	card_st.add_vertex(Vector3(hw, -ht, z_start))

	card_st.set_normal(Vector3.RIGHT)
	card_st.set_uv(Vector2(0.98, 0.5))
	card_st.add_vertex(Vector3(hw, ht, z_end))
	card_st.add_vertex(Vector3(hw, -ht, z_start))
	card_st.add_vertex(Vector3(hw, -ht, z_end))

	# Bottom edge (+Z normal): (-hw, ht, z_end) -> (hw, ht, z_end) -> (hw, -ht, z_end)
	card_st.set_normal(Vector3.BACK)
	card_st.set_uv(Vector2(0.5, 0.98))
	card_st.add_vertex(Vector3(-hw, ht, z_end))
	card_st.add_vertex(Vector3(hw, -ht, z_end))
	card_st.add_vertex(Vector3(hw, ht, z_end))

	card_st.set_normal(Vector3.BACK)
	card_st.set_uv(Vector2(0.5, 0.98))
	card_st.add_vertex(Vector3(-hw, ht, z_end))
	card_st.add_vertex(Vector3(-hw, -ht, z_end))
	card_st.add_vertex(Vector3(hw, -ht, z_end))

	card_st.commit(mesh)

	var err: Error = ResourceSaver.save(mesh, "res://resources/meshes/baggage/baggage_tag.res")
	if err == OK:
		print("SUCCESS: Regenerated baggage_tag.res with strict CCW winding (AABB: ", mesh.get_aabb(), ")")
	else:
		printerr("FAIL: Error saving baggage_tag.res: ", err)

	quit(0)
