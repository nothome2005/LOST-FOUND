extends SceneTree

const SANDBOX_SCENE: String = "res://_DevTest/_debug_sandbox.tscn"

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	print("==================================================")
	print("TEST: Native Visibility Range LOD on Baggage")
	print("==================================================")

	var bag_scene: PackedScene = load("res://scenes/items/spinner_suitcase_pile.tscn")
	var bag: RigidBody3D = bag_scene.instantiate() as RigidBody3D

	var low_mesh: MeshInstance3D = bag.get_node("Mesh") as MeshInstance3D
	print("Low-poly mesh found: ", low_mesh.name)

	# Configure Low-poly LOD: visible from 2.5m to 20m
	low_mesh.visibility_range_begin = 2.5
	low_mesh.visibility_range_begin_margin = 0.5
	low_mesh.visibility_range_end = 20.0
	low_mesh.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF

	# Add High-poly GLB model: visible from 0m to 2.5m
	var high_glb: PackedScene = load("res://assets/3d/baggage/spinner_suitcase/spinner_suitcase.glb")
	var high_model: Node3D = high_glb.instantiate() as Node3D
	high_model.name = "HighPolyModel"
	bag.add_child(high_model)

	var high_mesh_count: int = 0
	for child: Node in high_model.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = child as MeshInstance3D
		mi.visibility_range_begin = 0.0
		mi.visibility_range_end = 2.5
		mi.visibility_range_end_margin = 0.5
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		high_mesh_count += 1

	print("High-poly meshes configured with Visibility Range (0..2.5m): %d meshes" % high_mesh_count)

	assert(high_mesh_count > 0, "No meshes found in high model!")
	assert(low_mesh.visibility_range_begin == 2.5, "Low mesh begin mismatch!")
	assert(low_mesh.visibility_range_fade_mode == GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF, "Fade mode mismatch!")

	print("Visibility Range LOD Configuration: PASS!")
	bag.queue_free()
	quit(0)
