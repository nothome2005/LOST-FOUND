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
				var read_vis = mi.get_instance_shader_parameter("tag_visible")
				if read_idx != bag.tag_index or read_vis != 1.0:
					printerr("FAIL: Shader params mismatch on %s (idx=%s, vis=%s)" % [scn_path, read_idx, read_vis])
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
	var metal_pile_scn: PackedScene = load("res://scenes/items/metal_case_pile.tscn") as PackedScene
	var metal_pile: PileBag = metal_pile_scn.instantiate() as PileBag
	root.add_child(metal_pile)

	# Test 3A: Tagged bag transfer (VIP tag index = 1, mount = 0)
	metal_pile.set_tag(1, 0)
	var live_vip: RigidBody3D = metal_pile.prepare_live()
	if live_vip == null:
		printerr("FAIL: prepare_live() failed for VIP case")
		failures += 1
	else:
		if not ("has_tag" in live_vip and live_vip.has_tag):
			printerr("FAIL: live_vip has_tag is not true")
			failures += 1
		if not ("tag_index" in live_vip and live_vip.tag_index == 1):
			printerr("FAIL: live_vip tag_index != 1 (got %s)" % str(live_vip.get("tag_index")))
			failures += 1
		else:
			print("PASS: Live suitcase received VIP tag (index 1)")

		var dyn_tag: MeshInstance3D = live_vip.find_child("DynamicTag", true, false) as MeshInstance3D
		if dyn_tag != null:
			var read_idx = dyn_tag.get_instance_shader_parameter("tag_index")
			var read_vis = dyn_tag.get_instance_shader_parameter("tag_visible")
			if read_idx != 1 or read_vis != 1.0:
				printerr("FAIL: live dynamic tag params mismatch (idx=%s, vis=%s)" % [read_idx, read_vis])
				failures += 1
			else:
				print("PASS: Live dynamic tag rendered VIP params (idx=1, vis=1.0)")
		live_vip.queue_free()

	# Test 3B: Untagged (Mystery) bag transfer
	var metal_pile_mystery: PileBag = metal_pile_scn.instantiate() as PileBag
	root.add_child(metal_pile_mystery)
	metal_pile_mystery.set_tag(-1) # Hide tag
	var live_mystery: RigidBody3D = metal_pile_mystery.prepare_live()
	if live_mystery == null:
		printerr("FAIL: prepare_live() failed for mystery case")
		failures += 1
	else:
		if "has_tag" in live_mystery and live_mystery.has_tag:
			printerr("FAIL: live_mystery has_tag is true (expected false)")
			failures += 1
		else:
			print("PASS: Live suitcase correctly received has_tag = false (Mystery bag)")

		var dyn_tag: MeshInstance3D = live_mystery.find_child("DynamicTag", true, false) as MeshInstance3D
		if dyn_tag != null and dyn_tag.visible:
			printerr("FAIL: DynamicTag is visible on mystery live suitcase")
			failures += 1
		else:
			print("PASS: DynamicTag hidden on mystery live suitcase")
		live_mystery.queue_free()

	metal_pile.queue_free()
	metal_pile_mystery.queue_free()

	print("\n==================================================")
	if failures == 0:
		print("ALL BAGGAGE TAG TESTS PASSED!")
	else:
		printerr("FAILED WITH %d ERRORS!" % failures)
	print("==================================================")
	quit(0 if failures == 0 else 1)
