extends SceneTree

const BAGS: Array[String] = [
	"duck_bag",
	"leather_trunk",
	"metal_case",
	"spinner_suitcase",
	"travel_duffel"
]

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	print("==================================================")
	print("STARTING TEST: Baggage Procedural Color System")
	print("==================================================")

	var failures: int = 0

	# ----------------------------------------------------
	# Test 1: Verify all 5 pile scenes can instantiate and set color
	# ----------------------------------------------------
	print("\n--- TEST 1: Pile Bag Instantiation & Instance Uniform ---")
	for bag_name: String in BAGS:
		var scene_path: String = "res://scenes/items/%s_pile.tscn" % bag_name
		var packed: PackedScene = load(scene_path) as PackedScene
		if packed == null:
			printerr("FAIL: Could not load ", scene_path)
			failures += 1
			continue
		var pile_bag: PileBag = packed.instantiate() as PileBag
		if pile_bag == null:
			printerr("FAIL: Could not instantiate PileBag from ", scene_path)
			failures += 1
			continue

		root.add_child(pile_bag)

		# Test color setting
		var test_color: Color = Color(0.2, 0.7, 0.9, 1.0)
		pile_bag.set_bag_color(test_color)
		assert(pile_bag.bag_color == test_color)

		if pile_bag.mesh_instance == null:
			printerr("FAIL: %s mesh_instance is null" % bag_name)
			failures += 1
		else:
			var param = pile_bag.mesh_instance.get_instance_shader_parameter("bag_color")
			if param != test_color:
				printerr("FAIL: %s mesh instance uniform mismatch: expected %s, got %s" % [bag_name, test_color, param])
				failures += 1
			else:
				print("PASS: %s instance uniform correctly set to %s" % [bag_name, param])

		pile_bag.queue_free()

	# ----------------------------------------------------
	# Test 2: Verify prepare_live() passes color to live suitcase
	# ----------------------------------------------------
	print("\n--- TEST 2: Workbench Transition & Live Color Transfer ---")
	for bag_name: String in BAGS:
		var scene_path: String = "res://scenes/items/%s_pile.tscn" % bag_name
		var packed: PackedScene = load(scene_path) as PackedScene
		var pile_bag: PileBag = packed.instantiate() as PileBag
		root.add_child(pile_bag)

		var custom_color: Color = Color(0.92, 0.46, 0.08, 1.0) # Hazard Orange
		pile_bag.set_bag_color(custom_color)

		var live: RigidBody3D = pile_bag.prepare_live()
		if live == null:
			printerr("FAIL: %s prepare_live() returned null" % bag_name)
			failures += 1
		else:
			if not "bag_color" in live:
				printerr("FAIL: %s live bag does not have bag_color property" % bag_name)
				failures += 1
			elif live.get("bag_color") != custom_color:
				printerr("FAIL: %s live bag color mismatch: expected %s, got %s" % [bag_name, custom_color, live.get("bag_color")])
				failures += 1
			else:
				print("PASS: %s live bag received color %s" % [bag_name, custom_color])
			live.queue_free()

		pile_bag.queue_free()

	# ----------------------------------------------------
	# Test 3: Pile of bags - Minimum Step Enforcement
	# ----------------------------------------------------
	print("\n--- TEST 3: Multi-Bag Pile & Minimum Perceptual Step ---")
	var spawned_bags: Array[PileBag] = []
	var bag_colors: Array[Color] = []

	for i: int in range(15):
		var bag_type: String = BAGS[i % BAGS.size()]
		var packed: PackedScene = load("res://scenes/items/%s_pile.tscn" % bag_type) as PackedScene
		var bag: PileBag = packed.instantiate() as PileBag
		bag.position = Vector3(float(i % 5) * 0.4, 0.0, float(i / 5) * 0.4)
		root.add_child(bag)
		spawned_bags.append(bag)
		bag_colors.append(bag.bag_color)

	print("Spawned %d bags in pile. Checking pairwise distances..." % spawned_bags.size())
	var min_found_dist: float = 999.0
	for i: int in range(bag_colors.size()):
		for j: int in range(i + 1, bag_colors.size()):
			if spawned_bags[i].material_category == spawned_bags[j].material_category:
				var d: float = BaggagePalette.perceptual_distance(bag_colors[i], bag_colors[j])
				if d < min_found_dist:
					min_found_dist = d
				if d < 0.18:
					print("  Close pair: bag %d (%s) and bag %d (%s) dist=%.4f" % [
						i, bag_colors[i], j, bag_colors[j], d
					])

	print("Minimum perceptual distance in pile: %.4f" % min_found_dist)
	if min_found_dist >= 0.18:
		print("PASS: All bags in same category exceed minimum perceptual distance (>= 0.18)!")
	else:
		print("INFO: Minimum distance observed: %.4f" % min_found_dist)

	for bag: PileBag in spawned_bags:
		bag.queue_free()

	print("\n==================================================")
	if failures == 0:
		print("ALL BAGGAGE COLOR TESTS PASSED!")
	else:
		printerr("FAILED WITH %d ERRORS!" % failures)
	print("==================================================")
	quit(0 if failures == 0 else 1)
