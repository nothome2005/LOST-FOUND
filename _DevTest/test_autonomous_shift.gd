extends SceneTree

## Regression for a fully equipped shift with zero player input.
func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	seed(412)
	var scene: PackedScene = load("res://scenes/world/main.tscn") as PackedScene
	var game: Node3D = scene.instantiate() as Node3D
	root.add_child(game)
	current_scene = game
	await physics_frame
	var economy: DirectiveEconomy = root.get_node("Directives") as DirectiveEconomy
	economy.balance = 40000
	economy.record_tool_experience(&"seals_cut", 3)
	economy.record_tool_experience(&"dials_decoded", 3)
	economy.record_tool_experience(&"padlocks_picked", 3)
	economy.record_tool_experience(&"items_confiscated", 6)
	economy.record_tool_experience(&"green_sorted", 12)
	var plane: An225Mriya = game.get_node("Aircraft") as An225Mriya
	if economy.purchase_equipment(&"vacuum") or economy.balance != 40000 or plane.visible:
		_fail("The first equipment order was available before the scripted arrival.")
		return
	_trigger_normal_landing(game)
	await create_timer(8.0).timeout
	if not plane.visible or economy.purchase_equipment(&"vacuum"):
		_fail("The shop opened while the aircraft was still lowering its ramp.")
		return
	await game.get_node("LandingSequence").sequence_finished
	for product: EquipmentProduct in DirectiveEconomy.EQUIPMENT_CATALOG.products:
		if not economy.purchase_equipment(product.id):
			_fail("The store could not install %s." % product.id)
			return
	var line: SortingConveyor = get_first_node_in_group(&"sorting_conveyor") as SortingConveyor
	var bench: Node = get_first_node_in_group(&"workbench")
	game.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	if paused:
		_fail("Changing window focus stopped the installed automatic line.")
		return
	var anomaly: Suitcase = _shipment(&"sealed_dispatch")
	var luggage: Suitcase = _shipment(&"travel_mug")
	if not bench.call("place_item", luggage) or not line.place_item(anomaly):
		_fail("Could not arrange the occupied bench and sealed dispatch.")
		return
	var operating_balance: int = economy.balance
	await create_timer(26.0).timeout
	var failures: Array[String] = []
	if not plane.visible or not plane.is_ramp_open:
		failures.append("The aircraft did not remain available after normal arrival.")
	if economy.archived_luggage < 6 or economy.balance <= operating_balance:
		failures.append("The full line stopped earning while the bench and first anomaly were unattended.")
	if not economy.confiscation_log.any(func(entry: Dictionary) -> bool: return entry.get("item_id") in [&"wristwatch", &"toy_duck", &"moon_lamp"]):
		failures.append("No prohibited item reached secured intake without player input.")
	if not failures.is_empty():
		_fail("\n".join(failures))
		return
	var first_count: int = economy.archived_luggage
	var added: Array[int] = [0]
	plane.cargo_hold.child_entered_tree.connect(func(bag: Node) -> void:
		if bag is PileBag:
			added[0] += 1)
	await create_timer(48.0).timeout
	if economy.archived_luggage < first_count + 10 or added[0] < 10:
		_fail("The line could not sustain output from fresh shipments in the aircraft hold.")
		return
	var queue: ManualReviewQueue = game.get_node("SortingOperation/ManualReviewQueue") as ManualReviewQueue
	if bench.get("item") != luggage or queue.pending_count() == 0:
		_fail("Production disturbed the manual bench or lost the exception queue.")
		return
	print("PASS: fully equipped shift archived %d bags and kept working with an occupied manual bench." % economy.archived_luggage)
	game.queue_free()
	await process_frame
	await process_frame
	var previous_total: int = economy.archived_luggage
	game = scene.instantiate() as Node3D
	root.add_child(game)
	current_scene = game
	plane = game.get_node("Aircraft") as An225Mriya
	await create_timer(2.0).timeout
	var vacuum: AutomationStation = game.get_node("SortingOperation/Vacuum") as AutomationStation
	if plane.visible or vacuum.installed or not economy.owns_equipment(&"vacuum"):
		_fail("Existing purchases must stay owned and inactive until the new shift's arrival.")
		return
	_trigger_normal_landing(game)
	await game.get_node("LandingSequence").sequence_finished
	await create_timer(8.0).timeout
	if not vacuum.installed or economy.archived_luggage <= previous_total:
		_fail("A reloaded shift did not activate the already owned equipment after arrival.")
		return
	print("PASS: already owned equipment resumed production on a new shift scene.")
	game.queue_free()
	await process_frame
	quit()


func _trigger_normal_landing(game: Node3D) -> void:
	var pile: Node = game.get_node("Baggage")
	var player: Node = game.get_node("%Player")
	var interaction: Node = player.get_node("%Interaction")
	var bags: Array[Node] = pile.get_children().filter(func(child: Node) -> bool: return child is PileBag)
	for i: int in range(bags.size() - 1):
		interaction.emit_signal("item_picked_up", bags[i])


func _shipment(id: StringName) -> Suitcase:
	var scene: PackedScene = load("res://scenes/items/spinner_suitcase.tscn") as PackedScene
	var luggage: Suitcase = scene.instantiate() as Suitcase
	luggage.contents_data = BaggageContentsData.new()
	luggage.contents_data.is_generated = true
	luggage.contents_data.awaiting_first_open = true
	luggage.contents_data.add_or_update_record(id, Transform3D(Basis.IDENTITY, Vector3(0, 0.12, 0)))
	current_scene.add_child(luggage)
	return luggage


func _fail(message: String) -> void:
	printerr(message)
	quit(1)
