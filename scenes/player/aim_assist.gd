class_name AimAssist
extends Node3D

## Forgiving luggage targeting: probes physics around the reticle when the thin ray misses.

## Screen-space radii of the probe rings around the reticle center.
@export var ring_radii: PackedFloat32Array = PackedFloat32Array([12.0, 26.0])
## Probe rays cast along each ring.
@export_range(4, 32, 1) var directions: int = 12
## Physics layers the probes may hit: world, luggage and the pile decor.
@export_flags_3d_physics var collision_mask: int = 35

## Returns the luggage hit closest to the screen center, or null when the rings miss.
func probe(reach: float) -> RigidBody3D:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return null
	var center: Vector2 = get_viewport().get_visible_rect().size * 0.5
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var best: RigidBody3D = null
	var best_offset: float = INF
	for radius: float in ring_radii:
		for index: int in range(directions):
			var offset: Vector2 = Vector2.RIGHT.rotated(TAU * index / directions) * radius
			var direction: Vector3 = camera.project_ray_normal(center + offset)
			var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
					camera.global_position, camera.global_position + direction * reach, collision_mask)
			var hit: Dictionary = space.intersect_ray(query)
			if hit.is_empty():
				continue
			var body: RigidBody3D = hit.collider as RigidBody3D
			if body == null or not body.is_in_group("luggage"):
				continue
			if is_instance_valid(body.get("inspection_view")):
				continue
			var screen_offset: float = camera.unproject_position(hit.position).distance_to(center)
			if screen_offset < best_offset:
				best_offset = screen_offset
				best = body
	return best
