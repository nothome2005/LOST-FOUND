extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	print("==================================================")
	print("TEST: Baggage Tag System (Variations & Mystery Bags)")
	print("==================================================")
	var failures: int = 0

	# --- PART 1: Material & Mesh Verification ---
	var mat: Material = load("res://resources/materials/baggage/baggage_tag.tres") as Material
	if mat == null:
		printerr("FAIL: Could not load baggage_tag.tres")
		failures += 1
		quit(1)
		return
	print("PASS: Loaded baggage_tag.tres")

	var tag_3d_mesh: ArrayMesh = load("res://resources/meshes/baggage/baggage_tag.res") as ArrayMesh
	if tag_3d_mesh == null:
		printerr("FAIL: Could not load baggage_tag.res")
		failures += 1
		quit(1)
		return
	print("PASS: Loaded 3D baggage_tag.res")

	# --- PART 2: Pile Bags Spawn & Tag Statistics (100 bags) ---
	var bag_scenes: Array[String] = [
		"res://scenes/items/duck_bag_pile.tscn",
		"res://scenes/items/leather_trunk_pile.tscn",
		"res://scenes/items/metal_case_pile.tscn",
		"res://scenes/items/spinner_suitcase_pile.tscn",
		"res://scenes/items/travel_duffel_pile.tscn",
	]

	var total_sampled: int = 100
	var tag_count: int = 0
	var no_tag_count: int = 0
	var variant_counts: Array[int] = [0, 0, 0, 0, 0, 0]
	var mount_counts: Dictionary = {0: 0, 1: 0}

	for i in range(total_sampled):
		var scn_path: String = bag_scenes[i % bag_scenes.size()]
		var scn: PackedScene = load(scn_path) as PackedScene
		var bag: PileBag = scn.instantiate() as PileBag
		root.add_child(bag)

		if bag.has_tag:
			tag_count += 1
			if bag.tag_index >= 0 and bag.tag_index < variant_counts.size():
				variant_counts[bag.tag_index] += 1
			else:
				printerr("FAIL: Invalid tag_index %d on %s" % [bag.tag_index, scn_path])
				failures += 1
			if bag.tag_mount in mount_counts:
				mount_counts[bag.tag_mount] += 1

			# Verify shader params
			var mi: MeshInstance3D = bag.find_child("BaggageTag", true, false) as MeshInstance3D
			if mi != null:
				var read_idx = mi.get_instance_shader_parameter("tag_index")
				if read_idx != bag.tag_index or not mi.visible:
					printerr("FAIL: Wrong visible tag variant on %s (idx=%s)" % [scn_path, read_idx])
					failures += 1
			else:
				printerr("FAIL: BaggageTag mesh not found on %s" % scn_path)
				failures += 1
		else:
			no_tag_count += 1
			var mi: MeshInstance3D = bag.find_child("BaggageTag", true, false) as MeshInstance3D
			if mi != null and mi.visible:
				printerr("FAIL: BaggageTag is visible on bag with has_tag = false")
				failures += 1

		bag.queue_free()

	print("\n--- Tag Distribution across %d Bags ---" % total_sampled)
	print("  With Tag       : %d (%.1f%%)" % [tag_count, float(tag_count) * 100.0 / total_sampled])
	print("  No Tag (Mystery): %d (%.1f%%)" % [no_tag_count, float(no_tag_count) * 100.0 / total_sampled])
	for v in range(variant_counts.size()):
		print("    [%d] %-24s : %d" % [v, PileBag.TAG_NAMES[v], variant_counts[v]])
	print("  Mounts: Lid=%d, Handle=%d" % [mount_counts[0], mount_counts[1]])

	if no_tag_count < 20 or no_tag_count > 60:
		printerr("FAIL: No-tag mystery rate expected ~30-50%, got %d" % no_tag_count)
		failures += 1
	else:
		print("PASS: Mystery bag rate (without tag) within realistic target 30-50% (got " + str(no_tag_count) + "%)!")

	# --- PART 3: Workbench Live Transfer Verification ---
	for scn_path: String in bag_scenes:
		var scene: PackedScene = load(scn_path) as PackedScene
		for mount: int in range(2):
			var bag: PileBag = scene.instantiate() as PileBag
			bag.freeze = true
			root.add_child(bag)
			bag.set_tag(1, mount)
			var expected: Transform3D = bag.global_transform.affine_inverse() * bag.tag_mesh.global_transform
			var live: RigidBody3D = bag.prepare_live()
			var context: String = "%s mount %d" % [scn_path, mount]
			var visible_tags: Array[MeshInstance3D] = _get_visible_tags(live)
			if visible_tags.size() != 1:
				printerr("FAIL: %s should show exactly one tag on the workbench" % context)
				failures += 1
			else:
				var live_tag: MeshInstance3D = visible_tags[0]
				var actual: Transform3D = live.global_transform.affine_inverse() * live_tag.global_transform
				if not actual.is_equal_approx(expected):
					printerr("FAIL: %s changes pose on transfer" % context)
					failures += 1
				if live_tag.get_instance_shader_parameter("tag_index") != 1:
					printerr("FAIL: %s changes variant on transfer" % context)
					failures += 1

				var opening: BaggageOpening = live.get("opening") as BaggageOpening
				var closed_pose: Transform3D = live_tag.global_transform
				var clip: Animation = opening.lid_animation.get_animation(&"Open")
				opening.lid_animation.seek(clip.length * 0.5, true)
				var moved: bool = not live_tag.global_transform.is_equal_approx(closed_pose)
				if moved != (mount == 0):
					printerr("FAIL: %s follows the wrong part when the lid opens" % context)
					failures += 1
			live.queue_free()
			bag.queue_free()

		var mystery: PileBag = scene.instantiate() as PileBag
		mystery.freeze = true
		root.add_child(mystery)
		mystery.set_tag(-1)
		var untagged_live: RigidBody3D = mystery.prepare_live()
		if not _get_visible_tags(untagged_live).is_empty():
			printerr("FAIL: %s shows a tag after transferring an untagged bag" % scn_path)
			failures += 1
		untagged_live.queue_free()
		mystery.queue_free()

	print("\n==================================================")
	if failures == 0:
		print("ALL BAGGAGE TAG TESTS PASSED!")
	else:
		printerr("FAILED WITH %d ERRORS!" % failures)
	print("==================================================")
	quit(0 if failures == 0 else 1)


func _get_visible_tags(bag: RigidBody3D) -> Array[MeshInstance3D]:
	var tags: Array[MeshInstance3D] = []
	for node: Node in bag.find_children("*Tag*", "MeshInstance3D", true, false):
		var tag: MeshInstance3D = node as MeshInstance3D
		if tag.is_visible_in_tree():
			tags.append(tag)
	return tags
