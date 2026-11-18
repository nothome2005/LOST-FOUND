extends SceneTree

## Read-only diagnostic: compares luggage body colliders with their visual meshes.

const TYPES: Dictionary[String, String] = {
	"spinner": "res://scenes/items/spinner_suitcase.tscn",
	"duck": "res://scenes/items/duck_bag.tscn",
	"trunk": "res://scenes/items/leather_trunk.tscn",
	"metal": "res://scenes/items/metal_case.tscn",
	"duffel": "res://scenes/items/travel_duffel.tscn",
}

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	for key: String in TYPES:
		var scene: PackedScene = load(TYPES[key])
		var bag: Node3D = scene.instantiate()
		root.add_child(bag)
		await process_frame
		var visual: AABB = _visual_bounds(bag)
		var collider: AABB = _collider_bounds(bag)
		print("%s: visual %s .. %s" % [key, visual.position, visual.end])
		print("%s: collider %s .. %s" % [key, collider.position, collider.end])
		bag.queue_free()
	await process_frame
	quit(0)

func _visual_bounds(bag: Node3D) -> AABB:
	var to_bag: Transform3D = bag.global_transform.affine_inverse()
	var bounds: AABB
	var measured: bool = false
	for node: Node in bag.find_children("*", "MeshInstance3D", true, false):
		var mesh: MeshInstance3D = node
		if not mesh.is_visible_in_tree():
			continue
		var box: AABB = to_bag * mesh.global_transform * mesh.get_aabb()
		bounds = box if not measured else bounds.merge(box)
		measured = true
	return bounds

func _collider_bounds(bag: Node3D) -> AABB:
	var to_bag: Transform3D = bag.global_transform.affine_inverse()
	var bounds: AABB
	var measured: bool = false
	for node: Node in bag.find_children("*", "CollisionShape3D", true, false):
		var collider: CollisionShape3D = node
		var box_shape: BoxShape3D = collider.shape as BoxShape3D
		if box_shape == null:
			continue
		var box: AABB = to_bag * collider.global_transform * AABB(-box_shape.size * 0.5, box_shape.size)
		bounds = box if not measured else bounds.merge(box)
		measured = true
	return bounds
