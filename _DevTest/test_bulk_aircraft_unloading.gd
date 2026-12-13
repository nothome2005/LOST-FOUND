extends SceneTree

## Measures complete sorting dispositions, rather than counting bags still on the belt.
func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	seed(412)
	var scene: PackedScene = load("res://_DevTest/_debug_sandbox.tscn") as PackedScene
	var sandbox: Node3D = scene.instantiate() as Node3D
	sandbox.set("apply_upgrades", false)
	var module: Node = sandbox.get_node("Modules/Aircraft")
	module.set("ramp_open", true)
	module.set("max_aircraft_baggage", 5000)
	root.add_child(sandbox)
	current_scene = sandbox
	await physics_frame
	var economy: DirectiveEconomy = root.get_node("Directives") as DirectiveEconomy
	economy.balance = 60000
	for product: EquipmentProduct in DirectiveEconomy.EQUIPMENT_CATALOG.products:
		# Start this throughput benchmark with the required manual tool practice.
		if not economy.is_mastery_met(product.id):
			economy.record_tool_experience(product.required_stat_key, product.required_stat_count)
		if not economy.purchase_equipment(product.id):
			printerr("FAIL: could not purchase ", product.id)
			quit(1)
			return
	var operation: Node3D = sandbox.get_node("Main/SortingOperation") as Node3D
	operation.set("original_pile", null)
	var review: ManualReviewQueue = operation.get_node("%ManualReviewQueue") as ManualReviewQueue
	var conveyor: SortingConveyor = operation.get_node("%Conveyor") as SortingConveyor
	var aircraft: An225Mriya = sandbox.get_node("Main/Aircraft") as An225Mriya
	var hold: CargoVolume = aircraft.cargo_hold.get_node("CargoVolume") as CargoVolume
	var dug: Array[Vector3i] = []
	hold.slot_excavated.connect(func(coord: Vector3i, _bag: RigidBody3D) -> void: dug.append(coord))
	var overlap: int = 0
	for sample: int in range(60):
		await create_timer(1.0).timeout
		var traveling: int = get_nodes_in_group(&"luggage").filter(func(bag: Node) -> bool: return conveyor.is_ancestor_of(bag)).size()
		overlap = maxi(overlap, traveling)
	var processed: int = economy.archived_luggage + review.pending_count()
	print("Processed %d shipments, archived %d, queued %d, peak on belt %d in 60 seconds." % [processed, economy.archived_luggage, review.pending_count(), overlap])
	var passed: bool = processed >= 235 and overlap >= 3 and not economy.confiscation_log.is_empty()
	if passed and "--complete-hold" in OS.get_cmdline_user_args():
		var elapsed: int = 60
		while elapsed < 1200 and economy.archived_luggage + review.pending_count() < hold.get_total_slot_count():
			await create_timer(10.0).timeout
			elapsed += 10
			if elapsed % 120 == 0:
				print("%d seconds: %d cargo slots excavated, %d archived, %d in review" % [elapsed, dug.size(), economy.archived_luggage, review.pending_count()])
		passed = dug.size() == hold.get_total_slot_count() and economy.archived_luggage + review.pending_count() >= hold.get_total_slot_count()
		print("Complete run: %d seconds and %d/%d cargo slots excavated, %d archived, %d in review" % [elapsed, dug.size(), hold.get_total_slot_count(), economy.archived_luggage, review.pending_count()])
	sandbox.queue_free()
	await process_frame
	print("BULK AIRCRAFT UNLOADING ", "PASS" if passed else "FAIL")
	quit(0 if passed else 1)
