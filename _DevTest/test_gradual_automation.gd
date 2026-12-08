extends SceneTree

## Verifies every gradual & standalone automation upgrade stage in main.tscn.

const MAIN_SCENE: String = "res://scenes/world/main.tscn"
const SUITCASE_SCENE: String = "res://scenes/items/spinner_suitcase.tscn"
const TRUNK_SCENE: String = "res://scenes/items/leather_trunk.tscn"
const METAL_SCENE: String = "res://scenes/items/metal_case.tscn"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	if not await _test_stage_1_standalone_conveyor():
		quit(1)
		return
	if not await _test_stage_2_turtle_alone_and_with_conveyor():
		quit(1)
		return
	if not await _test_stage_3_conveyor_plus_scanner_without_flipper():
		quit(1)
		return
	if not await _test_stage_4_standalone_confiscator_without_opener():
		quit(1)
		return
	if not await _test_stage_5_standalone_opener_and_desk_fan():
		quit(1)
		return
	if not await _test_stage_6_fast_motor_overdrive_and_flipper_drain():
		quit(1)
		return
	print("PASS: all 6 gradual automation & standalone upgrade stages verified")
	quit(0)


func _reset_economy() -> DirectiveEconomy:
	var d: DirectiveEconomy = root.get_node("Directives") as DirectiveEconomy
	d.owned_equipment.clear()
	d.tool_experience.clear()
	d.discovered_items.clear()
	d.sorting_streak = 0
	d.consecutive_errors = 0
	d.equipment_available = false
	d.balance = 30000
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
	await physics_frame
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


func _test_stage_1_standalone_conveyor() -> bool:
	var economy: DirectiveEconomy = _reset_economy()
	var game: Node3D = await _boot_main()
	if not economy.purchase_equipment(&"conveyor"):
		return _fail("Stage 1: could not purchase standalone conveyor.", game)

	var line: SortingConveyor = get_first_node_in_group(&"sorting_conveyor") as SortingConveyor
	var tray: IntakeTray = get_first_node_in_group(&"intake_tray") as IntakeTray
	var bench: StaticBody3D = get_first_node_in_group(&"workbench") as StaticBody3D
	var lift: ArchiveLiftSystem = get_first_node_in_group(&"archive_lift") as ArchiveLiftSystem

	# 1A. Multi-bag queue on base conveyor WITHOUT fast_motor
	var b1: Suitcase = _make_suitcase(SUITCASE_SCENE, [&"travel_mug"])
	var b2: Suitcase = _make_suitcase(SUITCASE_SCENE, [&"travel_mug"])
	var b3: Suitcase = _make_suitcase(SUITCASE_SCENE, [&"travel_mug"])
	game.add_child(b1)
	game.add_child(b2)
	game.add_child(b3)
	if not line.place_item(b1):
		return _fail("Stage 1: base conveyor refused bag 1.", game)
	await create_timer(0.85).timeout
	if not line.place_item(b2):
		return _fail("Stage 1: base conveyor must accept multiple spaced bags without fast_motor!", game)
	await create_timer(0.85).timeout
	if not line.place_item(b3):
		return _fail("Stage 1: base conveyor refused bag 3 in queue.", game)

	await create_timer(3.6).timeout
	if tray.count_total() < 3:
		return _fail("Stage 1: IntakeTray jammed instead of stacking all 3 bags (count=%d)." % tray.count_total(), game)
	if is_instance_valid(bench.get("item")):
		return _fail("Stage 1: standalone conveyor must not teleport bags uninvited to Workbench.", game)
	if not b1.has_meta(&"conveyor_checked") or not "[1 ITEM" in b1.get_opening_prompt():
		return _fail("Stage 1: base conveyor did not stamp basic manifest readout: '%s'" % b1.get_opening_prompt(), game)

	# 1B. Remote Workbench Summon (E on empty Workbench)
	if not bench.call("is_door_available"):
		return _fail("Stage 1: empty Workbench did not expose remote line summon.", game)
	bench.call("toggle_door")
	if not is_instance_valid(bench.get("item")) or tray.count_total() != 2:
		return _fail("Stage 1: Workbench summon did not pull next staged bag (tray=%d)." % tray.count_total(), game)

	# 1C. Express auto-archive of an empty bag placed on base conveyor
	var empty_bag: Suitcase = _make_suitcase(SUITCASE_SCENE, [])
	game.add_child(empty_bag)
	var bal_before: int = economy.balance
	if not line.place_item(empty_bag):
		return _fail("Stage 1: base conveyor refused empty bag.", game)
	var archived: bool = false
	for _i: int in range(55):
		await create_timer(0.5).timeout
		if economy.balance >= bal_before + lift.processing_credit and not is_instance_valid(empty_bag):
			archived = true
			break
	if not archived:
		return _fail("Stage 1: empty bag on base conveyor did not express-archive via manual lift (bal=%d vs %d)." % [economy.balance, bal_before], game)

	await _teardown(game)
	print("OK Stage 1: standalone conveyor multi-bag, 8-bag tray, pre-scan badge, workbench summon, express empty archive")
	return true


func _test_stage_2_turtle_alone_and_with_conveyor() -> bool:
	var economy: DirectiveEconomy = _reset_economy()
	var game: Node3D = await _boot_main()
	var operation: Node3D = game.get_node("SortingOperation") as Node3D
	var baggage_root: Node3D = game.get_node("Baggage") as Node3D
	for c: Node in baggage_root.get_children():
		c.queue_free()
	await process_frame
	operation.set("aircraft", null)

	var bag_a: Suitcase = _make_suitcase(SUITCASE_SCENE, [&"travel_mug"])
	baggage_root.add_child(bag_a)
	bag_a.place(Transform3D(Basis.IDENTITY, Vector3(-1.4, 0.2, 3.6)))
	await physics_frame

	economy.purchase_equipment(&"turtle")
	var turtle_drop: Marker3D = operation.get_node("%TurtleDrop") as Marker3D
	var delivered_near_bench: bool = false
	for _i: int in range(36):
		await create_timer(0.4).timeout
		if is_instance_valid(bag_a) and bag_a.global_position.distance_to(turtle_drop.global_position) < 1.25 and not bag_a.freeze:
			delivered_near_bench = true
			break
	if not delivered_near_bench:
		return _fail("Stage 2A: standalone Turtle did not deliver bag to Workbench staging drop (pos=%s, target=%s)." % [bag_a.global_position, turtle_drop.global_position], game)

	# Now buy Conveyor and verify Turtle loads bag_a directly onto the conveyor belt!
	economy.purchase_equipment(&"conveyor")
	var tray: IntakeTray = get_first_node_in_group(&"intake_tray") as IntakeTray
	var fed_to_conveyor: bool = false
	for _i: int in range(44):
		await create_timer(0.4).timeout
		if tray.count_total() >= 1:
			fed_to_conveyor = true
			break
	if not fed_to_conveyor:
		return _fail("Stage 2B: Turtle + Conveyor did not feed bag directly onto conveyor -> IntakeTray.", game)

	await _teardown(game)
	print("OK Stage 2: Turtle standalone drop near Workbench + Turtle->Conveyor direct feed synergy")
	return true


func _test_stage_3_conveyor_plus_scanner_without_flipper() -> bool:
	var economy: DirectiveEconomy = _reset_economy()
	var game: Node3D = await _boot_main()
	economy.purchase_equipment(&"conveyor")
	economy.purchase_equipment(&"scanner")

	var line: SortingConveyor = get_first_node_in_group(&"sorting_conveyor") as SortingConveyor
	var tray: IntakeTray = get_first_node_in_group(&"intake_tray") as IntakeTray
	var queue: ManualReviewQueue = game.get_node("SortingOperation/ManualReviewQueue") as ManualReviewQueue
	var bench: StaticBody3D = get_first_node_in_group(&"workbench") as StaticBody3D
	var lift: ArchiveLiftSystem = get_first_node_in_group(&"archive_lift") as ArchiveLiftSystem

	var clean: Suitcase = _make_suitcase(SUITCASE_SCENE, [&"travel_mug"])
	var hit: Suitcase = _make_suitcase(SUITCASE_SCENE, [&"wristwatch"])
	game.add_child(clean)
	game.add_child(hit)
	line.place_item(clean)
	await create_timer(0.9).timeout
	line.place_item(hit)
	await create_timer(4.2).timeout

	if tray.count_archivable() != 1 or tray.count_total() != 1:
		return _fail("Stage 3: clean bag did not stage alone on IntakeTray (archivable=%d, total=%d)." % [tray.count_archivable(), tray.count_total()], game)
	if queue.pending_count() != 1:
		return _fail("Stage 3: contraband hit did not separate to ManualReviewQueue without Flipper (pending=%d)." % queue.pending_count(), game)

	# Summon flagged bag straight to Workbench
	bench.call("toggle_door")
	if bench.get("item") != hit or queue.pending_count() != 0:
		return _fail("Stage 3: Workbench summon did not pull flagged hit from ManualReviewQueue.", game)

	# Batch-archive clean bag from IntakeTray via E
	var bal_before: int = economy.balance
	tray.toggle_door()
	var batch_archived: bool = false
	for _i: int in range(55):
		await create_timer(0.5).timeout
		if economy.balance >= bal_before + lift.processing_credit and tray.count_total() == 0:
			batch_archived = true
			break
	if not batch_archived:
		return _fail("Stage 3: IntakeTray batch-archive did not credit clean bag via manual Archive Lift.", game)

	await _teardown(game)
	print("OK Stage 3: Conveyor + Scanner (no Flipper) splits clean->IntakeTray (batch E archive) vs hit->ReviewQueue (Workbench E summon)")
	return true


func _test_stage_4_standalone_confiscator_without_opener() -> bool:
	var economy: DirectiveEconomy = _reset_economy()
	var game: Node3D = await _boot_main()
	# Verify mastery + tool gates block premature purchase!
	if economy.purchase_equipment(&"confiscator"):
		return _fail("Stage 4: Confiscator must require uv_light + 6 confiscations before purchase!", game)
	if economy.purchase_equipment(&"chute"):
		return _fail("Stage 4: Chute must require 12 green-sorted items before purchase!", game)
	# Verify Green Tube streak + first-catalog bonus + sorting error penalty!
	var p1: int = economy.process_scrap_item(&"travel_mug", "Travel Mug", 22)
	if p1 < 25 or economy.sorting_streak != 1:
		return _fail("Stage 4: first Green Tube catalog sort did not award +20 catalog bonus & increment streak (payout=%d, streak=%d)." % [p1, economy.sorting_streak], game)
	for _s: int in range(11):
		economy.process_scrap_item(&"travel_mug", "Travel Mug", 22)
	if economy.get_sorting_streak_multiplier() < 1.5:
		return _fail("Stage 4: 12 clean sorts did not reach 1.5x streak multiplier (mult=%.2f)." % economy.get_sorting_streak_multiplier(), game)
	var bal_pre_err: int = economy.balance
	var fine: int = economy.record_sorting_error(&"wristwatch", "Wristwatch", 15, true)
	if fine != 35 or economy.balance != bal_pre_err - 35 or economy.sorting_streak != 0:
		return _fail("Stage 4: contraband sorting error did not fine 35 CR & reset streak (fine=%d, streak=%d)." % [fine, economy.sorting_streak], game)

	# Unlock confiscator (WITHOUT opener!) via uv_light + 6 confiscations, and chute via 12 green_sorted (already earned!)
	economy.purchase_equipment(&"uv_light")
	economy.record_tool_experience(&"items_confiscated", 6)
	if not economy.purchase_equipment(&"confiscator"):
		return _fail("Stage 4: Magnetic Confiscator Arm must be purchasable standalone without Opener once uv_light + 6 confiscations are met!", game)
	if not economy.purchase_equipment(&"chute"):
		return _fail("Stage 4: Archive Chute did not unlock after 12 Green Tube sorts!", game)

	var bench: StaticBody3D = get_first_node_in_group(&"workbench") as StaticBody3D
	var chute: AutomationStation = game.get_node("SortingOperation/Chute") as AutomationStation
	var trunk: Suitcase = _make_suitcase(TRUNK_SCENE, [&"wristwatch", &"travel_mug"])
	game.add_child(trunk)
	bench.call("place_item", trunk)
	await physics_frame
	for lock: BaggageLock in trunk.opening.locks:
		lock.force_release()
	await create_timer(0.35).timeout
	trunk.opening.call("_set_lid_progress", 0.78)
	await create_timer(1.4).timeout

	if economy.confiscation_log.is_empty():
		return _fail("Stage 4: standalone Confiscator Arm did not extract prohibited wristwatch.", game)
	if not trunk.is_cleared_by_arm() or not "[ARM: CLEAR]" in trunk.get_opening_prompt():
		return _fail("Stage 4: standalone Confiscator Arm did not certify remaining permitted-only bag as ARM: CLEAR.", game)
	if not chute.call("can_accept", trunk):
		return _fail("Stage 4: Archive Chute refused arm-cleared suitcase.", game)

	var archived_before: int = economy.archived_luggage
	chute.toggle_door()
	await create_timer(2.4).timeout
	if economy.archived_luggage <= archived_before:
		return _fail("Stage 4: Archive Chute did not archive arm-cleared suitcase.", game)

	await _teardown(game)
	print("OK Stage 4: standalone Confiscator Arm (no Opener) extracts contraband + certifies ARM: CLEAR for Chute")
	return true


func _test_stage_5_standalone_opener_and_desk_fan() -> bool:
	var economy: DirectiveEconomy = _reset_economy()
	var game: Node3D = await _boot_main()
	if economy.purchase_equipment(&"opener"):
		return _fail("Stage 5: Opener must be blocked without Seal Cutters + 3 seals cut!", game)
	economy.purchase_equipment(&"seal_cutters")
	economy.record_tool_experience(&"seals_cut", 3)
	if not economy.purchase_equipment(&"opener"):
		return _fail("Stage 5: Opener did not unlock after Seal Cutters + 3 seals cut!", game)
	economy.purchase_equipment(&"desk_fan")

	var bench: StaticBody3D = get_first_node_in_group(&"workbench") as StaticBody3D
	var bench_auto: BenchAutomation = game.get_node("SortingOperation/BenchAutomation") as BenchAutomation
	var opener: AutomationStation = game.get_node("SortingOperation/Opener") as AutomationStation
	var fan: AutomationStation = game.get_node("SortingOperation/DeskFan") as AutomationStation

	var metal: Suitcase = _make_suitcase(METAL_SCENE, [&"travel_mug"])
	game.add_child(metal)
	bench.call("place_item", metal)
	await physics_frame
	if not "hydraulic" in opener.get_door_prompt().to_lower():
		return _fail("Stage 5: Opener dynamic prompt missing hydraulic cutter hint: '%s'" % opener.get_door_prompt(), game)
	metal.pick_up(bench)
	metal.queue_free()
	await process_frame

	var normal_bag: Suitcase = _make_suitcase(SUITCASE_SCENE, [&"travel_mug"])
	game.add_child(normal_bag)
	bench.call("place_item", normal_bag)
	await physics_frame
	if not bench_auto.can_operate_manual_opener():
		return _fail("Stage 5: BenchAutomation did not report manual opener ready for closed suitcase.", game)
	bench_auto.trigger_manual_opener()
	await create_timer(0.55).timeout
	if not normal_bag.opening.is_lid_open():
		return _fail("Stage 5: trigger_manual_opener() did not open closed zipper suitcase.", game)
	# Also verify Bench Press can close the open case cleanly so it can be carried again
	bench_auto.trigger_manual_opener()
	await create_timer(0.75).timeout
	if normal_bag.opening.is_lid_open() or not normal_bag.can_pick_up():
		return _fail("Stage 5: trigger_manual_opener() did not close the open case for pickup.", game)

	var fan_anim: AnimationPlayer = fan.get_node("%MachineAnimation") as AnimationPlayer
	var was_playing: bool = fan_anim.is_playing()
	fan.toggle_door()
	if fan_anim.is_playing() == was_playing:
		return _fail("Stage 5: DeskFan toggle_door() did not toggle fan animation state.", game)

	await _teardown(game)
	print("OK Stage 5: standalone Opener dynamic prompt + hotkey trigger + DeskFan toggle")
	return true


func _test_stage_6_fast_motor_overdrive_and_flipper_drain() -> bool:
	var economy: DirectiveEconomy = _reset_economy()
	var game: Node3D = await _boot_main()
	economy.purchase_equipment(&"conveyor")
	economy.purchase_equipment(&"scanner")

	var line: SortingConveyor = get_first_node_in_group(&"sorting_conveyor") as SortingConveyor
	var tray: IntakeTray = get_first_node_in_group(&"intake_tray") as IntakeTray
	var lift: ArchiveLiftSystem = get_first_node_in_group(&"archive_lift") as ArchiveLiftSystem
	var receiver: ArchiveReceiver = lift.get_node("%AutomaticReceiver") as ArchiveReceiver
	var base_roller_speed: float = receiver.roller_speed

	var clean: Suitcase = _make_suitcase(SUITCASE_SCENE, [&"travel_mug"])
	game.add_child(clean)
	line.place_item(clean)
	await create_timer(3.2).timeout
	if tray.count_archivable() != 1:
		return _fail("Stage 6: clean bag did not stage on IntakeTray before Flipper purchase.", game)

	var archived_before: int = economy.archived_luggage
	economy.purchase_equipment(&"flipper")
	economy.purchase_equipment(&"fast_motor")
	var bal_after_purchase: int = economy.balance
	await create_timer(2.8).timeout
	if tray.count_total() != 0 or economy.archived_luggage != archived_before + 1 or economy.balance != bal_after_purchase + lift.processing_credit:
		return _fail("Stage 6: purchasing Flipper did not cleanly drain & archive staged clean bag from IntakeTray (tray=%d, archived=%d vs %d, bal=%d vs %d)." % [tray.count_total(), economy.archived_luggage, archived_before + 1, economy.balance, bal_after_purchase + lift.processing_credit], game)
	if receiver.roller_speed <= base_roller_speed:
		return _fail("Stage 6: Fast Motor overdrive did not increase ArchiveReceiver roller_speed.", game)

	await _teardown(game)
	print("OK Stage 6: Flipper cleanly drains IntakeTray + Fast Motor overdrive scales downstream rollers")
	return true


func _fail(message: String, game: Node3D = null) -> bool:
	printerr("FAIL: ", message)
	if is_instance_valid(game):
		game.queue_free()
	return false
