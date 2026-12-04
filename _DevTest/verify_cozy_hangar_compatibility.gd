extends SceneTree

## Verifies all 23 equipment upgrades, automation routes, Turtle navigation,
## InspectionView clearance, and aisle clearances inside the cozy hangar.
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
	directives.set("balance", 50000)

	# 1. Standalone conveyor + manual bench opener & InspectionView ray clearance
	for id: StringName in [&"conveyor", &"opener"]:
		if not directives.call("purchase_equipment", id):
			_fail("Could not install %s." % id)
			return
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
		_fail("InspectionView ray obstructed by collider: %s" % ray_hit.get("collider"))
		return
	bench_bag.picked_up.emit()
	bench_bag.queue_free()
	await physics_frame
	print("OK 1: standalone conveyor & manual opener + InspectionView clear")

	# 2. Test BaggageTurtle navigation & delivery BEFORE installing vacuum
	for id: StringName in [&"turtle", &"turtle_capacity_2", &"turtle_capacity_3", &"turtle_speed_2", &"turtle_speed_3"]:
		if not directives.call("purchase_equipment", id):
			_fail("Could not install %s." % id)
			return
	await create_timer(5.5).timeout
	var drop_bags: int = game.get_node("SortingOperation").call("_count_drop_pile_bags")
	var turtle: BaggageTurtle = game.get_node("SortingOperation/BaggageTurtle") as BaggageTurtle
	if drop_bags == 0 and turtle.cargo.is_empty() and turtle.state == BaggageTurtle.State.IDLE:
		_fail("BaggageTurtle did not collect or stage any bags in cozy hangar.")
		return
	print("OK 2: BaggageTurtle navigation unobstructed (drop_bags=%d, cargo=%d)" % [drop_bags, turtle.cargo.size()])

	# 3. Purchase ALL remaining upgrades (in dependency order) and verify modular state & solid collisions
	for id: StringName in [
		&"fast_motor", &"scanner", &"flipper",
		&"laser_cutter", &"hydraulic_cutters", &"confiscator", &"chute",
		&"vacuum", &"uv_light", &"seal_cutters", &"lockpick", &"decoder",
		&"tape_player", &"cassette_set", &"coffee_maker", &"desk_fan",
	]:
		if not directives.call("purchase_equipment", id):
			_fail("Could not install %s." % id)
			return
	await physics_frame
	await physics_frame
	if not receiver.visible or crane.visible:
		_fail("Archive receiver did not replace manual crane.")
		return
	if lift.hatch != null and lift.hatch.visible:
		_fail("ArchiveHatch must be hidden when AutomaticReceiver is installed.")
		return
	if not receiver.get_node("%MainBranch").visible or not receiver.get_node("%AutoBranch").visible or not receiver.get_node("%WorkshopFull").visible:
		_fail("ArchiveReceiver branches mismatch.")
		return

	# Check all solid machine collisions & ensure the ENTIRE front-to-rear central aisle (X=0.5, Z in [-4.5, +4.0]) is completely clear!
	var space_p: PhysicsDirectSpaceState3D = game.get_world_3d().direct_space_state
	for probe_pos: Vector3 in [
		Vector3(-2.50, 0.50, 0.0),
		Vector3(-1.22, 0.50, -1.91),
		Vector3(-1.22, 0.50, -3.20),
		Vector3(2.65, 0.50, -1.49),
		Vector3(-2.50, 0.50, -3.10),
		Vector3(2.65, 1.50, -3.42),
		Vector3(0.0, 3.38, -3.42),
	]:
		var pq := PhysicsPointQueryParameters3D.new()
		pq.position = probe_pos
		pq.collision_mask = 1
		if space_p.intersect_point(pq).is_empty():
			_fail("Missing solid collision on upgrade at %s!" % probe_pos)
			return
	for aisle_z: float in [-4.5, -3.5, -2.5, -1.5, -0.5, 0.5, 1.5, 2.5, 3.5, 4.0]:
		var aq := PhysicsPointQueryParameters3D.new()
		aq.position = Vector3(0.5, 0.90, aisle_z)
		aq.collision_mask = 1
		var hits: Array[Dictionary] = space_p.intersect_point(aq)
		if not hits.is_empty():
			_fail("Player central aisle blocked at Z=%.1f by %s!" % [aisle_z, hits[0].get("collider")])
			return
	print("OK 3: All 23 upgrades active, colliders valid, central aisle clear")

	# 4. Run full end-to-end automated baggage routes (clean + contraband + anomaly + chute)
	var stored: Array[int] = []
	receiver.connect(&"case_stored", func(luggage: Suitcase) -> void:
		stored.append(luggage.get_instance_id()))

	var clean: Suitcase = _make_bag(&"travel_mug")
	var clean_id: int = clean.get_instance_id()
	if not line.call("place_item", clean):
		_fail("Sorting line refused clean bag.")
		return
	await create_timer(3.2).timeout
	if is_instance_valid(clean) or stored.count(clean_id) != 1:
		_fail("Clean bag failed conveyor -> MainBranch -> archive.")
		return
	print("OK 4: clean bag conveyor -> archive")

	var wanted: Suitcase = _make_bag(&"wristwatch")
	var wanted_id: int = wanted.get_instance_id()
	if not line.call("place_item", wanted):
		_fail("Sorting line refused wanted bag.")
		return
	await create_timer(5.5).timeout
	var log_entries: Array = directives.get("confiscation_log")
	if is_instance_valid(wanted) or stored.count(wanted_id) != 1 or log_entries.is_empty():
		_fail("Wanted bag failed inline press -> confiscator -> chute -> archive.")
		return
	print("OK 5: wanted bag inline press -> confiscator -> chute -> archive")

	var anomaly: Suitcase = _make_bag(&"sealed_dispatch")
	if not line.call("place_item", anomaly):
		_fail("Sorting line refused anomaly.")
		return
	await create_timer(3.2).timeout
	var queue: ManualReviewQueue = game.get_node("SortingOperation/ManualReviewQueue") as ManualReviewQueue
	if queue.pending_count() != 1:
		_fail("Anomaly did not reach ManualReviewQueue.")
		return
	var player: CharacterBody3D = game.get_node("%Player") as CharacterBody3D
	var camera: Camera3D = player.get_node("%Camera3D") as Camera3D
	var interaction: RayCast3D = player.get_node("%Interaction") as RayCast3D
	camera.look_at_from_position(Vector3(-0.20, 0.65, -0.95), queue.global_position + Vector3.UP * 0.45)
	interaction.call("interact")
	if not is_instance_valid(bench.get("item")) or queue.pending_count() != 0:
		_fail("Player interaction could not retrieve anomaly from ManualReviewQueue.")
		return
	print("OK 6: anomaly -> ManualReviewQueue -> Workbench retrieve")

	print("ALL COZY HANGAR COMPATIBILITY CHECKS PASSED!")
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
