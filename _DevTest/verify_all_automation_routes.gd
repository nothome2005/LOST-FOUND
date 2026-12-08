extends SceneTree

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var game_scene: PackedScene = load("res://scenes/world/main.tscn") as PackedScene
	var game: Node3D = game_scene.instantiate() as Node3D
	root.add_child(game)
	current_scene = game
	await physics_frame
	game.get_node("LandingSequence").emit_signal("sequence_finished")
	var directives: Node = root.get_node("Directives")
	var line: Node = get_first_node_in_group(&"sorting_conveyor")
	var bench: Node = get_first_node_in_group(&"workbench")
	var lift: ArchiveLiftSystem = get_first_node_in_group(&"archive_lift") as ArchiveLiftSystem
	var receiver: Node3D = lift.get_node_or_null("AutomaticReceiver") as Node3D
	var crane: Node3D = lift.get_node("CraneModel") as Node3D
	directives.set("balance", 40000)
	directives.call("record_tool_experience", &"seals_cut", 3)
	directives.call("record_tool_experience", &"dials_decoded", 3)
	directives.call("record_tool_experience", &"padlocks_picked", 3)
	directives.call("record_tool_experience", &"items_confiscated", 6)
	directives.call("record_tool_experience", &"green_sorted", 12)

	# 0A. Standalone conveyor + manual bench opener modular state & Workbench InspectionView clearance
	for id: StringName in [&"seal_cutters", &"conveyor", &"opener"]:
		if not directives.call("purchase_equipment", id):
			_fail("Could not install %s." % id)
			return
	if not line.get_node("%EntryManual").visible or not line.get_node("%RailSolid").visible or not line.get_node("%TrayBridge").visible or line.get_node("%DiverterBay").visible:
		_fail("Standalone conveyor modular parts mismatch.")
		return
	var intake_tray: Node3D = game.get_node("Hangar").find_child("IntakeTray", true, false) as Node3D
	if intake_tray == null or not intake_tray.visible:
		_fail("IntakeTray must be visible when conveyor is installed without flipper.")
		return
	var bench_opener: Node3D = game.get_node("SortingOperation/Opener") as Node3D
	if not bench_opener.get_node("Model").visible or not bench_opener.get_node("%ManualPedal").visible or bench_opener.get_node("%InlineModel").visible:
		_fail("Manual bench opener modular parts mismatch.")
		return
	# Verify clean bag placed on bench does not collide with manual opener and can be inspected
	var bench_bag: Suitcase = _make_bag(&"travel_mug")
	if not bench.call("place_item", bench_bag):
		_fail("Workbench refused suitcase when manual opener is installed.")
		return
	var inspect_view: Node3D = bench.get_node("InspectionView") as Node3D
	var space: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	var ray_q := PhysicsRayQueryParameters3D.create(inspect_view.global_position, bench_bag.global_position + Vector3.UP * 0.08)
	ray_q.exclude = [bench_bag.get_rid()]
	ray_q.collision_mask = 1
	var ray_hit: Dictionary = space.intersect_ray(ray_q)
	if not ray_hit.is_empty():
		_fail("InspectionView ray to suitcase obstructed by collider: %s" % ray_hit.get("collider"))
		return
	bench_bag.picked_up.emit()
	bench_bag.queue_free()
	await physics_frame
	print("OK 0A: standalone conveyor & manual opener + InspectionView clear")

	# 0B. Verify Flipper (without closed loop) hides floor hatch & routes flagged bag to ManualReviewQueue (NEVER player Workbench!)
	for id: StringName in [&"fast_motor", &"scanner", &"flipper"]:
		if not directives.call("purchase_equipment", id):
			_fail("Could not install %s." % id)
			return
	await physics_frame
	await physics_frame
	if lift.hatch != null and lift.hatch.visible:
		_fail("ArchiveHatch must be hidden when AutomaticReceiver replaces the manual lift!")
		return
	var queue: ManualReviewQueue = game.get_node("SortingOperation/ManualReviewQueue") as ManualReviewQueue
	if not queue.visible:
		_fail("ManualReviewQueue must be visible when Flipper is installed.")
		return
	var early_hit: Suitcase = _make_bag(&"wristwatch")
	if not line.call("place_item", early_hit):
		_fail("Sorting line refused early flagged bag.")
		return
	await create_timer(2.8).timeout
	if not is_instance_valid(early_hit) or not early_hit.visible or queue.pending_count() != 1 or is_instance_valid(bench.get("item")):
		_fail("Flipper without closed loop must keep flagged bag visibly on ManualReviewQueue and leave player Workbench empty! valid=%s pending=%d bench=%s" % [is_instance_valid(early_hit), queue.pending_count(), bench.get("item")])
		return
	queue.toggle_door()
	var retrieved: Suitcase = bench.get("item") as Suitcase
	if is_instance_valid(retrieved):
		retrieved.picked_up.emit()
		retrieved.queue_free()
	await physics_frame
	print("OK 0B-early: closed floor hatch hidden + flipper routes flagged bag to ReviewQueue without touching player Workbench")

	# 0C. Purchase remaining upgrades (completing closed left-side Auto-Workbench loop + right-side Chute)
	for id: StringName in [
		&"uv_light", &"lockpick", &"decoder",
		&"confiscator", &"chute",
		&"turtle", &"turtle_capacity_2", &"turtle_capacity_3",
		&"turtle_speed_2", &"turtle_speed_3", &"vacuum",
		&"tape_player", &"cassette_set", &"coffee_maker", &"desk_fan",
	]:
		if not directives.call("purchase_equipment", id):
			_fail("Could not install %s." % id)
			return
	if line.get_node("%EntryManual").visible or line.get_node("%RailSolid").visible or line.get_node("%TrayBridge").visible or not line.get_node("%DiverterBay").visible:
		_fail("Connected conveyor modular parts mismatch.")
		return
	if intake_tray.visible:
		_fail("IntakeTray must hide when flipper connects conveyor to diverter bay.")
		return
	if bench_opener.get_node("Model").visible or bench_opener.get_node("%ManualPedal").visible or not bench_opener.get_node("%InlineModel").visible:
		_fail("Inline press opener modular parts mismatch.")
		return
	if not game.get_node("SortingOperation/%AutoRedTube").visible:
		_fail("AutoRedTube must be visible in closed left-side Auto-Workbench setup.")
		return
	if not receiver.get_node("%MainBranch").visible or not receiver.get_node("%AutoBranch").visible or not receiver.get_node("%WorkshopFull").visible or receiver.get_node("%CapMain").visible or receiver.get_node("%CapWorkshop").visible or receiver.get_node("%CapAuto").visible:
		_fail("ArchiveReceiver modular branches mismatch for full conveyor + auto-workbench + chute setup.")
		return
	await physics_frame
	await physics_frame
	# Verify solid player-height physics collision across conveyor, left-side Auto-Workbench, AutoBranch, right-side Chute, MainBranch, and LiftTower
	var space_p: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	for probe_pos: Vector3 in [
		Vector3(-2.50, 0.50, 0.0),    # SortingConveyor
		Vector3(-1.22, 0.50, -1.91),  # Left-Side Auto-Workbench (InlineOpener)
		Vector3(-1.22, 0.50, -3.20),  # Left-Side AutoBranch return
		Vector3(2.65, 0.50, -1.49),   # Right-Side Chute
		Vector3(-2.50, 0.50, -3.10),  # Straight MainBranch
		Vector3(2.65, 1.50, -3.42),   # Right-Side LiftTower
		Vector3(0.0, 3.38, -3.42),    # Overhead Return Bridge
	]:
		var pq := PhysicsPointQueryParameters3D.new()
		pq.position = probe_pos
		pq.collision_mask = 1
		if space_p.intersect_point(pq).is_empty():
			_fail("Missing player-height collision on equipment at world %s!" % probe_pos)
			return
	print("OK 0C: connected modular variants + solid collisions verified")

	if not receiver.visible or crane.visible:
		_fail("Archive receiver did not replace manual crane.")
		return

	var stored: Array[int] = []
	receiver.connect(&"case_stored", func(luggage: Suitcase) -> void:
		var local_pose: Vector3 = receiver.to_local(luggage.global_position)
		if receiver.is_ancestor_of(luggage) and local_pose.y < 0.0 and local_pose.z > 0.0 and not luggage.opening.is_lid_open():
			stored.append(luggage.get_instance_id()))

	# 1. Clean bag through conveyor -> MainBranch -> archive
	var clean: Suitcase = _make_bag(&"travel_mug")
	var clean_id: int = clean.get_instance_id()
	var starting_balance: int = directives.get("balance")
	if not line.call("place_item", clean):
		_fail("Sorting line refused clean bag.")
		return
	var entered_receiver: bool = false
	for frame: int in range(220):
		await physics_frame
		if not is_instance_valid(clean):
			break
		if receiver.is_ancestor_of(clean) and receiver.to_local(clean.global_position).z > -0.65:
			entered_receiver = true
	if not entered_receiver or stored.count(clean_id) != 1 or is_instance_valid(clean) or directives.get("balance") != starting_balance + lift.processing_credit:
		_fail("Clean bag failed MainBranch delivery: entered=%s count=%d valid=%s bal=%d" % [
			entered_receiver, stored.count(clean_id), is_instance_valid(clean), directives.get("balance")
		])
		return
	print("OK 1: clean bag conveyor -> MainBranch -> archive")

	# 2. Wanted bag through conveyor -> flipper -> Left-Side Auto-Workbench -> AutoRedTube -> AutoBranch -> archive (player Workbench stays empty!)
	var wanted: Suitcase = _make_bag(&"wristwatch")
	var wanted_id: int = wanted.get_instance_id()
	if not line.call("place_item", wanted):
		_fail("Sorting line refused wanted bag.")
		return
	await create_timer(5.5).timeout
	var log_entries: Array = directives.get("confiscation_log")
	if is_instance_valid(wanted) or stored.count(wanted_id) != 1 or log_entries.is_empty() or log_entries.back().get("item_id") != &"wristwatch" or is_instance_valid(bench.get("item")):
		_fail("Left-Side Auto-Workbench/AutoRedTube/AutoBranch failed for wanted bag: valid=%s stored=%d log=%s bench=%s" % [
			is_instance_valid(wanted), stored.count(wanted_id), log_entries, bench.get("item")
		])
		return
	print("OK 2: wanted bag conveyor -> flipper -> Auto-Workbench -> AutoRedTube -> AutoBranch -> archive (Workbench untouched)")

	# 3. Anomaly -> ManualReviewQueue -> player retrieve -> workbench
	var anomaly: Suitcase = _make_bag(&"sealed_dispatch")
	if not line.call("place_item", anomaly):
		_fail("Sorting line refused anomaly.")
		return
	await create_timer(3.5).timeout
	if not is_instance_valid(anomaly) or queue.pending_count() != 1 or is_instance_valid(bench.get("item")):
		_fail("Anomaly did not stay physically visible on review queue: valid=%s pending=%d" % [is_instance_valid(anomaly), queue.pending_count()])
		return
	var player: CharacterBody3D = game.get_node("%Player") as CharacterBody3D
	var camera: Camera3D = player.get_node("%Camera3D") as Camera3D
	var interaction: RayCast3D = player.get_node("%Interaction") as RayCast3D
	camera.look_at_from_position(Vector3(0.45, 0.14, -4.45), queue.global_position + Vector3.UP * 0.08)
	interaction.call("interact")
	anomaly = bench.get("item") as Suitcase
	if not is_instance_valid(anomaly) or queue.pending_count() != 0:
		_fail("Player interaction did not retrieve anomaly from ReviewQueue HitBox.")
		return
	print("OK 3: anomaly -> ReviewQueue -> retrieve to workbench")

	# 3B. Once exclusive item is discovered, another bag with the same item is handled automatically (not held for manual review)
	directives.call("record_item_discovered", &"sealed_dispatch")
	var seen_exclusive: Suitcase = _make_bag(&"sealed_dispatch")
	var seen_exclusive_id: int = seen_exclusive.get_instance_id()
	if seen_exclusive.requires_manual_review():
		_fail("Already-discovered exclusive item must no longer require manual review.")
		return
	if not line.call("place_item", seen_exclusive):
		_fail("Sorting line refused bag with already-discovered exclusive item.")
		return
	await create_timer(3.5).timeout
	if is_instance_valid(seen_exclusive) or stored.count(seen_exclusive_id) != 1 or queue.pending_count() != 0:
		_fail("Bag with already-discovered exclusive item was not archived automatically: valid=%s stored=%d pending=%d" % [
			is_instance_valid(seen_exclusive), stored.count(seen_exclusive_id), queue.pending_count()
		])
		return
	print("OK 3B: already-discovered exclusive item handled automatically without ManualReviewQueue")

	# Clear bench by queuing empty bag on chute directly
	var empty: Suitcase = _make_bag(&"")
	var empty_id: int = empty.get_instance_id()
	var chute: Node = game.get_node("SortingOperation/Chute")
	if not chute.call("place_item", empty):
		_fail("Chute refused empty bag.")
		return
	await create_timer(3.2).timeout
	if is_instance_valid(empty) or stored.count(empty_id) != 1:
		_fail("Chute did not deliver empty bag to archive: valid=%s stored=%d" % [is_instance_valid(empty), stored.count(empty_id)])
		return
	print("OK 4: chute -> WorkshopPress -> archive")

	# 4. Physical drop onto chute sensor
	var pushed: Suitcase = _make_bag(&"")
	var pushed_id: int = pushed.get_instance_id()
	pushed.global_position = (chute as Node3D).global_position + Vector3.UP * 1.15
	pushed.freeze = false
	await create_timer(3.4).timeout
	if is_instance_valid(pushed) or stored.count(pushed_id) != 1:
		_fail("Dropped empty bag did not trigger chute sensor -> archive: valid=%s stored=%d" % [is_instance_valid(pushed), stored.count(pushed_id)])
		return
	print("OK 5: dropped bag -> chute sensor -> archive")

	# 5. FIFO loose FindItem pool (max 12 loose items; DisplayShelf items excluded)
	var find_scene: PackedScene = load("res://scenes/items/find_item.tscn") as PackedScene
	var mug_data: Resource = load("res://resources/finds/travel_mug.tres")
	var shelf: DisplayShelf = get_first_node_in_group(&"display_shelf") as DisplayShelf
	var shelf_item: FindItem = find_scene.instantiate() as FindItem
	game.add_child(shelf_item)
	shelf_item.setup_item(mug_data)
	shelf.place_item(shelf_item)
	var loose_items: Array[FindItem] = []
	for i: int in range(14):
		var fi: FindItem = find_scene.instantiate() as FindItem
		game.add_child(fi)
		fi.setup_item(mug_data)
		fi.place(Transform3D(Basis.IDENTITY, Vector3(1.5, 0.5, 0.5 + float(i) * 0.1)))
		loose_items.append(fi)
	await process_frame
	if not is_instance_valid(shelf_item):
		_fail("DisplayShelf item must never be evicted by loose FIFO pool.")
		return
	if is_instance_valid(loose_items[0]) or is_instance_valid(loose_items[1]):
		_fail("Oldest 2 loose FindItems (FIFO) were not evicted when exceeding 12.")
		return
	for idx: int in range(2, 14):
		if not is_instance_valid(loose_items[idx]):
			_fail("Newer loose FindItem %d should remain in FIFO pool." % idx)
			return
	print("OK 6: FIFO loose FindItem pool (max 12, DisplayShelf excluded)")

	print("ALL ROUTES PASSED!")
	game.queue_free()
	await process_frame
	quit()


func _make_bag(item_id: StringName) -> Suitcase:
	var source: PackedScene = load("res://scenes/items/spinner_suitcase.tscn") as PackedScene
	var bag: Suitcase = source.instantiate() as Suitcase
	var manifest: BaggageContentsData = BaggageContentsData.new()
	manifest.is_generated = true
	if not item_id.is_empty():
		manifest.add_or_update_record(item_id, Transform3D(Basis.IDENTITY, Vector3(0, 0.12, 0)))
	bag.contents_data = manifest
	bag.position = Vector3(-1.6, 0.10, 1.30)
	current_scene.add_child(bag)
	return bag


func _fail(message: String) -> void:
	printerr(message)
	quit(1)
