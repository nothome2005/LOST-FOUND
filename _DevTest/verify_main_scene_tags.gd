extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	print("--- Verifying main scene luggage tags ---")
	var main_scn: PackedScene = load("res://scenes/world/main.tscn") as PackedScene
	assert(main_scn != null, "main.tscn must exist")
	var main: Node = main_scn.instantiate()
	root.add_child(main)

	for frame in range(10):
		await process_frame

	var total_pile_bags: int = 0
	var tagged_bags: int = 0
	var visible_tag_nodes: int = 0

	for bag in main.find_children("*", "PileBag", true, false):
		total_pile_bags += 1
		if bag.has_tag:
			tagged_bags += 1
		var tag_mi: MeshInstance3D = bag.find_child("BaggageTag", true, false) as MeshInstance3D
		if tag_mi != null and tag_mi.visible:
			visible_tag_nodes += 1

	print("Total PileBag instances in main scene: ", total_pile_bags)
	print("Tagged bags: ", tagged_bags, " (", round(float(tagged_bags)/float(max(1, total_pile_bags))*100.0), "%)")
	print("Visible BaggageTag MeshInstance3D nodes: ", visible_tag_nodes)

	assert(total_pile_bags > 0, "There should be pile bags in main scene")
	assert(visible_tag_nodes > 0, "There should be visible baggage tags in main scene")
	assert(visible_tag_nodes == tagged_bags, "Visible tags count must match tagged_bags")

	print("SUCCESS: Baggage tags verified in main scene!")
	quit(0)
