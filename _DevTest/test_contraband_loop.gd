extends SceneTree

const FindItemRegistry = preload("res://scripts/resources/find_item_registry.gd")
const ContrabandDirectiveData = preload("res://scripts/resources/contraband_directive_data.gd")
const ContrabandEntry = preload("res://scripts/resources/contraband_entry.gd")

func _init() -> void:
	print("\n=== START TEST: Contraband Loop Integration ===")
	
	# 1. Test Directives Manager
	var d_script = load("res://scripts/economy/directives_manager.gd")
	assert(d_script != null, "directives_manager.gd must load")
	var dm = d_script.new()
	root.add_child(dm)
	
	print("[OK] DirectivesManager instantiated. Initial balance: %d" % dm.balance)
	assert(dm.balance == 50, "Initial balance should be 50")
	assert(not dm.active_directives.is_empty(), "Should have active starter directives")
	
	var starter_dir = dm.active_directives[0]
	print("[OK] Starter directive: %s (%s)" % [starter_dir.code_name, starter_dir.subject])
	assert(starter_dir.entries.size() == 3, "Starter directive should have 3 entries")
	
	# 2. Check prohibited items check
	assert(dm.is_item_prohibited(&"wristwatch") == true, "Wristwatch should be prohibited")
	assert(dm.is_item_prohibited(&"toy_duck") == true, "Toy duck should be prohibited")
	assert(dm.is_item_prohibited(&"moon_lamp") == true, "Moon lamp should be prohibited")
	assert(dm.is_item_prohibited(&"ceramic_cat") == false, "Ceramic cat should NOT be prohibited")
	print("[OK] Prohibited checks verified")
	
	# 3. Test item confiscation
	var res = dm.confiscate_item(&"wristwatch", "Wristwatch")
	assert(res["success"] == true, "Confiscation should succeed")
	assert(res["reward"] == 60, "Reward should be 60")
	assert(dm.balance == 110, "Balance should now be 110")
	assert(dm.is_item_prohibited(&"wristwatch") == false, "Wristwatch target should now be fulfilled")
	print("[OK] Confiscation of wristwatch verified. New balance: %d" % dm.balance)
	
	# 4. Test scene instantiation
	var board_scene = load("res://scenes/world/claims_board_sheet.tscn")
	assert(board_scene != null, "claims_board_sheet.tscn must load")
	var sheet = board_scene.instantiate()
	root.add_child(sheet)
	print("[OK] claims_board_sheet.tscn instantiated")
	
	var pc_scene = load("res://scenes/world/terminal_pc.tscn")
	assert(pc_scene != null, "terminal_pc.tscn must load")
	var pc = pc_scene.instantiate()
	root.add_child(pc)
	print("[OK] terminal_pc.tscn instantiated")
	
	# Clean up
	sheet.queue_free()
	pc.queue_free()
	dm.queue_free()
	
	print("=== ALL CONTRABAND LOOP TESTS PASSED SUCCESSFULLY! ===\n")
	quit(0)
