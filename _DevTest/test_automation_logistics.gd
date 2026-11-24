extends SceneTree

## Checks autonomous starter-pile delivery and independent apron intake.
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
	var carrier: BaggageTurtle = game.get_node("SortingOperation/BaggageTurtle") as BaggageTurtle
	var bench: Node = get_first_node_in_group(&"workbench")
	directives.set("balance", 6000)
	directives.call("purchase_equipment", &"turtle_capacity_3")
	directives.call("purchase_equipment", &"turtle_speed_3")
	directives.call("purchase_equipment", &"turtle")
	if carrier.capacity() != 4:
		_fail("Capacity III purchased before the Turtle did not apply.")
		return
	await create_timer(10.0).timeout
	if not is_instance_valid(bench.get("item")):
		_fail("The Turtle did not deliver cargo to the workstation. Position %s, state %s, stack size %d." % [
			carrier.global_position, carrier.state, carrier.cargo.size()
		])
		return
	game.queue_free()
	await process_frame
	await process_frame
	var ownership: Dictionary = directives.get("owned_equipment")
	ownership.clear()
	game = game_scene.instantiate() as Node3D
	root.add_child(game)
	current_scene = game
	var line: SortingConveyor = get_first_node_in_group(&"sorting_conveyor") as SortingConveyor
	var operation: Node3D = game.get_node("SortingOperation") as Node3D
	var arrivals: Node3D = operation.get_node("ApronArrivals") as Node3D
	var plane: An225Mriya = game.get_node("Aircraft") as An225Mriya
	plane.reveal()
	plane.open_ramp()
	game.get_node("LandingSequence").emit_signal("sequence_finished")
	var original: BaggageBase = arrivals.get_child(0) as BaggageBase
	var shipment: int = original.shipment_seed
	var delivered: Array[int] = []
	line.bag_at_analyzer.connect(func(luggage: Suitcase) -> void: delivered.append(luggage.shipment_seed))
	directives.call("purchase_equipment", &"vacuum")
	await create_timer(5.0).timeout
	if is_instance_valid(original) or not delivered.has(shipment):
		_fail("The vacuum did not move a real apron bag to the conveyor.")
		return
	game.queue_free()
	await process_frame
	await process_frame
	ownership.clear()
	game = game_scene.instantiate() as Node3D
	root.add_child(game)
	current_scene = game
	operation = game.get_node("SortingOperation") as Node3D
	# Exercise a shift after the indoor pile has already been processed.
	operation.set("original_pile", null)
	plane = game.get_node("Aircraft") as An225Mriya
	plane.reveal()
	plane.open_ramp()
	game.get_node("LandingSequence").emit_signal("sequence_finished")
	directives.call("purchase_equipment", &"turtle_speed_3")
	directives.call("purchase_equipment", &"turtle")
	carrier = operation.get_node("BaggageTurtle") as BaggageTurtle
	bench = get_first_node_in_group(&"workbench")
	await create_timer(30.0).timeout
	if not is_instance_valid(bench.get("item")):
		for slide: int in range(carrier.get_slide_collision_count()):
			var collision: KinematicCollision3D = carrier.get_slide_collision(slide)
			var collider: Node = collision.get_collider() as Node
			if collider != null:
				print("Carrier contact: ", collider.get_path(), " ", collision.get_normal(), " ", collision.get_position())
		_fail("The Turtle did not return from the apron with a bag. Position %s, state %s." % [
			carrier.global_position, carrier.state
		])
		return
	print("PASS: independent Turtle and vacuum deliveries, including the apron round trip")
	game.queue_free()
	await process_frame
	quit()


func _fail(message: String) -> void:
	printerr(message)
	quit(1)
