@tool
extends SceneTree

func _init() -> void:
	print("Building 3D Bird Model...")
	
	var bird_root := Node3D.new()
	bird_root.name = "Bird"
	
	# Materials
	var body_mat := StandardMaterial3D.new()
	body_mat.resource_name = "BirdBody"
	body_mat.albedo_color = Color(0.92, 0.94, 0.95)
	body_mat.roughness = 0.75
	body_mat.cull_mode = BaseMaterial3D.CULL_BACK
	
	var wing_mat := StandardMaterial3D.new()
	wing_mat.resource_name = "BirdWings"
	wing_mat.albedo_color = Color(0.88, 0.90, 0.92)
	wing_mat.roughness = 0.7
	wing_mat.cull_mode = BaseMaterial3D.CULL_DISABLED # Two-sided for clean thin wings
	
	var beak_mat := StandardMaterial3D.new()
	beak_mat.resource_name = "BirdBeak"
	beak_mat.albedo_color = Color(0.95, 0.62, 0.15) # Warm beak yellow-orange
	beak_mat.roughness = 0.6
	
	var tip_mat := StandardMaterial3D.new()
	tip_mat.resource_name = "BirdWingTips"
	tip_mat.albedo_color = Color(0.20, 0.22, 0.25) # Dark gull wingtips
	tip_mat.roughness = 0.7
	tip_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	
	# 1. Build Body Mesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_material(body_mat)
	
	# Helper to add quad (2 triangles)
	var add_quad = func(st_tool: SurfaceTool, p1: Vector3, p2: Vector3, p3: Vector3, p4: Vector3):
		var n1 := (p2 - p1).cross(p3 - p1).normalized()
		st_tool.set_normal(n1)
		st_tool.add_vertex(p1)
		st_tool.add_vertex(p2)
		st_tool.add_vertex(p3)
		var n2 := (p3 - p1).cross(p4 - p1).normalized()
		st_tool.set_normal(n2)
		st_tool.add_vertex(p1)
		st_tool.add_vertex(p3)
		st_tool.add_vertex(p4)

	var add_tri = func(st_tool: SurfaceTool, p1: Vector3, p2: Vector3, p3: Vector3):
		var n := (p2 - p1).cross(p3 - p1).normalized()
		st_tool.set_normal(n)
		st_tool.add_vertex(p1)
		st_tool.add_vertex(p2)
		st_tool.add_vertex(p3)

	# Body vertices
	var b_head_top := Vector3(0.0, 0.035, -0.22)
	var b_head_left := Vector3(-0.03, 0.015, -0.22)
	var b_head_right := Vector3(0.03, 0.015, -0.22)
	var b_head_bottom := Vector3(0.0, -0.015, -0.22)
	
	var b_chest_top := Vector3(0.0, 0.05, -0.05)
	var b_chest_left := Vector3(-0.07, 0.01, -0.05)
	var b_chest_right := Vector3(0.07, 0.01, -0.05)
	var b_chest_bottom := Vector3(0.0, -0.05, -0.05)
	
	var b_waist_top := Vector3(0.0, 0.035, 0.14)
	var b_waist_left := Vector3(-0.05, 0.005, 0.14)
	var b_waist_right := Vector3(0.05, 0.005, 0.14)
	var b_waist_bottom := Vector3(0.0, -0.03, 0.14)
	
	var b_tail_base_top := Vector3(0.0, 0.015, 0.28)
	var b_tail_base_bottom := Vector3(0.0, -0.01, 0.28)
	var b_tail_left := Vector3(-0.08, 0.01, 0.42)
	var b_tail_mid := Vector3(0.0, 0.01, 0.38)
	var b_tail_right := Vector3(0.08, 0.01, 0.42)

	# Head to Chest quads
	add_quad.call(st, b_head_top, b_head_right, b_chest_right, b_chest_top)
	add_quad.call(st, b_head_right, b_head_bottom, b_chest_bottom, b_chest_right)
	add_quad.call(st, b_head_bottom, b_head_left, b_chest_left, b_chest_bottom)
	add_quad.call(st, b_head_left, b_head_top, b_chest_top, b_chest_left)
	
	# Chest to Waist quads
	add_quad.call(st, b_chest_top, b_chest_right, b_waist_right, b_waist_top)
	add_quad.call(st, b_chest_right, b_chest_bottom, b_waist_bottom, b_waist_right)
	add_quad.call(st, b_chest_bottom, b_chest_left, b_waist_left, b_waist_bottom)
	add_quad.call(st, b_chest_left, b_chest_top, b_waist_top, b_waist_left)
	
	# Waist to Tail base
	add_quad.call(st, b_waist_top, b_waist_right, b_tail_base_top, b_tail_base_top) # degenerate tri
	add_tri.call(st, b_waist_top, b_waist_right, b_tail_base_top)
	add_tri.call(st, b_waist_top, b_tail_base_top, b_waist_left)
	add_tri.call(st, b_waist_right, b_waist_bottom, b_tail_base_bottom)
	add_tri.call(st, b_waist_left, b_tail_base_bottom, b_waist_bottom)
	
	# Tail Fan (Flat wedge)
	add_tri.call(st, b_tail_base_top, b_tail_right, b_tail_mid)
	add_tri.call(st, b_tail_base_top, b_tail_mid, b_tail_left)
	# Tail underside
	add_tri.call(st, b_tail_base_top, b_tail_mid, b_tail_right)
	add_tri.call(st, b_tail_base_top, b_tail_left, b_tail_mid)
	
	var body_mesh := ArrayMesh.new()
	st.commit(body_mesh)
	
	# Beak surface on body mesh
	var beak_st := SurfaceTool.new()
	beak_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	beak_st.set_material(beak_mat)
	var b_beak_tip := Vector3(0.0, -0.005, -0.34)
	add_tri.call(beak_st, b_head_top, b_head_right, b_beak_tip)
	add_tri.call(beak_st, b_head_right, b_head_bottom, b_beak_tip)
	add_tri.call(beak_st, b_head_bottom, b_head_left, b_beak_tip)
	add_tri.call(beak_st, b_head_left, b_head_top, b_beak_tip)
	beak_st.commit(body_mesh)
	
	var body_instance := MeshInstance3D.new()
	body_instance.name = "Body"
	body_instance.mesh = body_mesh
	bird_root.add_child(body_instance)
	body_instance.owner = bird_root
	
	# 2. Left Wing (Pivot at left shoulder)
	var left_pivot := Node3D.new()
	left_pivot.name = "LeftWing"
	left_pivot.position = Vector3(-0.07, 0.01, -0.05)
	bird_root.add_child(left_pivot)
	left_pivot.owner = bird_root
	
	var left_st := SurfaceTool.new()
	left_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	left_st.set_material(wing_mat)
	
	var lw_root_front := Vector3(0.0, 0.0, -0.08)
	var lw_root_back := Vector3(0.0, 0.0, 0.10)
	var lw_mid_front := Vector3(-0.28, 0.015, -0.05)
	var lw_mid_back := Vector3(-0.28, -0.005, 0.07)
	
	# Inner wing quad
	add_quad.call(left_st, lw_root_front, lw_mid_front, lw_mid_back, lw_root_back)
	
	var left_mesh := ArrayMesh.new()
	left_st.commit(left_mesh)
	
	# Outer wing tip (dark tip surface)
	var left_tip_st := SurfaceTool.new()
	left_tip_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	left_tip_st.set_material(tip_mat)
	var lw_tip := Vector3(-0.62, 0.03, 0.02)
	add_tri.call(left_tip_st, lw_mid_front, lw_tip, lw_mid_back)
	left_tip_st.commit(left_mesh)
	
	var left_instance := MeshInstance3D.new()
	left_instance.name = "LeftWingMesh"
	left_instance.mesh = left_mesh
	left_pivot.add_child(left_instance)
	left_instance.owner = bird_root

	# 3. Right Wing (Pivot at right shoulder)
	var right_pivot := Node3D.new()
	right_pivot.name = "RightWing"
	right_pivot.position = Vector3(0.07, 0.01, -0.05)
	bird_root.add_child(right_pivot)
	right_pivot.owner = bird_root
	
	var right_st := SurfaceTool.new()
	right_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	right_st.set_material(wing_mat)
	
	var rw_root_front := Vector3(0.0, 0.0, -0.08)
	var rw_root_back := Vector3(0.0, 0.0, 0.10)
	var rw_mid_front := Vector3(0.28, 0.015, -0.05)
	var rw_mid_back := Vector3(0.28, -0.005, 0.07)
	
	# Inner wing quad
	add_quad.call(right_st, rw_root_front, rw_root_back, rw_mid_back, rw_mid_front)
	
	var right_mesh := ArrayMesh.new()
	right_st.commit(right_mesh)
	
	# Outer wing tip (dark tip surface)
	var right_tip_st := SurfaceTool.new()
	right_tip_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	right_tip_st.set_material(tip_mat)
	var rw_tip := Vector3(0.62, 0.03, 0.02)
	add_tri.call(right_tip_st, rw_mid_front, rw_mid_back, rw_tip)
	right_tip_st.commit(right_mesh)
	
	var right_instance := MeshInstance3D.new()
	right_instance.name = "RightWingMesh"
	right_instance.mesh = right_mesh
	right_pivot.add_child(right_instance)
	right_instance.owner = bird_root
	
	# Save GLB
	var out_dir := "res://assets/3d/wildlife/bird"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out_dir + "/src"))
	
	var gltf_doc := GLTFDocument.new()
	var gltf_state := GLTFState.new()
	var err := gltf_doc.append_from_scene(bird_root, gltf_state)
	if err != OK:
		printerr("Failed to append scene to GLTFDocument: ", err)
		quit(1)
		return
		
	var glb_path := out_dir + "/bird.glb"
	err = gltf_doc.write_to_filesystem(gltf_state, ProjectSettings.globalize_path(glb_path))
	if err != OK:
		printerr("Failed to write GLB to ", glb_path, ": ", err)
		quit(1)
		return
		
	print("SUCCESS: Exported bird.glb successfully to ", glb_path)
	quit(0)
