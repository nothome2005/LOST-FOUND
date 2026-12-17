extends SceneTree

## Comprehensive verification for:
## 1) Suitcase -> PileBag -> MultiMesh -> PileBag -> Suitcase round-trip (freeze stays false!).
## 2) Gravity & stacking physics: removing support under a demoted PileBag makes it fall naturally.
## 3) LuggageCart (slotted) & TerminalBaggageCart (flatbed) protection from demote-break, MultiMesh, and Vacuum.
## 4) Ramp, mid-air throw, open-lid, and player focus safety guards.
## 5) GroundVacuum sweeping player-touched bags in hold, ramp, and apron (not hangar, not carts).
## 6) Stress test: 120 unpacked Suitcases -> 0 live Suitcases, MultiMesh consolidation, Vacuum pull, player proximity.

const BAG_SCENES: Array[String] = [
	"res://scenes/items/spinner_suitcase.tscn",
	"res://scenes/items/duck_bag.tscn",
	"res://scenes/items/travel_duffel.tscn",
	"res://scenes/items/leather_trunk.tscn",
	"res://scenes/items/metal_case.tscn",
]


func _initialize() -> void:
	_run.call_deferred()


func _fail(msg: String) -> void:
	printerr("FAIL: ", msg)
	quit(1)


func _run() -> void:
	var main_scene: PackedScene = load("res://scenes/world/main.tscn") as PackedScene
	var main: Node3D = main_scene.instantiate() as Node3D
	root.add_child(main)
	current_scene = main
	await physics_frame
	await physics_frame

	var plane: An225Mriya = main.get_node("Aircraft") as An225Mriya
	var player: CharacterBody3D = main.get_node("%Player") as CharacterBody3D
	var optimizer: WorldBaggageOptimizer = main.get_node("WorldBaggageOptimizer") as WorldBaggageOptimizer
	var vacuum: GroundVacuum = main.get_node("SortingOperation/Vacuum") as GroundVacuum
	var luggage_cart: LuggageCart = main.get_node("LuggageCart") as LuggageCart
	var term_cart: TerminalBaggageCart = main.get_node("TerminalBaggageCart") as TerminalBaggageCart
	var economy: DirectiveEconomy = root.get_node("Directives") as DirectiveEconomy

	if optimizer == null:
		_fail("WorldBaggageOptimizer not found in main.tscn.")
		return

	plane.reveal()
	plane.is_ramp_open = true
	plane.cargo_accessible = true
	await physics_frame

	# --- TEST 1: Reversible state transfer + demote (freeze=false) + MultiMesh round-trip ---
	var test_color: Color = Color(0.82, 0.24, 0.19, 1.0)
	var bag_a: Suitcase = (load(BAG_SCENES[0]) as PackedScene).instantiate() as Suitcase
	bag_a.bag_color = test_color
	bag_a.has_sticker = true
	bag_a.sticker_index = 3
	bag_a.has_tag = false
	bag_a.tag_index = -1
	bag_a.shipment_seed = 424242
	bag_a.set_meta(&"scanner_cleared", true)
	bag_a.set_meta(&"conveyor_checked", true)
	main.add_child(bag_a)
	bag_a.global_position = Vector3(12.0, 0.25, 6.0)
	bag_a.linear_velocity = Vector3.ZERO
	bag_a.angular_velocity = Vector3.ZERO
	bag_a.sleeping = true

	player.global_position = Vector3(0.0, 0.05, 4.5) # 12m away (> 3.5m demote, < 16m collapse)
	for _i: int in range(10):
		optimizer.run_optimization_tick(0.5)
	await process_frame

	if is_instance_valid(bag_a) and not bag_a.is_queued_for_deletion():
		_fail("Idle sleeping Suitcase at 12m was not demoted to PileBag.")
		return

	var demoted_pile: PileBag = _find_bag_by_seed(424242) as PileBag
	if demoted_pile == null:
		_fail("Demoted PileBag with seed 424242 not found.")
		return
	if demoted_pile.freeze:
		_fail("Demoted PileBag MUST NOT be frozen (freeze=true breaks gravity & stacking)!")
		return
	if InteractionQueries.is_frozen_luggage(demoted_pile):
		_fail("Demoted PileBag must allow stacking other bags on top of it!")
		return
	if not demoted_pile.bag_color.is_equal_approx(test_color) or not demoted_pile.has_sticker or demoted_pile.sticker_index != 3 or demoted_pile.has_tag or not demoted_pile.has_meta(&"scanner_cleared"):
		_fail("Demoted PileBag lost visual or workflow state.")
		return
	print("OK 1: Suitcase -> PileBag demotion preserved state with freeze=false")

	# Move player far away (> 16m) so sleeping PileBag collapses into MultiMesh.
	player.global_position = Vector3(-8.0, 0.05, 4.5) # 20m away
	demoted_pile.sleeping = true
	for _i: int in range(6):
		optimizer.run_optimization_tick(0.5)
	await process_frame
	if optimizer.get_collapsed_count() < 1 or (is_instance_valid(demoted_pile) and not demoted_pile.is_queued_for_deletion()):
		_fail("Distant sleeping PileBag did not collapse into MultiMesh (collapsed=%d)." % optimizer.get_collapsed_count())
		return
	print("OK 2: Distant sleeping PileBag collapsed into MultiMesh")

	# Move player close (< 12m) so MultiMesh expands back into an unfrozen physical PileBag.
	player.global_position = Vector3(6.0, 0.05, 6.0) # 6m away
	optimizer.run_optimization_tick(0.5)
	await process_frame
	var expanded_pile: PileBag = _find_bag_by_seed(424242) as PileBag
	if expanded_pile == null or expanded_pile.freeze or optimizer.get_collapsed_count() != 0:
		_fail("Collapsed bag did not re-expand as an unfrozen physical PileBag.")
		return
	var re_live: Suitcase = expanded_pile.prepare_live() as Suitcase
	expanded_pile.queue_free()
	await process_frame
	if re_live == null or re_live.shipment_seed != 424242 or not re_live.has_meta(&"scanner_cleared") or re_live.has_tag:
		_fail("Re-promoted Suitcase lost state after full round-trip.")
		return
	re_live.queue_free()
	await process_frame
	print("OK 3: Full Suitcase -> PileBag -> MultiMesh -> PileBag -> Suitcase round-trip verified")

	# --- TEST 2: Gravity & stacking — removing support under a demoted PileBag makes it fall! ---
	player.global_position = Vector3(0.0, 0.05, 4.5)
	var bottom_bag: Suitcase = (load(BAG_SCENES[0]) as PackedScene).instantiate() as Suitcase
	bottom_bag.shipment_seed = 555001
	main.add_child(bottom_bag)
	bottom_bag.global_position = Vector3(10.0, 0.05, 4.5)
	bottom_bag.sleeping = true

	var top_bag: Suitcase = (load(BAG_SCENES[0]) as PackedScene).instantiate() as Suitcase
	top_bag.shipment_seed = 555002
	main.add_child(top_bag)
	top_bag.global_position = Vector3(10.0, 0.42, 4.5)
	top_bag.sleeping = true

	for _i: int in range(10):
		optimizer.run_optimization_tick(0.5)
	await process_frame
	var bottom_pile: PileBag = _find_bag_by_seed(555001) as PileBag
	var top_pile: PileBag = _find_bag_by_seed(555002) as PileBag
	if bottom_pile == null or top_pile == null:
		_fail("Stacked Suitcases did not demote to PileBags.")
		return
	var start_top_y: float = top_pile.global_position.y
	# Remove bottom support directly (simulating knock-out without _disturb_pile).
	bottom_pile.queue_free()
	top_pile.sleeping = false
	for _f: int in range(35):
		await physics_frame
	if top_pile.global_position.y > start_top_y - 0.15:
		_fail("Top PileBag stuck in mid-air after support removed! start_y=%.2f end_y=%.2f" % [start_top_y, top_pile.global_position.y])
		return
	top_pile.queue_free()
	await process_frame
	print("OK 4: Demoted stacked PileBag falls naturally under gravity when support is removed")

	# --- TEST 3: Mid-air falling bag NEVER freezes or demotes ---
	var air_bag: Suitcase = (load(BAG_SCENES[1]) as PackedScene).instantiate() as Suitcase
	air_bag.shipment_seed = 555003
	main.add_child(air_bag)
	air_bag.global_position = Vector3(14.0, 4.0, 6.0)
	air_bag.sleeping = false
	for _i: int in range(10):
		optimizer.run_optimization_tick(0.5)
	for _f: int in range(30):
		await physics_frame
	if not is_instance_valid(air_bag) or air_bag.freeze or air_bag.global_position.y > 3.4:
		_fail("Falling Suitcase froze or stalled in mid-air (y=%.2f)." % (air_bag.global_position.y if is_instance_valid(air_bag) else -1.0))
		return
	air_bag.queue_free()
	await process_frame
	print("OK 5: Mid-air falling Suitcase never freezes or demotes before landing")

	# --- TEST 4: LuggageCart (slotted) protection ---
	var cart_bag_1: Suitcase = (load(BAG_SCENES[0]) as PackedScene).instantiate() as Suitcase
	cart_bag_1.shipment_seed = 666001
	main.add_child(cart_bag_1)
	if not luggage_cart.load_bag(cart_bag_1):
		_fail("LuggageCart failed to load bag.")
		return
	player.global_position = Vector3(25.0, 0.05, 5.0)
	for _i: int in range(16):
		optimizer.run_optimization_tick(0.5)
	await process_frame
	if not is_instance_valid(cart_bag_1) or luggage_cart.get_bag_count() != 1 or not luggage_cart.is_ancestor_of(cart_bag_1):
		_fail("Optimizer corrupted LuggageCart slot! valid=%s count=%d" % [is_instance_valid(cart_bag_1), luggage_cart.get_bag_count()])
		return
	cart_bag_1.queue_free()
	await process_frame
	print("OK 6: LuggageCart slots remain 100% intact under optimization")

	# --- TEST 5: TerminalBaggageCart (flatbed) protection from MultiMesh, freeze, and Vacuum ---
	var term_bag: Suitcase = (load(BAG_SCENES[2]) as PackedScene).instantiate() as Suitcase
	term_bag.shipment_seed = 666002
	main.add_child(term_bag)
	term_bag.global_position = term_cart.global_position + Vector3(0.0, 0.35, 0.0)
	await physics_frame
	await physics_frame
	term_bag.sleeping = true

	player.global_position = Vector3(0.0, 0.05, 4.5) # > 21m away from TerminalBaggageCart
	for _i: int in range(16):
		optimizer.run_optimization_tick(0.5)
	await process_frame
	var term_after: BaggageBase = _find_bag_by_seed(666002)
	if term_after == null or term_after.is_queued_for_deletion() or term_after.freeze:
		_fail("Bag on TerminalBaggageCart was frozen or collapsed into MultiMesh! found=%s" % [term_after != null])
		return

	# Push TerminalBaggageCart and stop -> bag moves with cart and stays unfrozen.
	player.global_position = term_cart.global_position + Vector3(0.0, 0.05, 1.4)
	if not term_cart.start_push(player):
		_fail("TerminalBaggageCart.start_push failed.")
		return
	term_cart.global_position += Vector3(1.5, 0.0, 0.0)
	term_cart.stop_push()
	await physics_frame
	if term_after.freeze or term_after.global_position.distance_to(term_cart.global_position) > 1.5:
		_fail("TerminalBaggageCart bag detached or remained frozen after push/stop.")
		return
	print("OK 7: TerminalBaggageCart bags stay physical, move with cart, and never collapse")

	# --- TEST 6: Ramp bag never collapses into MultiMesh; focused bag never demotes ---
	var ramp_sleep_bag: PileBag = (load("res://scenes/items/spinner_suitcase_pile.tscn") as PackedScene).instantiate() as PileBag
	ramp_sleep_bag.shipment_seed = 666003
	main.add_child(ramp_sleep_bag)
	ramp_sleep_bag.global_position = plane.to_global(Vector3(0.0, 2.8, -30.0))
	ramp_sleep_bag.sleeping = true

	var focused_bag: Suitcase = (load(BAG_SCENES[0]) as PackedScene).instantiate() as Suitcase
	focused_bag.shipment_seed = 666004
	main.add_child(focused_bag)
	focused_bag.global_position = Vector3(10.0, 0.25, 4.5)
	focused_bag.sleeping = true
	var interaction: Node = player.get("interaction") as Node
	if interaction != null:
		interaction.set("_last_focus", focused_bag)

	player.global_position = Vector3(0.0, 0.05, 4.5)
	for _i: int in range(12):
		optimizer.run_optimization_tick(0.5)
	await process_frame
	if not is_instance_valid(ramp_sleep_bag) or ramp_sleep_bag.is_queued_for_deletion():
		_fail("Ramp bag collapsed into MultiMesh (would float if ramp moves!).")
		return
	if not is_instance_valid(focused_bag) or focused_bag.is_queued_for_deletion():
		_fail("Focused Suitcase under player crosshair was demoted!")
		return
	if interaction != null:
		interaction.set("_last_focus", null)
	ramp_sleep_bag.queue_free()
	focused_bag.queue_free()
	await process_frame
	print("OK 8: Ramp bags never collapse and focused bags never demote")

	# --- TEST 7: GroundVacuum sweeps touched bags (hold + ramp + apron) and ignores hangar & cart bags ---
	var volume: CargoVolume = plane.cargo_hold.get_node("CargoVolume") as CargoVolume
	var exposed: PileBag = volume.nearest_exposed_bag(plane.cargo_exit.global_position) as PileBag
	var touched_hold_bag: Suitcase = exposed.prepare_live() as Suitcase
	exposed.queue_free()
	await physics_frame
	if volume.node_pool.is_ancestor_of(touched_hold_bag):
		_fail("Touched CargoVolume bag was trapped inside CargoNodePool!")
		return
	touched_hold_bag.global_position = plane.to_global(Vector3(0.0, 5.4, -22.0))
	touched_hold_bag.shipment_seed = 777001

	var ramp_bag: Suitcase = (load(BAG_SCENES[1]) as PackedScene).instantiate() as Suitcase
	ramp_bag.shipment_seed = 777002
	main.add_child(ramp_bag)
	ramp_bag.global_position = plane.to_global(Vector3(0.0, 2.8, -30.0))

	var apron_bag_1: Suitcase = (load(BAG_SCENES[2]) as PackedScene).instantiate() as Suitcase
	apron_bag_1.shipment_seed = 777003
	main.add_child(apron_bag_1)
	apron_bag_1.global_position = Vector3(36.0, 0.3, 6.0)

	var apron_bag_2: Suitcase = (load(BAG_SCENES[3]) as PackedScene).instantiate() as Suitcase
	apron_bag_2.shipment_seed = 777004
	main.add_child(apron_bag_2)
	apron_bag_2.global_position = Vector3(30.0, 0.3, 8.0)

	var hangar_bag: Suitcase = (load(BAG_SCENES[4]) as PackedScene).instantiate() as Suitcase
	hangar_bag.shipment_seed = 777999
	main.add_child(hangar_bag)
	hangar_bag.global_position = Vector3(0.5, 0.3, 1.0)

	if plane.nearest_cargo() != touched_hold_bag:
		_fail("An225Mriya.nearest_cargo() did not prioritize touched bag inside the hold.")
		return

	economy.balance = 20000
	economy.purchase_equipment(&"conveyor")
	economy.purchase_equipment(&"turtle")
	economy.purchase_equipment(&"vacuum")
	await physics_frame

	vacuum.pull_from(plane, false)
	await physics_frame

	var swept_count: int = 0
	for b: BaggageBase in [touched_hold_bag, ramp_bag, apron_bag_1, apron_bag_2]:
		if is_instance_valid(b) and vacuum.is_ancestor_of(b):
			swept_count += 1
	if swept_count != 4:
		_fail("GroundVacuum did not sweep all 4 touched outdoor & hold bags (swept=%d/4)." % swept_count)
		return
	if vacuum.is_ancestor_of(hangar_bag) or vacuum.is_ancestor_of(term_after):
		_fail("GroundVacuum illegally swept a hangar bag or a bag resting on TerminalBaggageCart!")
		return
	hangar_bag.queue_free()
	term_after.queue_free()
	for b: BaggageBase in [touched_hold_bag, ramp_bag, apron_bag_1, apron_bag_2]:
		if is_instance_valid(b):
			b.queue_free()
	await process_frame
	print("OK 9: GroundVacuum swept all 4 touched bags (hold + ramp + apron) and respected hangar & cart")

	# --- TEST 8: Stress test — 120 unpacked sleeping Suitcases dumped on the apron ---
	player.global_position = Vector3(0.0, 0.05, 4.5)
	var preloaded_scenes: Array[PackedScene] = []
	for p: String in BAG_SCENES:
		preloaded_scenes.append(load(p) as PackedScene)

	var t0: int = Time.get_ticks_msec()
	for i: int in range(120):
		var s: Suitcase = preloaded_scenes[i % preloaded_scenes.size()].instantiate() as Suitcase
		s.shipment_seed = 900000 + i
		main.add_child(s)
		var col: int = i % 12
		var row: int = i / 12
		s.global_position = Vector3(24.0 + float(col) * 1.1, 0.35, 1.0 + float(row) * 1.1)
		s.linear_velocity = Vector3.ZERO
		s.angular_velocity = Vector3.ZERO
		s.sleeping = true

	for _tick: int in range(25):
		optimizer.run_optimization_tick(0.5)
	# Let Jolt run physics so demoted PileBags verify ground support and go to sleep naturally.
	for _f: int in range(60):
		await physics_frame
	for _tick: int in range(20):
		optimizer.run_optimization_tick(0.5)
	await process_frame
	var elapsed_ms: int = Time.get_ticks_msec() - t0

	var remaining_live: int = optimizer.get_live_suitcase_count()
	var collapsed: int = optimizer.get_collapsed_count()
	if remaining_live > 0 or collapsed < 115:
		_fail("Stress test failed: remaining_live=%d collapsed=%d" % [remaining_live, collapsed])
		return
	print("OK 10: Stress test 120 unpacked Suitcases -> 0 live, %d MultiMesh instances (%d ms)" % [collapsed, elapsed_ms])

	# Verify GroundVacuum pulls directly from MultiMesh.
	economy.purchase_equipment(&"fast_motor")
	vacuum._wave_timer.stop()
	vacuum._buffer.clear()
	vacuum._in_flight = 0
	var before_collapsed: int = optimizer.get_collapsed_count()
	vacuum.pull_from(plane, true)
	await physics_frame
	var after_collapsed: int = optimizer.get_collapsed_count()
	if before_collapsed - after_collapsed != vacuum.batch_capacity:
		_fail("GroundVacuum did not pull %d bags from MultiMesh (before=%d after=%d)." % [
			vacuum.batch_capacity, before_collapsed, after_collapsed
		])
		return
	print("OK 11: GroundVacuum materialized and pulled %d bags from MultiMesh" % vacuum.batch_capacity)

	main.queue_free()
	await process_frame
	economy.owned_equipment.clear()
	print("ALL PASS: carts, gravity physics, safety guards, vacuum sweep, and 120-bag stress verified!")
	quit(0)


func _find_bag_by_seed(seed_val: int) -> BaggageBase:
	for node: Node in get_nodes_in_group(&"luggage"):
		var bag: BaggageBase = node as BaggageBase
		if is_instance_valid(bag) and not bag.is_queued_for_deletion() and bag.shipment_seed == seed_val:
			return bag
	return null
