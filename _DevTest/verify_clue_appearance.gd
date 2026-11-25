extends Node

const SHOT_DIR: String = "res://_DevTest/screenshots/"

func _ready() -> void:
	_run.call_deferred()

func _run() -> void:
	var expected_heights: Dictionary = {
		"leather_trunk": 0.280,
		"spinner_suitcase": 0.287,
		"metal_case": 0.179,
		"duck_bag": 0.200,
		"travel_duffel": 0.308
	}
	
	var scenes: Dictionary = {
		"leather_trunk": "res://scenes/items/leather_trunk.tscn",
		"spinner_suitcase": "res://scenes/items/spinner_suitcase.tscn",
		"metal_case": "res://scenes/items/metal_case.tscn",
		"duck_bag": "res://scenes/items/duck_bag.tscn",
		"travel_duffel": "res://scenes/items/travel_duffel.tscn"
	}
	
	# Verify all 5 suitcases have grounded clue positions
	for name in scenes:
		var path: String = scenes[name]
		var packed: PackedScene = load(path) as PackedScene
		assert(packed != null, "Scene %s failed to load" % path)
		var item: Suitcase = packed.instantiate() as Suitcase
		assert(item != null, "Suitcase %s failed to instantiate" % path)
		add_child(item)
		
		var puzzle: BaggagePuzzle = item.get_node_or_null("InspectionPuzzle") as BaggagePuzzle
		assert(puzzle != null, "InspectionPuzzle missing in %s" % path)
		
		var exp_h: float = expected_heights[name]
		assert(absf(puzzle.clue_position.y - exp_h) < 0.005, "clue_position.y for %s must match surface height %f, got %f" % [name, exp_h, puzzle.clue_position.y])
		
		var clue: Label3D = puzzle.get_node_or_null("%Clue") as Label3D
		assert(clue != null, "Clue Label3D missing in %s" % path)
		assert(clue.shaded == true, "Clue must be shaded to sit naturally on 3D surface")
		assert(clue.outline_size == 0, "Clue outline must be 0 for natural chalk/marker handwriting")
		assert(clue.render_priority == 2, "Clue render_priority must be 2")
		
		item.queue_free()
	print("OK All 5 suitcases have verified surface heights and Label3D surface settings.")

	# Test combination suitcase clue fonts and handwriting appearance
	var trunk_packed: PackedScene = load(scenes["leather_trunk"]) as PackedScene
	var trunk: Suitcase = trunk_packed.instantiate() as Suitcase
	add_child(trunk)
	var trunk_puzzle: BaggagePuzzle = trunk.get_node_or_null("InspectionPuzzle") as BaggagePuzzle
	var trunk_clue: Label3D = trunk_puzzle.get_node_or_null("%Clue") as Label3D
	
	# Test seed 0
	trunk_puzzle.configure(trunk.opening, 0)
	assert(trunk_clue.font == trunk_puzzle.font_marker, "Default tag must use marker font")
	assert(trunk_clue.visible == true, "Clue must be visible on seed 0")
	print("OK [seed 0] Marker font verified: %s, text='%s', pos=%s" % [trunk_clue.font.resource_path, trunk_clue.text.replace("\n", " "), trunk_clue.position])
	
	# Test arithmetic chalk clue
	var found_chalk: bool = false
	var found_marker: bool = false
	for seed_val in range(1, 30):
		var test_trunk: Suitcase = trunk_packed.instantiate() as Suitcase
		add_child(test_trunk)
		var p: BaggagePuzzle = test_trunk.get_node_or_null("InspectionPuzzle") as BaggagePuzzle
		var c: Label3D = p.get_node_or_null("%Clue") as Label3D
		p.configure(test_trunk.opening, seed_val)
		if c.text.contains("?"):
			found_chalk = true
			assert(c.font == p.font_chalk, "Arithmetic clue must use font_chalk")
			print("OK [seed %d] Chalk clue verified: font=%s, text='%s', modulate=%s" % [seed_val, c.font.resource_path, c.text, c.modulate])
		elif c.text.contains("TAG") or c.text.contains("SEAT"):
			found_marker = true
			assert(c.font == p.font_marker, "Tag/seat clue must use font_marker")
			print("OK [seed %d] Marker clue verified: font=%s, text='%s', modulate=%s" % [seed_val, c.font.resource_path, c.text.replace("\n", " "), c.modulate])
		test_trunk.queue_free()
		if found_chalk and found_marker:
			break
	
	assert(found_chalk, "Chalk clue generation verified")
	assert(found_marker, "Marker clue generation verified")
	trunk.queue_free()
	
	print("--- ALL CLUE APPEARANCE AND FONT TESTS PASSED ---")
	get_tree().quit(0)
