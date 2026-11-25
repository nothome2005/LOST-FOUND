@tool
extends SceneTree

## Generates two 3D luggage tag meshes using Strict CCW winding:
##   1. res://resources/meshes/baggage/baggage_tag.res
##      Hanging luggage tag with a closed 3D strap collar wrapping around local X axis at (0, 0, 0)
##      (inner radius 0.0144m fits 0.013m handle grips and CarryStrap), tapering into the card eyelet.
##   2. res://resources/meshes/baggage/baggage_tag_flat.res
##      Thin loop-free adhesive airline/luggage label centered at (0, 0, 0) for flush placement on lids.


func _init() -> void:
	var strap_mat: Material = load("res://resources/materials/baggage/baggage_tag_strap.tres") as Material
	var tag_mat: Material = load("res://resources/materials/baggage/baggage_tag.tres") as Material
	if strap_mat == null or tag_mat == null:
		printerr("FAIL: Required materials missing")
		quit(1)
		return

	var hanging_mesh: ArrayMesh = _build_hanging_mesh(strap_mat, tag_mat)
	var err_hang: Error = ResourceSaver.save(hanging_mesh, "res://resources/meshes/baggage/baggage_tag.res")
	if err_hang == OK:
		print("SUCCESS: Saved baggage_tag.res (AABB: ", hanging_mesh.get_aabb(), ")")
	else:
		printerr("FAIL: Saving baggage_tag.res returned ", err_hang)

	var flat_mesh: ArrayMesh = _build_flat_mesh(tag_mat)
	var err_flat: Error = ResourceSaver.save(flat_mesh, "res://resources/meshes/baggage/baggage_tag_flat.res")
	if err_flat == OK:
		print("SUCCESS: Saved baggage_tag_flat.res (AABB: ", flat_mesh.get_aabb(), ")")
	else:
		printerr("FAIL: Saving baggage_tag_flat.res returned ", err_flat)

	quit(0 if (err_hang == OK and err_flat == OK) else 1)


func _build_hanging_mesh(strap_mat: Material, tag_mat: Material) -> ArrayMesh:
	var mesh: ArrayMesh = ArrayMesh.new()

	# --- Surface 0: Closed 3D Loop Collar around local X-axis at (0,0,0) -> pinched neck to eyelet ---
	var loop_st: SurfaceTool = SurfaceTool.new()
	loop_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	loop_st.set_material(strap_mat)

	var r_loop: float = 0.0156      # Centerline radius of collar around handle bar (r=0.013)
	var z_start: float = 0.021
	var z_end: float = 0.089        # Card length = 6.8 cm -> hangs cleanly below handle
	var hw: float = 0.019           # Card width = 3.8 cm
	var ht: float = 0.0009          # Card thickness = 1.8 mm
	# Eyelet hole sits at v = 68 / 1024 = 0.0664 of card length
	var z_eyelet: float = z_start + 0.0664 * (z_end - z_start)

	# Build continuous closed spine points in (Y, Z) from front eyelet entry -> loop wrap -> back eyelet entry
	var spine: Array[Vector3] = []
	var half_widths: Array[float] = []
	var half_thick: Array[float] = []

	# Pinch front half coming out of eyelet toward loop collar (+Y side)
	spine.append(Vector3(0.0, 0.0012, z_eyelet))
	half_widths.append(0.0020)
	half_thick.append(0.0008)

	spine.append(Vector3(0.0, 0.0038, 0.019))
	half_widths.append(0.0024)
	half_thick.append(0.0009)

	# Collar arc wrapping smoothly from theta = 26° -> 334° around (0,0,0) in (Y, Z)
	var arc_steps: int = 16
	var a0: float = deg_to_rad(26.0)
	var a1: float = deg_to_rad(334.0)
	for i in range(arc_steps + 1):
		var t: float = float(i) / float(arc_steps)
		var theta: float = lerpf(a0, a1, t)
		spine.append(Vector3(0.0, r_loop * sin(theta), r_loop * cos(theta)))
		half_widths.append(0.0028)
		half_thick.append(0.0010)

	# Pinch back half returning into eyelet (-Y side)
	spine.append(Vector3(0.0, -0.0038, 0.019))
	half_widths.append(0.0024)
	half_thick.append(0.0009)

	spine.append(Vector3(0.0, -0.0012, z_eyelet))
	half_widths.append(0.0020)
	half_thick.append(0.0008)

	_extrude_ribbon_tube(loop_st, spine, half_widths, half_thick)
	loop_st.commit(mesh)

	# --- Surface 1: Double-sided Tag Card with matching UV edges ---
	var card_st: SurfaceTool = SurfaceTool.new()
	card_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	card_st.set_material(tag_mat)
	_append_card_box(card_st, hw, z_start, z_end, ht, true)
	card_st.commit(mesh)

	return mesh


func _build_flat_mesh(tag_mat: Material) -> ArrayMesh:
	var mesh: ArrayMesh = ArrayMesh.new()
	var card_st: SurfaceTool = SurfaceTool.new()
	card_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	card_st.set_material(tag_mat)

	# Centered on X/Z so placement & lid rotation stay centered on flat panels/channels
	var hw: float = 0.0185   # 3.7 cm wide (fits inside spinner 5.05cm channels & metal_case 5.0cm front lip)
	var hl: float = 0.040    # 8.0 cm long
	var ht: float = 0.00045  # Subtle ~0.9 mm printed label height sitting flush above y=0
	_append_card_box(card_st, hw, -hl, hl, ht, false)
	card_st.commit(mesh)
	return mesh


func _extrude_ribbon_tube(
	st: SurfaceTool,
	spine: Array[Vector3],
	half_w: Array[float],
	half_t: Array[float]
) -> void:
	# Extrudes a 4-sided rectangular strap tube around the spine in the YZ plane (width along X).
	var rings: Array[Array] = []
	for i in range(spine.size()):
		var p: Vector3 = spine[i]
		var tangent: Vector3
		if i == 0:
			tangent = (spine[1] - spine[0]).normalized()
		elif i == spine.size() - 1:
			tangent = (spine[i] - spine[i - 1]).normalized()
		else:
			tangent = (spine[i + 1] - spine[i - 1]).normalized()
		var n_out: Vector3 = Vector3.RIGHT.cross(tangent).normalized()
		var w: float = half_w[i]
		var t_val: float = half_t[i]
		# Four corners around spine[i] (ring walks CW when viewed along -tangent)
		var ring: Array[Vector3] = [
			p + Vector3(w, 0.0, 0.0) + n_out * t_val,
			p + Vector3(-w, 0.0, 0.0) + n_out * t_val,
			p + Vector3(-w, 0.0, 0.0) - n_out * t_val,
			p + Vector3(w, 0.0, 0.0) - n_out * t_val,
		]
		rings.append(ring)

	for i in range(rings.size() - 1):
		var r0: Array = rings[i]
		var r1: Array = rings[i + 1]
		var v0: float = float(i) / float(rings.size() - 1)
		var v1: float = float(i + 1) / float(rings.size() - 1)
		for side in range(4):
			var next_s: int = (side + 1) % 4
			var a: Vector3 = r0[side]
			var b: Vector3 = r0[next_s]
			var c: Vector3 = r1[next_s]
			var d: Vector3 = r1[side]
			var u0: float = float(side) * 0.25
			var u1: float = float(side + 1) * 0.25
			_emit_quad_cw(st, a, b, c, d, Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v1))

	# Cap ends cleanly (CW outward from spine ends)
	var first_r: Array = rings[0]
	_emit_quad_cw(st, first_r[0], first_r[3], first_r[2], first_r[1], Vector2.ZERO, Vector2(1, 0), Vector2(1, 1), Vector2(0, 1))
	var last_r: Array = rings[-1]
	_emit_quad_cw(st, last_r[0], last_r[1], last_r[2], last_r[3], Vector2.ZERO, Vector2(1, 0), Vector2(1, 1), Vector2(0, 1))


func _append_card_box(
	st: SurfaceTool,
	hw: float,
	z_start: float,
	z_end: float,
	ht: float,
	include_bottom: bool
) -> void:
	# Flush stickers sit with bottom at y=0, top at y=2*ht; hanging cards sit centered at y ∈ [-ht, +ht].
	var y_top: float = ht if include_bottom else ht * 2.0
	var y_bot: float = -ht if include_bottom else 0.0

	# Top face (+Y normal, Godot CW seen from +Y)
	_emit_quad_cw(
		st,
		Vector3(-hw, y_top, z_end),
		Vector3(-hw, y_top, z_start),
		Vector3(hw, y_top, z_start),
		Vector3(hw, y_top, z_end),
		Vector2(0.0, 1.0),
		Vector2(0.0, 0.0),
		Vector2(1.0, 0.0),
		Vector2(1.0, 1.0)
	)

	if include_bottom:
		# Bottom face (-Y normal, Godot CW seen from -Y, readable upright without mirroring)
		_emit_quad_cw(
			st,
			Vector3(hw, y_bot, z_end),
			Vector3(hw, y_bot, z_start),
			Vector3(-hw, y_bot, z_start),
			Vector3(-hw, y_bot, z_end),
			Vector2(0.0, 1.0),
			Vector2(0.0, 0.0),
			Vector2(1.0, 0.0),
			Vector2(1.0, 1.0)
		)

	# Subdivided left/right edges so Tag 5's transparent bottom gets alpha-clipped accurately along Z
	var strips: int = 8
	for s in range(strips):
		var t0: float = float(s) / float(strips)
		var t1: float = float(s + 1) / float(strips)
		var za: float = lerpf(z_start, z_end, t0)
		var zb: float = lerpf(z_start, z_end, t1)

		# Left edge (-X normal)
		_emit_quad_cw(
			st,
			Vector3(-hw, y_top, za),
			Vector3(-hw, y_top, zb),
			Vector3(-hw, y_bot, zb),
			Vector3(-hw, y_bot, za),
			Vector2(0.08, t0),
			Vector2(0.08, t1),
			Vector2(0.08, t1),
			Vector2(0.08, t0)
		)
		# Right edge (+X normal)
		_emit_quad_cw(
			st,
			Vector3(hw, y_top, zb),
			Vector3(hw, y_top, za),
			Vector3(hw, y_bot, za),
			Vector3(hw, y_bot, zb),
			Vector2(0.92, t1),
			Vector2(0.92, t0),
			Vector2(0.92, t0),
			Vector2(0.92, t1)
		)

	# Bottom edge (+Z normal; transparent on Tag 5 so alpha scissor hides it automatically)
	_emit_quad_cw(
		st,
		Vector3(-hw, y_top, z_end),
		Vector3(hw, y_top, z_end),
		Vector3(hw, y_bot, z_end),
		Vector3(-hw, y_bot, z_end),
		Vector2(0.15, 0.96),
		Vector2(0.85, 0.96),
		Vector2(0.85, 0.96),
		Vector2(0.15, 0.96)
	)


func _emit_quad_cw(
	st: SurfaceTool,
	p0: Vector3,
	p1: Vector3,
	p2: Vector3,
	p3: Vector3,
	uv0: Vector2,
	uv1: Vector2,
	uv2: Vector2,
	uv3: Vector2
) -> void:
	# Godot front faces are CW viewed from outside -> outward normal is (p2 - p0) x (p1 - p0).
	var n: Vector3 = (p2 - p0).cross(p1 - p0).normalized()
	st.set_normal(n)
	st.set_uv(uv0)
	st.add_vertex(p0)
	st.set_uv(uv1)
	st.add_vertex(p1)
	st.set_uv(uv2)
	st.add_vertex(p2)

	st.set_normal(n)
	st.set_uv(uv0)
	st.add_vertex(p0)
	st.set_uv(uv2)
	st.add_vertex(p2)
	st.set_uv(uv3)
	st.add_vertex(p3)
