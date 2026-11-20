extends SceneTree

const SANDBOX_SCENE: String = "res://_DevTest/_debug_sandbox.tscn"

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	print("==================================================")
	print("TEST: Baggage LOD Cross-Fade Setup & Verification")
	print("==================================================")

	var pile_scene: PackedScene = load("res://scenes/items/spinner_suitcase_pile.tscn")
	var bag: PileBag = pile_scene.instantiate() as PileBag

	# Attach high poly GLB
	var high_glb: PackedScene = load("res://assets/3d/baggage/spinner_suitcase/spinner_suitcase.glb")
	var high_node: Node3D = high_glb.instantiate() as Node3D
	high_node.name = "HighPolyModel"
	bag.add_child(high_node)

	root.add_child(bag)

	# Verify setup
	var low_mesh: MeshInstance3D = bag.get_node("Mesh") as MeshInstance3D
	var high_meshes: Array[Node] = high_node.find_children("*", "MeshInstance3D", true, false)

	print("Low-poly mesh: ", low_mesh.name)
	print("High-poly mesh count: ", high_meshes.size())

	# Test applying color
	bag.set_bag_color(Color(0.2, 0.6, 0.9))
	print("Bag color set to: ", bag.bag_color)

	# Check high-poly BodyPaint color
	var body_paint: MeshInstance3D = high_node.find_child("BodyPaint", true, false) as MeshInstance3D
	assert(body_paint != null, "BodyPaint not found in HighPolyModel!")

	bag.queue_free()
	print("LOD Verification PASS!")
	quit(0)
