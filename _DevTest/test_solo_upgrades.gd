extends SceneTree

## Verifies every standalone single-item purchase delivers working gameplay value
## and tests the Turtle, Conveyor, Opener, Confiscator, Chute, and Inspection Tools fixes.

const MAIN_SCENE: String = "res://scenes/world/main.tscn"
const SUITCASE_SCENE: String = "res://scenes/items/spinner_suitcase.tscn"
const TRUNK_SCENE: String = "res://scenes/items/leather_trunk.tscn"
const METAL_SCENE: String = "res://scenes/items/metal_case.tscn"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if not await _test_solo_scanner():
		quit(1)
		return
	if not await _test_solo_flipper_no_deadlock():
		quit(1)
		return
	if not await _test_solo_turtle_fixes():
		quit(1)
		return
	if not await _test_solo_opener_confiscator_chute_and_tools():
		quit(1)
		return
	print("PASS: solo upgrade mechanics & automation fixes")
	quit(0)


func _reset_directives() -> DirectiveEconomy:
	var d: DirectiveEconomy = root.get_node("Directives") as DirectiveEconomy
	d.owned_equipment.clear()
	d.equipment_available = false
	d.balance = 5000
	d.archived_luggage = 0
	d.confiscation_log.clear()
	d.active_directives.clear()
	d.completed_directives.clear()
	d.call("_init_default_directives")
	return d


func _boot_main() -> Node3D:
	var game: Node3D = (load(MAIN_SCENE) as PackedScene).instantiate() as Node3D
	root.add_child(game)
	current_scene = game
	await physics_frame
	game.get_node("LandingSequence").emit_signal("sequence_finished")
	return game


func _teardown(game: Node3D) -> void:
	if is_instance_valid(game):
		game.queue_free()
	await process_frame
	await process_frame


func _make_suitcase(scene_path: String, item_ids: Array[StringName]) -> Suitcase:
	var s: Suitcase = (load(scene_path) as PackedScene).instantiate() as Suitcase
	s.shipment_seed = 42
	s.contents_data = BaggageContentsData.new()
	s.contents_data.is_generated = true
	s.contents_data.awaiting_first_open = true
	for i: int in range(item_ids.size()):
		s.contents_data.add_or_update_record(item_ids[i], Transform3D(Basis.IDENTITY, Vector3(0.08 * i, 0, 0)))
	return s


func _test_solo_scanner() -> bool:
	var directives: DirectiveEconomy = _reset_directives()
	var game: Node3D = await _boot_main()
	directives.purchase_equipment(&"scanner")

	var line: SortingConveyor = get_first_node_in_group(&"sorting_conveyor") as SortingConveyor
	var bench: Node = get_first_node_in_group(&"workbench")
	var lift: ArchiveLiftSystem = get_first_node_in_group(&"archive_lift") as ArchiveLiftSystem

	var clean: Suitcase = _make_suitcase(SUITCASE_SCENE, [&"travel_mug"])
	game.add_child(clean)
	if not line.place_item(clean):
		return _fail("Solo scanner: belt refused clean bag.", game)
	await create_timer(4.2).timeout
	if not is_instance_valid(clean) or not clean.is_cleared_by_scanner():
		return _fail("Solo scanner: clean bag did not receive scanner clearance.", game)
	if is_instance_valid(bench.get("item")):
		return _fail("Solo scanner: clean bag should route to IntakeTray so the workbench stays free for hits.", game)
	if not "[SCANNER: CLEAR]" in clean.get_opening_prompt():
		return _fail("Solo scanner: clean bag prompt missing clearance badge.", game)

	# Confirm directive invalidation immediately cancels stale clearance.
	var stale: Suitcase = _make_suitcase(SUITCASE_SCENE, [&"travel_mug"])
	game.add_child(stale)
	stale.mark_scanner_result(false)
	if not stale.is_cleared_by_scanner():
		return _fail("Solo scanner: marked clean bag did not report cleared.", game)
	var extra_entry: ContrabandEntry = ContrabandEntry.new()
	extra_entry.item_id = &"travel_mug"
	extra_entry.display_name = "Travel Mug"
	extra_entry.target_count = 1
	extra_entry.reward_per_unit = 50
	directives.active_directives[0].entries.append(extra_entry)
	if stale.is_cleared_by_scanner() or not "[RE-SCAN NEEDED]" in stale.get_opening_prompt():
		return _fail("Solo scanner: stale clearance was not invalidated by a newly active directive.", game)
	directives.active_directives[0].entries.erase(extra_entry)
	stale.queue_free()

	# ArchiveLift credits scanner-cleared bag without manual unpacking.
	var start_credits: int = directives.balance
	clean.place(Transform3D(Basis.IDENTITY, lift.global_position + Vector3(0, 0.35, 0)))
	await physics_frame
	await physics_frame
	lift.start_cycle()
	await lift.cycle_completed
	if directives.balance != start_credits + lift.processing_credit:
		return _fail("Solo scanner: ArchiveLift did not credit scanner-cleared bag (%d vs %d)." % [directives.balance, start_credits], game)

	# Contraband bag goes straight to workbench.
	var red_bag: Suitcase = _make_suitcase(SUITCASE_SCENE, [&"wristwatch"])
	game.add_child(red_bag)
	line.place_item(red_bag)
	await create_timer(4.2).timeout
	if bench.get("item") != red_bag or red_bag.is_cleared_by_scanner():
		return _fail("Solo scanner: red security hit did not deliver to workbench.", game)

	await _teardown(game)
	print("CHECKED: solo scanner clear -> IntakeTray + archive credit")
	return true


func _test_solo_flipper_no_deadlock() -> bool:
	var directives: DirectiveEconomy = _reset_directives()
	var game: Node3D = await _boot_main()
	directives.purchase_equipment(&"flipper")

	var line: SortingConveyor = get_first_node_in_group(&"sorting_conveyor") as SortingConveyor
	var bench: Node = get_first_node_in_group(&"workbench")
	var queue: ManualReviewQueue = game.get_node("SortingOperation/ManualReviewQueue") as ManualReviewQueue

	var wanted1: Suitcase = _make_suitcase(SUITCASE_SCENE, [&"wristwatch"])
	var wanted2: Suitcase = _make_suitcase(SUITCASE_SCENE, [&"toy_duck"])
	var clean: Suitcase = _make_suitcase(SUITCASE_SCENE, [&"travel_mug"])
	game.add_child(wanted1)
	game.add_child(wanted2)
	game.add_child(clean)

	line.place_item(wanted1)
	await create_timer(4.0).timeout
	if bench.get("item") != wanted1:
		return _fail("Solo flipper: first security hit did not reach workbench.", game)

	var before_clean: int = directives.archived_luggage
	line.place_item(wanted2)
	await create_timer(3.6).timeout
	if queue.pending_count() != 1:
		return _fail("Solo flipper: second contraband hit deadlocked belt instead of entering ManualReviewQueue (%d)." % queue.pending_count(), game)

	line.place_item(clean)
	await create_timer(5.0).timeout
	if directives.archived_luggage <= before_clean:
		return _fail("Solo flipper: clean bag behind overflow hit was not archived.", game)

	await _teardown(game)
	print("CHECKED: solo flipper overflow to review queue without deadlock")
	return true


func _test_solo_turtle_fixes() -> bool:
	var directives: DirectiveEconomy = _reset_directives()
	var game: Node3D = await _boot_main()
	var operation: Node3D = game.get_node("SortingOperation") as Node3D
	var bench: Node = get_first_node_in_group(&"workbench")
	var lift: ArchiveLiftSystem = get_first_node_in_group(&"archive_lift") as ArchiveLiftSystem

	# Clear default pile and leave:
	# 1) an unreachable bag up high on DisplayShelf (y=2.2),
	# 2) an already-emptied bag right on the floor,
	# 3) a bag inside ArchiveLift detector,
	# 4) a real uninspected rear-floor bag that MUST still be collected!
	var baggage_root: Node3D = game.get_node("Baggage") as Node3D
	for c: Node in baggage_root.get_children():
		c.queue_free()
	await process_frame

	var unreachable: Suitcase = _make_suitcase(SUITCASE_SCENE, [&"travel_mug"])
	baggage_root.add_child(unreachable)
	unreachable.place(Transform3D(Basis.IDENTITY, Vector3(3.36, 2.2, -3.85)))

	var emptied: Suitcase = _make_suitcase(SUITCASE_SCENE, [])
	baggage_root.add_child(emptied)
	emptied.place(Transform3D(Basis.IDENTITY, Vector3(-1.8, 0.25, 3.3)))

	var archived_bag: Suitcase = _make_suitcase(SUITCASE_SCENE, [&"travel_mug"])
	baggage_root.add_child(archived_bag)
	archived_bag.place(Transform3D(Basis.IDENTITY, lift.global_position + Vector3(0, 0.35, 0)))

	var rear_target: Suitcase = _make_suitcase(SUITCASE_SCENE, [&"wristwatch"])
	baggage_root.add_child(rear_target)
	rear_target.place(Transform3D(Basis.IDENTITY, Vector3(-2.05, 0.25, -2.9)))
	await physics_frame

	directives.purchase_equipment(&"turtle")
	var turtle: BaggageTurtle = operation.get_node("%BaggageTurtle") as BaggageTurtle

	# Wait for turtle to skip unreachable/empty/lift bags and deliver rear_target to bench!
	var arrived: bool = false
	for _t: int in range(52):
		await create_timer(0.5).timeout
		if bench.get("item") == rear_target:
			arrived = true
			break
	if not arrived:
		return _fail("Solo turtle did not skip unreachable/empty bags or reach rear floor pile (pos=%s, state=%d)." % [turtle.global_position, turtle.state], game)
	if not is_instance_valid(emptied) or emptied.get_parent() != baggage_root:
		return _fail("Turtle picked up an already emptied bag.", game)
	if not is_instance_valid(archived_bag) or archived_bag.get_parent() != baggage_root:
		return _fail("Turtle picked up a bag inside the archive lift cage.", game)

	# Remove remaining outdoor cargo requirement and verify turtle docks cleanly back at ChargingStation.
	operation.set("aircraft", null)
	for n: Node in baggage_root.get_children():
		if n != unreachable:
			n.queue_free()
	await process_frame
	var docked: bool = false
	var dock_pos: Vector3 = (operation.get_node("%ChargingStation") as Node3D).global_position + Vector3(0, 0.01, -0.28)
	for _t: int in range(44):
		await create_timer(0.5).timeout
		if turtle.state == BaggageTurtle.State.IDLE and Vector2(turtle.global_position.x - dock_pos.x, turtle.global_position.z - dock_pos.z).length() < 0.7:
			docked = true
			break
	if not docked:
		return _fail("Idle turtle did not return to ChargingStation (pos=%s, dock=%s, state=%d)." % [turtle.global_position, dock_pos, turtle.state], game)

	await _teardown(game)
	print("CHECKED: solo turtle rear reachability, skips, & charging dock return")
	return true


func _test_solo_opener_confiscator_chute_and_tools() -> bool:
	var directives: DirectiveEconomy = _reset_directives()
	var game: Node3D = await _boot_main()
	var operation: Node3D = game.get_node("SortingOperation") as Node3D
	var bench: StaticBody3D = get_first_node_in_group(&"workbench") as StaticBody3D
	var opener: AutomationStation = operation.get_node("%Opener") as AutomationStation
	var confiscator: AutomationStation = operation.get_node("%Confiscator") as AutomationStation
	var chute: AutomationStation = operation.get_node("%Chute") as AutomationStation

	# 1) Opener alone: bridge collider exists + missing cutter warning must NOT set manual_review meta!
	directives.purchase_equipment(&"opener")
	if opener.get_node_or_null("BridgeCollision") == null:
		return _fail("Opener missing eye-level BridgeCollision.", game)
	var metal: Suitcase = _make_suitcase(METAL_SCENE, [&"travel_mug"])
	game.add_child(metal)
	bench.call("place_item", metal)
	await physics_frame
	opener.toggle_door()
	await physics_frame
	if metal.has_meta(&"manual_review"):
		return _fail("Missing hydraulic cutter warning poisoned metal case with manual_review.", game)
	metal.pick_up(bench)
	metal.queue_free()
	await process_frame

	# 2) Confiscator alone: wait until lid >= 0.45 and deposit multiple banned items without clipping!
	directives.purchase_equipment(&"confiscator")
	var trunk: Suitcase = _make_suitcase(TRUNK_SCENE, [&"wristwatch", &"toy_duck"])
	game.add_child(trunk)
	bench.call("place_item", trunk)
	await physics_frame
	for lock: BaggageLock in trunk.opening.locks:
		lock.force_release()
	await create_timer(0.35).timeout
	if trunk.opening.get_lid_progress() >= 0.45:
		return _fail("Trunk opened too far on lock release alone.", game)
	if directives.confiscation_log.size() != 0:
		return _fail("Confiscator stole item through popped-ajar (<0.45) trunk lid!", game)

	# Simulate player opening trunk past 0.45
	trunk.opening.call("_set_lid_progress", 0.75)
	await create_timer(1.2).timeout
	if directives.confiscation_log.size() < 2:
		return _fail("Confiscator did not confiscate both banned finds after opening lid.", game)
	var bin: Node = bench.get("intake_bin")
	var contents: Node = bin.get("contents")
	if contents.get_child_count() >= 2:
		var a: Node3D = contents.get_child(0) as Node3D
		var b: Node3D = contents.get_child(1) as Node3D
		if a.global_position.distance_to(b.global_position) < 0.02:
			return _fail("Confiscator stacked multiple items at exact same coordinate.", game)

	# 3) Chute alone: pressing E on Chute slides empty workbench bag directly into archive!
	directives.purchase_equipment(&"chute")
	await physics_frame
	var archived_before: int = directives.archived_luggage
	chute.toggle_door()
	await create_timer(2.2).timeout
	if directives.archived_luggage <= archived_before:
		return _fail("Operating Chute (E) did not slide empty workbench bag into archive.", game)

	# 4) Inspection tools (UV light alone aim/toggle + dynamic lock hints)
	directives.purchase_equipment(&"uv_light")
	var player: Node = game.get_node("%Player")
	var tools: InspectionTools = player.get_node("%InspectionTools") as InspectionTools
	if not tools.toggle_uv():
		return _fail("Solo UV light failed to turn on.", game)
	tools.aim_uv_at(tools.global_position + Vector3(0.4, -0.3, -1.0))
	var uv_beam: SpotLight3D = tools.get_node("%UvBeam") as SpotLight3D
	if uv_beam.rotation.is_zero_approx():
		return _fail("UV beam did not aim toward inspection point.", game)
	tools.reset_uv_aim()
	if not uv_beam.rotation.is_zero_approx():
		return _fail("UV beam did not reset orientation.", game)

	await _teardown(game)
	print("CHECKED: solo opener, confiscator, chute E-slide, and UV aiming")
	return true


func _fail(message: String, game: Node3D = null) -> bool:
	printerr("FAIL: ", message)
	if is_instance_valid(game):
		game.queue_free()
	return false
