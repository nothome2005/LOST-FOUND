extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	print("==================================================")
	print("TEST: Metal Case Sticker System & Workbench Live Transfer")
	print("==================================================")
	var failures: int = 0

	var pile_scene: PackedScene = load("res://scenes/items/metal_case_pile.tscn") as PackedScene
	if pile_scene == null:
		printerr("FAIL: Could not load metal_case_pile.tscn")
		quit(1)
		return
	print("PASS: Loaded metal_case_pile.tscn")

	# Test 1: Instantiate Pile Bag and check defaults
	var pile_bag: PileBag = pile_scene.instantiate() as PileBag
	root.add_child(pile_bag)

	if not pile_bag.has_sticker:
		printerr("FAIL: pile_bag.has_sticker is false")
		failures += 1
	else:
		print("PASS: pile_bag.has_sticker is true")

	if pile_bag.sticker_index < 0 or pile_bag.sticker_index > 7:
		printerr("FAIL: pile_bag.sticker_index was not randomized to 0..7 (got %d)" % pile_bag.sticker_index)
		failures += 1
	else:
		print("PASS: pile_bag randomized sticker_index = %d" % pile_bag.sticker_index)

	var expected_name_part: String = PileBag.STICKER_NAMES[pile_bag.sticker_index]
	if not pile_bag.display_name.contains(expected_name_part):
		printerr("FAIL: pile_bag.display_name '%s' does not contain '%s'" % [pile_bag.display_name, expected_name_part])
		failures += 1
	else:
		print("PASS: pile_bag.display_name dynamically updated: '%s'" % pile_bag.display_name)

	# Test 2: Iterate through all sticker variants (0..7)
	for i in range(8):
		pile_bag.set_sticker(i)
		var s_name: String = PileBag.STICKER_NAMES[i]
		if not pile_bag.display_name.contains(s_name):
			printerr("FAIL: set_sticker(%d) display_name '%s' missing '%s'" % [i, pile_bag.display_name, s_name])
			failures += 1
		var mi: MeshInstance3D = pile_bag.find_child("Sticker", true, false) as MeshInstance3D
		if mi == null:
			printerr("FAIL: Sticker mesh not found on pile_bag")
			failures += 1
			break
		var read_idx = mi.get_instance_shader_parameter("sticker_index")
		var read_vis = mi.get_instance_shader_parameter("sticker_visible")
		if read_idx != i or read_vis != 1.0:
			printerr("FAIL: Shader params mismatch for sticker %d (idx=%s, vis=%s)" % [i, read_idx, read_vis])
			failures += 1
	print("PASS: All 8 sticker variations tested on pile_bag")

	# Test 3: prepare_live() workbench handoff
	pile_bag.set_sticker(3) # "Satellite"
	var live_bag: RigidBody3D = pile_bag.prepare_live()
	if live_bag == null:
		printerr("FAIL: prepare_live() returned null")
		failures += 1
	else:
		print("PASS: prepare_live() spawned live suitcase")
		if not ("has_sticker" in live_bag and live_bag.has_sticker):
			printerr("FAIL: live_bag has_sticker is not true")
			failures += 1
		if not ("sticker_index" in live_bag and live_bag.sticker_index == 3):
			printerr("FAIL: live_bag sticker_index != 3 (got %s)" % str(live_bag.get("sticker_index")))
			failures += 1
		else:
			print("PASS: live_bag received sticker_index = 3")
		if not live_bag.display_name.contains("Satellite"):
			printerr("FAIL: live_bag display_name '%s' does not contain 'Satellite'" % live_bag.display_name)
			failures += 1
		else:
			print("PASS: live_bag display_name matching: '%s'" % live_bag.display_name)

		var live_sticker: MeshInstance3D = live_bag.find_child("*Sticker*", true, false) as MeshInstance3D
		if live_sticker == null:
			printerr("FAIL: live_bag has no child matching *Sticker*")
			failures += 1
		else:
			var live_idx = live_sticker.get_instance_shader_parameter("sticker_index")
			var live_vis = live_sticker.get_instance_shader_parameter("sticker_visible")
			if live_idx != 3 or live_vis != 1.0:
				printerr("FAIL: live_sticker shader params mismatch (idx=%s, vis=%s)" % [live_idx, live_vis])
				failures += 1
			else:
				print("PASS: live_sticker shader params match (idx=3, vis=1.0)")

		live_bag.queue_free()

	pile_bag.queue_free()

	print("\n==================================================")
	if failures == 0:
		print("ALL METAL CASE STICKER TESTS PASSED!")
	else:
		printerr("FAILED WITH %d ERRORS!" % failures)
	print("==================================================")
	quit(0 if failures == 0 else 1)
