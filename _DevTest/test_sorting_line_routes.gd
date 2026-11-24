extends SceneTree

## Verifies that the installed machines pay for clean and confiscated baggage
## and leave the dispatch for the manual bench.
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
	directives.set("balance", 6000)
	for id: StringName in [&"fast_motor", &"flipper", &"opener", &"confiscator", &"chute"]:
		if not directives.call("purchase_equipment", id):
			_fail("Could not install %s." % id)
			return
	var clean: Suitcase = _make_bag(&"travel_mug")
	var starting_balance: int = directives.get("balance")
	if not line.call("place_item", clean):
		_fail("The sorting line refused a clear shipment.")
		return
	await create_timer(3.3).timeout
	if is_instance_valid(clean) or directives.get("balance") != starting_balance + 24:
		_fail("The flipper did not archive a clear bag without the scanner.")
		return
	var wanted: Suitcase = _make_bag(&"wristwatch")
	if not line.call("place_item", wanted):
		_fail("The sorting line refused a priority shipment.")
		return
	await create_timer(4.1).timeout
	var log_entries: Array = directives.get("confiscation_log")
	if is_instance_valid(wanted) or log_entries.is_empty() or log_entries.back().get("item_id") != &"wristwatch":
		print("Line: ", line.get("bag"), " · Bench: ", bench.get("item"), " · Intake log: ", log_entries)
		if is_instance_valid(wanted):
			print("Openness: ", wanted.opening.get_lid_progress(), " · Live contents: ", wanted.get_compartment().live_items, " · Review: ", wanted.has_meta(&"manual_review"))
			var slot: Marker3D = bench.get("slot") as Marker3D
			var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
			query.shape = wanted.collision.shape
			query.transform = slot.global_transform * wanted.collision.transform
			query.exclude = [wanted.get_rid()]
			query.collision_mask = 7
			query.margin = 0.008
			print("Docking collisions: ", game.get_world_3d().direct_space_state.intersect_shape(query))
		_fail("The press and arm did not hand the wristwatch to the real intake system.")
		return
	var anomaly: Suitcase = _make_bag(&"sealed_dispatch")
	if not line.call("place_item", anomaly):
		_fail("The sorting line failed to load the anomalous dispatch.")
		return
	await create_timer(3.0).timeout
	var queue: ManualReviewQueue = game.get_node("SortingOperation/ManualReviewQueue") as ManualReviewQueue
	if is_instance_valid(anomaly) or queue.pending_count() != 1 or is_instance_valid(bench.get("item")):
		_fail("The anomaly did not leave the live production line for the review queue.")
		return
	var player: CharacterBody3D = game.get_node("%Player") as CharacterBody3D
	var camera: Camera3D = player.get_node("%Camera3D") as Camera3D
	var interaction: RayCast3D = player.get_node("%Interaction") as RayCast3D
	camera.look_at_from_position(Vector3(1.35, 1.47, -2.56), queue.global_position + Vector3.UP * 0.56)
	interaction.call("interact")
	anomaly = bench.get("item") as Suitcase
	if not is_instance_valid(anomaly) or queue.pending_count() != 0 or anomaly.opening.is_lid_open() or anomaly.get_manifest().find_record(&"sealed_dispatch") == null:
		_fail("Retrieving the exception did not restore the unopened case and sealed dispatch.")
		return
	var chute: Node = game.get_node("SortingOperation/Chute")
	if chute.call("can_accept", anomaly):
		_fail("The bench chute accepted a bag with a dispatch still inside.")
		return
	var empty: Suitcase = _make_bag(&"")
	if not chute.call("place_item", empty):
		_fail("The bench chute refused an empty inspected bag.")
		return
	await create_timer(1.1).timeout
	if is_instance_valid(empty) or directives.get("archived_luggage") != 3:
		_fail("The chute did not record the third archive delivery.")
		return
	var pushed: Suitcase = _make_bag(&"")
	pushed.global_position = (chute as Node3D).global_position + Vector3.UP * 0.80
	pushed.freeze = false
	await create_timer(1.6).timeout
	if is_instance_valid(pushed) or directives.get("archived_luggage") != 4:
		_fail("An empty bag sliding into the sensor did not reach the archive.")
		return
	print("PASS: clear, prohibited and anomalous shipments plus the archive chute")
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
