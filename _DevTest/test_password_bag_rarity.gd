extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	print("==================================================")
	print("TEST: Password Baggage Rarity Verification")
	print("==================================================")
	var failures: int = 0

	# ----------------------------------------------------
	# Part 1: Verify main.tscn Baggage Distribution
	# ----------------------------------------------------
	print("\n--- Part 1: main.tscn Level Baggage Distribution ---")
	var main_packed: PackedScene = load("res://scenes/world/main.tscn") as PackedScene
	if main_packed == null:
		printerr("FAIL: Could not load res://scenes/world/main.tscn")
		failures += 1
		quit(1)
		return

	var main_inst: Node = main_packed.instantiate()
	root.add_child(main_inst)

	var baggage_root: Node = main_inst.get_node_or_null("Baggage")
	if baggage_root == null:
		printerr("FAIL: Could not find Baggage node in main.tscn")
		failures += 1
		main_inst.queue_free()
		quit(1)
		return

	var bag_counts: Dictionary = {
		"leather_trunk": 0,
		"duck_bag": 0,
		"travel_duffel": 0,
		"spinner_suitcase": 0,
		"metal_case": 0,
	}

	var total_bags: int = 0
	for node: Node in baggage_root.find_children("*", "PileBag", true, false):
		total_bags += 1
		var bag_type := "unknown"
		if node.scene_file_path.contains("leather_trunk"):
			bag_type = "leather_trunk"
		elif node.scene_file_path.contains("duck_bag"):
			bag_type = "duck_bag"
		elif node.scene_file_path.contains("travel_duffel"):
			bag_type = "travel_duffel"
		elif node.scene_file_path.contains("spinner_suitcase"):
			bag_type = "spinner_suitcase"
		elif node.scene_file_path.contains("metal_case"):
			bag_type = "metal_case"

		bag_counts[bag_type] = bag_counts.get(bag_type, 0) + 1

	print("Total baggage in main.tscn: %d" % total_bags)
	for k: String in bag_counts.keys():
		var count: int = bag_counts[k]
		var pct: float = (float(count) / float(total_bags)) * 100.0
		var note: String = " (PASSWORD LOCK)" if k == "leather_trunk" else ""
		print("  %-18s: %2d (%.1f%%)%s" % [k, count, pct, note])

	var trunk_count: int = bag_counts["leather_trunk"]
	var trunk_pct: float = (float(trunk_count) / float(total_bags)) * 100.0

	# Verify trunks are rarer than all other types
	for k: String in bag_counts.keys():
		if k == "leather_trunk":
			continue
		var count: int = bag_counts[k]
		if trunk_count >= count:
			printerr("FAIL: leather_trunk (%d) is not rarer than %s (%d)" % [trunk_count, k, count])
			failures += 1

	if trunk_pct > 15.0:
		printerr("FAIL: leather_trunk percentage %.1f%% is too high (expected <= 15%%)" % trunk_pct)
		failures += 1
	else:
		print("PASS: Password bags make up %.1f%% of the pile (rarer than every other bag type)!" % trunk_pct)

	main_inst.queue_free()

	# ----------------------------------------------------
	# Part 2: Verify BaggagePalette Weighted Spawner
	# ----------------------------------------------------
	print("\n--- Part 2: BaggagePalette Weighted Spawner (10,000 samples) ---")
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 42

	var sample_counts: Dictionary = {}
	var samples: int = 10000
	for i in range(samples):
		var path: String = BaggagePalette.get_weighted_random_bag_path(rng)
		var bag_type := path.get_file().get_basename().replace("_pile", "")
		sample_counts[bag_type] = sample_counts.get(bag_type, 0) + 1

	for k: String in sample_counts.keys():
		var count: int = sample_counts[k]
		var pct: float = (float(count) / float(samples)) * 100.0
		var note: String = " (PASSWORD LOCK)" if k == "leather_trunk" else ""
		print("  %-18s: %4d (%.1f%%)%s" % [k, count, pct, note])

	var sample_trunk_pct: float = (float(sample_counts.get("leather_trunk", 0)) / float(samples)) * 100.0
	if sample_trunk_pct < 7.0 or sample_trunk_pct > 13.0:
		printerr("FAIL: Weighted generator trunk percentage %.1f%% out of expected 8-12%% range" % sample_trunk_pct)
		failures += 1
	else:
		print("PASS: Weighted generator produces password bags at %.1f%% rate!" % sample_trunk_pct)

	# Verify get_weighted_random_bag_scene returns valid scene
	var scene: PackedScene = BaggagePalette.get_weighted_random_bag_scene(rng)
	if scene == null:
		printerr("FAIL: get_weighted_random_bag_scene returned null")
		failures += 1
	else:
		print("PASS: get_weighted_random_bag_scene returned valid PackedScene: ", scene.resource_path)

	print("\n==================================================")
	if failures == 0:
		print("ALL RARITY TESTS PASSED!")
	else:
		printerr("FAILED WITH %d ERRORS!" % failures)
	print("==================================================")
	quit(0 if failures == 0 else 1)
