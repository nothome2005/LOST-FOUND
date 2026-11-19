extends SceneTree

## The pile keeps lightweight bags everywhere and swaps in the full interactive
## scene only when the workbench docks one.

var _failures: int = 0
var _picked_up: bool = false


func _initialize() -> void:
	_run.call_deferred()


func _frames(count: int) -> void:
	for index: int in range(count):
		await physics_frame


func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: " + message)
	else:
		_failures += 1
		printerr("FAIL: " + message)


func _run() -> void:
	var packed: PackedScene = load("res://scenes/world/main.tscn")
	var world: Node3D = packed.instantiate()
	root.add_child(world)
	current_scene = world
	await _frames(30)
	var baggage: Node3D = world.get_node("Baggage")
	var player: CharacterBody3D = world.get_node("Player")
	var bench: StaticBody3D = world.get_node("Hangar").get_node("%Workbench")

	var bags: Array[RigidBody3D] = []
	for node: Node in baggage.find_children("*", "RigidBody3D", true, false):
		bags.append(node as RigidBody3D)
	_check(bags.size() == 55, "The hangar hosts 55 luggage bodies (found %d)" % bags.size())
	var full_bags: int = 0
	var surfaces: int = 0
	for bag: RigidBody3D in bags:
		if not bag.has_method("prepare_live"):
			full_bags += 1
		for mesh_node: Node in bag.find_children("*", "MeshInstance3D", true, false):
			var geometry: MeshInstance3D = mesh_node as MeshInstance3D
			surfaces += geometry.mesh.get_surface_count()
	_check(full_bags == 0, "Every pile bag uses the lightweight variant")
	_check(surfaces <= bags.size() * 2, "The pile draws at most two surfaces per bag (found %d)" % surfaces)

	var pile: RigidBody3D = baggage.get_node("StarterCase")
	pile.picked_up.connect(func() -> void: _picked_up = true)
	_check(pile.can_pick_up() and pile.get_carry_half_depth() > 0.3,
		"The pile bag is carryable and reports its closed depth")
	pile.call("pick_up", player.get_node("%CarryAnchor"))
	_check(_picked_up, "Picking up a pile bag announces the freed slot")
	pile.call("place", Transform3D(Basis.IDENTITY, Vector3(3.2, 0.03, 5.0)))
	await _frames(5)

	_check(bench.call("place_item", pile), "The workbench accepts the pile bag")
	var live: RigidBody3D = bench.get("item") as RigidBody3D
	var slot: Marker3D = bench.get("slot") as Marker3D
	_check(is_instance_valid(live) and live != pile, "The workbench reports the spawned live bag")
	if not is_instance_valid(live):
		world.queue_free()
		quit(1)
		return
	await _frames(3)
	_check(not is_instance_valid(pile), "The spent pile proxy is removed")
	_check(live.get("opening") is BaggageOpening and live.find_children("Lid", "Node3D", true, false).size() > 0,
		"The live bag restores the lid, locks and audio rig")
	_check(live.freeze and live.global_transform.is_equal_approx(slot.global_transform),
		"The live bag stays docked on the mat")
	_check(live.find_children("*", "MeshInstance3D", true, false).size() > 1,
		"The live bag restores its detailed meshes")

	live.call("pick_up", player.get_node("%CarryAnchor"))
	_check(bench.get("item") == null, "Picking the live bag up frees the workbench slot")

	world.queue_free()
	await process_frame
	print("PILE VARIANT: %s" % ("PASS" if _failures == 0 else "FAIL"))
	quit(0 if _failures == 0 else 1)
