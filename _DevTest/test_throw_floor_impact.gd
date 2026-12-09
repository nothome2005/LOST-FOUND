extends SceneTree

## Checks which player actions and physical surfaces produce a landing puff.
const PUFF_PATH: String = "res://scenes/effects/throw_floor_puff.tscn"
var _failures: int = 0
var _carry: CarryComponent
var _landings: Array[Vector3] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var world: Node3D = Node3D.new()
	root.add_child(world)
	current_scene = world
	_carry = CarryComponent.new()
	world.add_child(_carry)
	var anchor: Marker3D = Marker3D.new()
	world.add_child(anchor)
	_carry.setup(anchor, null)
	var surface: StaticBody3D = StaticBody3D.new()
	world.add_child(surface)
	_add_surface(surface, Vector3(0, -0.1, 0), Vector3(30, 0.2, 30), true)
	_add_surface(surface, Vector3(4, 0.6, 0), Vector3(2, 0.12, 2), false)
	var item: FindItem = preload("res://scenes/items/find_item.tscn").instantiate()
	world.add_child(item)
	item.setup_item(FindItemRegistry.get_item_data(&"ceramic_cat"))
	node_added.connect(_observe_effect)
	item.position = Vector3(-2, 1.4, 0)
	_carry.held_item = item
	_release()
	_check(_landings.is_empty(), "No impact at release")
	await _frames(100)
	_check(_landings.size() == 1, "One puff after a free throw, including bounces")
	if not _landings.is_empty():
		_check(absf(_landings[0].y) < 0.06 and absf(_landings[0].x + 2) < 0.2, "Puff appears at floor contact")
	_landings.clear()
	item.pick_up(anchor)
	item.place(Transform3D(Basis.IDENTITY, Vector3(-1, 0.08, 0)))
	await _frames(20)
	_check(_landings.is_empty(), "Deliberate placement stays quiet")
	item.global_position = Vector3(-1, 0.045, 0)
	_carry.held_item = item
	_release()
	await _frames(40)
	_check(_landings.is_empty(), "A gentle release at floor level stays quiet")
	item.global_position = Vector3(4, 1.35, 0)
	_carry.held_item = item
	_release()
	await _frames(95)
	_check(_landings.is_empty(), "Tabletop on the same collision body stays quiet")
	item.global_position = Vector3(0, 1.5, 0)
	_carry.held_item = item
	_release()
	item.pick_up(anchor)
	item.place(Transform3D(Basis.IDENTITY, Vector3(0, 0.08, 0)))
	await _frames(30)
	_check(_landings.is_empty(), "Catching a throw cancels the pending effect")
	var bag: BaggageBase = preload("res://scenes/items/spinner_suitcase_pile.tscn").instantiate()
	world.add_child(bag)
	bag.global_position = Vector3(1, 1.4, 3)
	_carry.held_item = bag
	_release()
	await _frames(100)
	_check(_landings.size() == 1, "Thrown luggage also produces one floor impact")
	_check(_carry.get_child_count() == 0, "Completed and cancelled throws clean up their effects")
	world.queue_free()
	await process_frame
	await process_frame
	print("Throw floor impact failures: ", _failures)
	quit(1 if _failures else 0)


func _release() -> void:
	_carry.throw_item(null, false, null, Vector3.FORWARD, false, Vector3.ZERO)


func _add_surface(body: StaticBody3D, at: Vector3, size: Vector3, floor_surface: bool) -> void:
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.position = at
	shape.shape = box
	body.add_child(shape)
	if floor_surface:
		shape.add_to_group(&"throw_impact_floor")


func _observe_effect(node: Node) -> void:
	if node.scene_file_path != PUFF_PATH:
		return
	var puff: CPUParticles3D = node as CPUParticles3D
	while is_instance_valid(puff) and not puff.emitting:
		await physics_frame
	if is_instance_valid(puff):
		_landings.append(puff.global_position)


func _frames(count: int) -> void:
	for frame: int in count:
		await physics_frame


func _check(passed: bool, label: String) -> void:
	if not passed:
		printerr("FAIL: ", label)
		_failures += 1
