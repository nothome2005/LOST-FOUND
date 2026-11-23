class_name Notebook3DViewport
extends Node3D

## Forwards mouse events from 3D space into 2D SubViewport on the notebook page.

@export var camera: Camera3D
@export var sub_viewport: SubViewport
@export var notebook_area: Area3D
@export var page_mesh_instance: MeshInstance3D

@export var page_width: float = 0.56
@export var page_height: float = 0.78

var _is_mouse_over: bool = false
var _page_surface_index: int = 2
var _viewport_material: StandardMaterial3D

func _ready() -> void:
	if page_mesh_instance == null and get_parent() != null:
		page_mesh_instance = get_parent().find_child("PageSurface", true, false) as MeshInstance3D
		if page_mesh_instance == null:
			page_mesh_instance = get_parent().find_child("*Mesh*", true, false) as MeshInstance3D
	_setup_viewport_texture()

func _setup_viewport_texture() -> void:
	if page_mesh_instance == null or sub_viewport == null:
		return
	
	_viewport_material = StandardMaterial3D.new()
	_viewport_material.albedo_texture = sub_viewport.get_texture()
	_viewport_material.shading_mode = BaseMaterial3D.SHADING_MODE_PER_PIXEL
	_viewport_material.roughness = 0.88
	_viewport_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	_viewport_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	var target_surf: int = 0
	var mesh = page_mesh_instance.mesh
	if mesh != null:
		for i in range(mesh.get_surface_count()):
			var mat = mesh.surface_get_material(i)
			if mat != null and ("Page" in mat.resource_name or "NotebookPage" in mat.resource_name):
				target_surf = i
				break
	page_mesh_instance.set_surface_override_material(target_surf, _viewport_material)

func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventMouse):
		return
	if camera == null or sub_viewport == null or notebook_area == null:
		return

	var mouse_event: InputEventMouse = event as InputEventMouse
	var ray_origin: Vector3 = camera.project_ray_origin(mouse_event.position)
	var ray_dir: Vector3 = camera.project_ray_normal(mouse_event.position)
	var ray_end: Vector3 = ray_origin + ray_dir * 12.0

	var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(ray_origin, ray_end)
	query.collide_with_areas = true
	query.collide_with_bodies = false

	var result: Dictionary = space_state.intersect_ray(query)
	if result.has("collider") and result.collider == notebook_area:
		_is_mouse_over = true
		var hit_pos: Vector3 = result.position
		var local_pos: Vector3 = notebook_area.global_transform.affine_inverse() * hit_pos

		# Map from page local coordinates to UV (0..1)
		var u: float = clamp((local_pos.x + page_width * 0.5) / page_width, 0.0, 1.0)
		var v: float = clamp(1.0 - ((local_pos.y + page_height * 0.5) / page_height), 0.0, 1.0)

		var vp_size: Vector2 = Vector2(sub_viewport.size)
		var vp_pos: Vector2 = Vector2(u * vp_size.x, v * vp_size.y)

		if event is InputEventMouseMotion:
			var motion: InputEventMouseMotion = event.duplicate() as InputEventMouseMotion
			motion.position = vp_pos
			motion.global_position = vp_pos
			sub_viewport.push_input(motion)
		elif event is InputEventMouseButton:
			var btn: InputEventMouseButton = event.duplicate() as InputEventMouseButton
			btn.position = vp_pos
			btn.global_position = vp_pos
			sub_viewport.push_input(btn)
	else:
		if _is_mouse_over:
			_is_mouse_over = false
			# Reset cursor position outside viewport
			var motion: InputEventMouseMotion = InputEventMouseMotion.new()
			motion.position = Vector2(-1000, -1000)
			motion.global_position = Vector2(-1000, -1000)
			sub_viewport.push_input(motion)
