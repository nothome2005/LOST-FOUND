extends SceneTree

func _initialize() -> void:
	for kind: String in ["duck_bag", "travel_duffel", "metal_case", "leather_trunk", "spinner_suitcase"]:
		var packed: PackedScene = load("res://scenes/baggage/" + kind + ".tscn")
		var model: Node3D = packed.instantiate()
		root.add_child(model)
		print("BAG ", kind)
		for player: AnimationPlayer in model.find_children("*", "AnimationPlayer", true, false):
			print("PLAYER ", model.get_path_to(player), " root=", player.root_node, " clips=", player.get_animation_list())
			for clip: StringName in player.get_animation_list():
				var animation: Animation = player.get_animation(clip)
				print(" CLIP ", clip, " seconds=", animation.length, " tracks=", animation.get_track_count())
				for index: int in range(mini(3, animation.get_track_count())):
					print("  TRACK ", animation.track_get_path(index))
		for hinge: Node3D in model.find_children("Lid", "Node3D", true, false):
			print("HINGE ", model.get_path_to(hinge), " pose=", hinge.transform)
		model.free()
	quit()
