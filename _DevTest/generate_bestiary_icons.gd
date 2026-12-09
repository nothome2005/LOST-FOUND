extends SceneTree

## One-shot generator for 256x256 transparent Bestiary item thumbnails from .glb models.

const OUTPUT_DIR: String = "res://assets/textures/ui/bestiary"
const ICON_SIZE: int = 256


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var global_dir: String = ProjectSettings.globalize_path(OUTPUT_DIR)
	DirAccess.make_dir_recursive_absolute(global_dir)

	var vp: SubViewport = SubViewport.new()
	vp.size = Vector2i(ICON_SIZE, ICON_SIZE)
	vp.transparent_bg = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.msaa_3d = Viewport.MSAA_4X
	vp.own_world_3d = true
	root.add_child(vp)

	var world_env: WorldEnvironment = WorldEnvironment.new()
	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.88, 0.85, 0.80, 1.0)
	env.ambient_light_energy = 0.85
	world_env.environment = env
	vp.add_child(world_env)

	var key_light: DirectionalLight3D = DirectionalLight3D.new()
	key_light.light_energy = 1.6
	key_light.light_color = Color(1.0, 0.96, 0.90, 1.0)
	key_light.rotation_degrees = Vector3(-42.0, 35.0, 0.0)
	vp.add_child(key_light)

	var fill_light: DirectionalLight3D = DirectionalLight3D.new()
	fill_light.light_energy = 0.65
	fill_light.light_color = Color(0.82, 0.88, 1.0, 1.0)
	fill_light.rotation_degrees = Vector3(20.0, -135.0, 0.0)
	vp.add_child(fill_light)

	var cam: Camera3D = Camera3D.new()
	cam.fov = 28.0
	cam.near = 0.01
	cam.far = 50.0
	vp.add_child(cam)

	var pivot: Node3D = Node3D.new()
	vp.add_child(pivot)

	var all_ids: Array[StringName] = []
	var filter_arg: String = ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--filter="):
			filter_arg = arg.trim_prefix("--filter=")
	if not filter_arg.is_empty():
		for part: String in filter_arg.split(",", false):
			all_ids.append(StringName(part.strip_edges()))
	else:
		all_ids.append_array(FindItemRegistry.ALL_ITEM_IDS)
		all_ids.append_array(FindItemRegistry.SECRET_ITEM_IDS)

	var rendered: int = 0
	for item_id: StringName in all_ids:
		var data: FindItemData = FindItemRegistry.get_item_data(item_id)
		if data == null or data.model_path == "" or not ResourceLoader.exists(data.model_path):
			push_warning("Missing model for item: %s" % String(item_id))
			continue

		var packed: PackedScene = load(data.model_path) as PackedScene
		if packed == null:
			push_warning("Failed to load PackedScene: %s" % data.model_path)
			continue

		for child: Node in pivot.get_children():
			child.queue_free()
		await process_frame

		var inst: Node3D = packed.instantiate() as Node3D
		if inst == null:
			continue
		if data.glass_material != null:
			var glass_mesh: MeshInstance3D = inst.find_child("BottleGlass", true, false) as MeshInstance3D
			if glass_mesh != null:
				glass_mesh.material_override = data.glass_material
		if data.liquid_material != null:
			var liquid_mesh: MeshInstance3D = inst.find_child("BottleLiquid", true, false) as MeshInstance3D
			if liquid_mesh != null:
				liquid_mesh.material_override = data.liquid_material.duplicate() as Material
		if data.shelf_rotation_deg != Vector3.ZERO:
			inst.rotation_degrees = data.shelf_rotation_deg
		elif data.natural_rotation_deg != Vector3.ZERO:
			inst.rotation_degrees = data.natural_rotation_deg
		pivot.add_child(inst)

		await process_frame
		var bounds: AABB = _compute_visual_aabb(inst)
		if bounds.size == Vector3.ZERO:
			bounds = AABB(Vector3(-0.05, -0.05, -0.05), Vector3(0.1, 0.1, 0.1))

		var center: Vector3 = bounds.get_center()
		var radius: float = maxf(bounds.size.length() * 0.5, 0.02)
		var half_fov_rad: float = deg_to_rad(cam.fov * 0.5)
		var dist: float = (radius / sin(half_fov_rad)) * 1.18
		var view_dir: Vector3 = Vector3(0.68, 0.48, 0.92).normalized()
		cam.position = center + view_dir * dist
		cam.look_at(center, Vector3.UP)

		await process_frame
		await process_frame
		await process_frame

		var img: Image = vp.get_texture().get_image()
		if img != null:
			var out_path: String = "%s/%s.png" % [global_dir, String(item_id)]
			img.save_png(out_path)
			rendered += 1

	print("Generated %d bestiary item icons in %s" % [rendered, global_dir])
	vp.queue_free()
	await process_frame
	quit.call_deferred(0)


func _compute_visual_aabb(root_node: Node3D) -> AABB:
	var result: AABB = AABB()
	var has_any: bool = false
	var stack: Array[Node] = [root_node]
	var root_inv: Transform3D = root_node.get_parent().global_transform.affine_inverse() if root_node.get_parent() is Node3D else Transform3D.IDENTITY

	while not stack.is_empty():
		var current: Node = stack.pop_back()
		if current is MeshInstance3D:
			var mi: MeshInstance3D = current as MeshInstance3D
			var local_aabb: AABB = mi.get_aabb()
			if local_aabb.size != Vector3.ZERO:
				var xform: Transform3D = root_inv * mi.global_transform
				var world_aabb: AABB = _transform_aabb(local_aabb, xform)
				if not has_any:
					result = world_aabb
					has_any = true
				else:
					result = result.merge(world_aabb)
		for child: Node in current.get_children():
			stack.append(child)
	return result


func _transform_aabb(aabb: AABB, xform: Transform3D) -> AABB:
	var out: AABB = AABB()
	for i: int in range(8):
		var corner: Vector3 = xform * aabb.get_endpoint(i)
		if i == 0:
			out = AABB(corner, Vector3.ZERO)
		else:
			out = out.expand(corner)
	return out
