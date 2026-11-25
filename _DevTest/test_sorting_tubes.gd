extends SceneTree

const FindItemRegistry = preload("res://scripts/resources/find_item_registry.gd")
const FindItemScene = preload("res://scenes/items/find_item.tscn")


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	print("\n=== START TEST: Workbench Sorting Tubes ===")
	var main_scene: PackedScene = load("res://scenes/world/main.tscn") as PackedScene
	assert(main_scene != null, "main.tscn must load")
	var main: Node = main_scene.instantiate()
	root.add_child(main)
	await create_timer(0.2).timeout

	var bench: StaticBody3D = main.get_node("Hangar/%Workbench") as StaticBody3D
	assert(bench != null, "Workbench must exist")
	var tubes: Array = bench.get("sorting_tubes")
	assert(tubes.size() == 2, "Workbench must have 2 sorting tubes")

	var green_tube: SortingTube = tubes[0] as SortingTube
	var red_tube: SortingTube = tubes[1] as SortingTube
	assert(green_tube != null and green_tube.mode == SortingTube.TubeMode.PERMITTED, "First tube must be PERMITTED")
	assert(red_tube != null and red_tube.mode == SortingTube.TubeMode.PROHIBITED, "Second tube must be PROHIBITED")
	assert(bench.get("intake_bin") == null, "IntakeBin should be removed from Workbench")
	# Tabletop drag height in InspectionView is y = 0.976 (tube base is y = 0.742 -> local.y = 0.234)
	var drag_y_offset: float = 0.976 - green_tube.global_position.y
	assert(bench.call("get_sorting_tube_at", green_tube.global_position + Vector3.UP * drag_y_offset) == green_tube, "is_over_tube should detect green tube at tabletop drag height")
	assert(bench.call("get_sorting_tube_at", red_tube.global_position + Vector3.UP * drag_y_offset) == red_tube, "is_over_tube should detect red tube at tabletop drag height")
	assert(bench.call("get_red_sorting_tube") == red_tube, "get_red_sorting_tube must return RedSortingTube")
	print("[OK] Both sorting tubes mounted on Workbench and detectable")

	var dm: DirectiveEconomy = root.get_node("Directives") as DirectiveEconomy
	var start_balance: int = dm.balance

	var results: Array[Dictionary] = []
	green_tube.item_sorted.connect(func(id: StringName, ok: bool) -> void:
		results.append({"tube": "green", "id": id, "ok": ok})
	)
	red_tube.item_sorted.connect(func(id: StringName, ok: bool) -> void:
		results.append({"tube": "red", "id": id, "ok": ok})
	)

	# 1. Prohibited item (wristwatch) -> Red Tube (correct)
	var watch_item: FindItem = _spawn_item(&"wristwatch", main, red_tube.global_position + Vector3.UP * 0.5)
	assert(red_tube.suck_item(watch_item), "Red tube must suck wristwatch")
	await create_timer(0.4).timeout
	assert(results.size() == 1 and results[0]["ok"] == true, "Wristwatch in red tube must succeed")
	assert(dm.balance == start_balance + 60, "Balance should increase by 60 CR for wristwatch")
	print("[OK] Prohibited item vacuumed into Red Tube (+60 CR)")

	# 2. Permitted item (ceramic_cat) -> Green Tube (correct)
	var bal_before_green: int = dm.balance
	var cat_item: FindItem = _spawn_item(&"ceramic_cat", main, green_tube.global_position + Vector3.UP * 0.5)
	assert(green_tube.suck_item(cat_item), "Green tube must suck ceramic_cat")
	await create_timer(0.4).timeout
	assert(results.size() == 2 and results[1]["ok"] == true, "Ceramic cat in green tube must succeed")
	assert(dm.balance > bal_before_green, "Balance should increase for permitted item in green tube")
	print("[OK] Permitted item vacuumed into Green Tube (+CR)")

	# 3. Permitted item (ceramic_cat) -> Red Tube (wrong tube)
	var bal_before_err1: int = dm.balance
	var wrong_cat: FindItem = _spawn_item(&"ceramic_cat", main, red_tube.global_position + Vector3.UP * 0.5)
	assert(red_tube.suck_item(wrong_cat), "Red tube must still suck item")
	await create_timer(0.4).timeout
	assert(results.size() == 3 and results[2]["ok"] == false, "Ceramic cat in red tube must flag error")
	assert(dm.balance == bal_before_err1 - red_tube.mismatch_penalty, "Wrong tube must apply penalty")
	print("[OK] Permitted item in Red Tube flagged sorting error (-10 CR)")

	# 4. Prohibited item (toy_duck) -> Green Tube (wrong tube)
	var bal_before_err2: int = dm.balance
	var wrong_duck: FindItem = _spawn_item(&"toy_duck", main, green_tube.global_position + Vector3.UP * 0.5)
	assert(green_tube.suck_item(wrong_duck), "Green tube must still suck item")
	await create_timer(0.4).timeout
	assert(results.size() == 4 and results[3]["ok"] == false, "Toy duck in green tube must flag error")
	assert(dm.balance == bal_before_err2 - green_tube.mismatch_penalty, "Wrong tube must apply penalty")
	assert(dm.is_item_prohibited(&"toy_duck") == true, "Toy duck must remain prohibited after wrong-tube error")
	print("[OK] Prohibited item in Green Tube flagged contraband missed (-10 CR)")

	print("=== ALL SORTING TUBE TESTS PASSED! ===")
	quit(0)


func _spawn_item(id: StringName, parent: Node, pos: Vector3) -> FindItem:
	var data: FindItemData = FindItemRegistry.get_item_data(id)
	assert(data != null, "FindItemData must exist for %s" % id)
	var item: FindItem = FindItemScene.instantiate() as FindItem
	parent.add_child(item)
	item.setup_item(data)
	item.global_position = pos
	return item
