extends SceneTree

const PILE_SCENES: Array[String] = [
	"res://scenes/items/spinner_suitcase_pile.tscn",
	"res://scenes/items/duck_bag_pile.tscn",
	"res://scenes/items/travel_duffel_pile.tscn",
	"res://scenes/items/leather_trunk_pile.tscn",
	"res://scenes/items/metal_case_pile.tscn",
]

const GLBS: Array[String] = [
	"res://assets/3d/baggage/spinner_suitcase/spinner_suitcase.glb",
	"res://assets/3d/baggage/duck_bag/duck_bag.glb",
	"res://assets/3d/baggage/travel_duffel/travel_duffel.glb",
	"res://assets/3d/baggage/leather_trunk/leather_trunk.glb",
	"res://assets/3d/baggage/metal_case/metal_case.glb",
]

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	print("==================================================")
	print("TEST: Verifying All 5 Baggage LOD Pipelines")
	print("==================================================")

	for i in range(PILE_SCENES.size()):
		var p_path: String = PILE_SCENES[i]
		var pile_res: PackedScene = load(p_path)

		var bag: PileBag = pile_res.instantiate() as PileBag
		root.add_child(bag)

		var low_mesh: MeshInstance3D = bag.get_node("Mesh") as MeshInstance3D
		var high_model: Node = bag.get_node_or_null("HighPolyModel")

		print("[%d] %s:" % [i, bag.display_name])
		print("  Low mesh begin=%f, end=%f, fade=%d" % [
			low_mesh.visibility_range_begin, low_mesh.visibility_range_end, low_mesh.visibility_range_fade_mode
		])
		assert(high_model != null, "HighPolyModel was not created!")
		var high_meshes: Array[Node] = high_model.find_children("*", "GeometryInstance3D", true, false)
		print("  High-poly geometry count: %d" % high_meshes.size())
		assert(high_meshes.size() > 0, "No high-poly meshes found!")

		var first_gi: GeometryInstance3D = high_meshes[0] as GeometryInstance3D
		print("  High mesh begin=%f, end=%f, fade=%d" % [
			first_gi.visibility_range_begin, first_gi.visibility_range_end, first_gi.visibility_range_fade_mode
		])

		assert(first_gi.visibility_range_begin == 0.0, "High begin mismatch!")
		assert(first_gi.visibility_range_end == 2.5, "High end mismatch!")
		assert(low_mesh.visibility_range_begin == 2.5, "Low begin mismatch!")

		# Verify color tinting across both LODs
		var test_color: Color = Color(0.2, 0.7, 0.9, 1.0)
		bag.set_bag_color(test_color)
		assert(low_mesh.get_instance_shader_parameter("bag_color") == test_color, "Low-poly color tint failed!")
		var paint_nodes: Array[Node] = high_model.find_children("*Paint*", "MeshInstance3D", true, false)
		assert(paint_nodes.size() > 0, "No paint meshes in high-poly model!")
		var paint_mi: MeshInstance3D = paint_nodes[0] as MeshInstance3D
		var mat: BaseMaterial3D = paint_mi.get_surface_override_material(0) as BaseMaterial3D
		assert(mat != null and mat.albedo_color == test_color, "High-poly color tint failed!")
		print("  LOD Color sync: PASS")

		bag.queue_free()

	print("\nALL 5 BAGGAGE LOD PIPELINES: PASS!")
	quit(0)
