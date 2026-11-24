extends SceneTree

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for use_shell: bool in [false, true]:
		var failure: String = await _check_cargo(use_shell)
		if not failure.is_empty():
			printerr("FAIL: ", failure)
			quit(1)
			return
	print("PASS: vacuum pulls several original bags from both cargo systems while the belt is occupied")
	quit()


func _check_cargo(use_shell: bool) -> String:
	var scene_path: String = "res://_DevTest/_debug_sandbox.tscn" if use_shell else "res://scenes/world/main.tscn"
	var scene: PackedScene = load(scene_path) as PackedScene
	var entry: Node3D = scene.instantiate() as Node3D
	var game: Node3D = entry
	if use_shell:
		entry.set("apply_upgrades", false)
		var module: Node = entry.get_node("Modules/Aircraft")
		module.set("ramp_open", true)
		game = entry.get_node("Main") as Node3D
	root.add_child(entry)
	current_scene = entry
	var plane: An225Mriya = game.get_node("Aircraft") as An225Mriya
	var source: Array[Node] = plane.cargo_hold.get_children()
	var excavated: Array[RigidBody3D] = []
	if use_shell:
		var volume: CargoVolume = plane.cargo_hold.get_node("CargoVolume") as CargoVolume
		volume.slot_excavated.connect(func(_coord: Vector3i, bag: RigidBody3D) -> void: excavated.append(bag))
		source = get_nodes_in_group(&"luggage").filter(func(bag: Node) -> bool: return volume.is_ancestor_of(bag))
	else:
		plane.reveal()
		plane.open_ramp()
	var line: SortingConveyor = get_first_node_in_group(&"sorting_conveyor") as SortingConveyor
	var blocker: Suitcase = (load("res://scenes/items/spinner_suitcase.tscn") as PackedScene).instantiate() as Suitcase
	game.add_child(blocker)
	if source.size() < 4:
		return "Could not prepare actual cargo."
	var ready_timeout: float = 0.15 if use_shell else 7.5
	await create_timer(ready_timeout).timeout
	if not plane.cargo_accessible:
		return "The aircraft ramp never signalled ready (shell=%s)." % use_shell
	# Stop the belt immediately before installing the vacuum so the intake must work with a queue.
	line.set_physics_process(false)
	if not line.place_item(blocker):
		return "Failed to occupy the conveyor."
	var economy: DirectiveEconomy = root.get_node("Directives") as DirectiveEconomy
	economy.balance = 6000
	if not economy.purchase_equipment(&"vacuum"):
		return "Failed to install the vacuum after arrival."
	var vacuum: GroundVacuum = game.get_node("SortingOperation/Vacuum") as GroundVacuum
	await physics_frame
	if _intersects_ramp(vacuum, plane):
		return "The installed hopper intersects the lowered ramp."
	var pulled: Array[BaggageBase] = []
	for frame: int in range(100):
		await physics_frame
		pulled.assign(source.filter(func(bag: Node) -> bool: return is_instance_valid(bag) and vacuum.is_ancestor_of(bag)))
		if pulled.size() >= 2 and pulled[0].global_position.x < 52.0 and pulled[1].global_position.x < 52.0:
			break
	if pulled.size() != 4 or not pulled[0].visible or not pulled[1].visible:
		return "Expected four original cargo bags in a simultaneous visible pull, got %d (shell=%s)." % [pulled.size(), use_shell]
	if use_shell and excavated.size() != 4:
		return "Virtual cargo slots did not use normal excavation."
	await create_timer(2.0).timeout
	if line.bag != blocker or pulled.any(func(bag: BaggageBase) -> bool: return not is_instance_valid(bag) or bag.visible):
		return "A full conveyor must leave the loaded batch inside the hopper."
	var shipments: Array[int] = []
	for bag: BaggageBase in pulled:
		shipments.append(bag.shipment_seed)
	line.release()
	blocker.queue_free()
	line.set_physics_process(true)
	var delivered: Array[int] = []
	line.bag_at_analyzer.connect(func(bag: Suitcase) -> void: delivered.append(bag.shipment_seed))
	await create_timer(3.0).timeout
	if delivered.is_empty() or not shipments.has(delivered.front()):
		return "The belt did not receive a shipment from the actual pull."
	entry.queue_free()
	await process_frame
	economy.owned_equipment.clear()
	return ""


func _intersects_ramp(vacuum: GroundVacuum, plane: An225Mriya) -> bool:
	var body: CollisionShape3D = vacuum.get_node("BodyCollision") as CollisionShape3D
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = body.shape
	query.transform = body.global_transform
	query.collision_mask = 1
	query.exclude = [vacuum.get_rid()]
	var space: PhysicsDirectSpaceState3D = vacuum.get_world_3d().direct_space_state
	for hit: Dictionary in space.intersect_shape(query):
		if hit.get("collider") == plane.ramp_foot.get_parent():
			return true
	return false
