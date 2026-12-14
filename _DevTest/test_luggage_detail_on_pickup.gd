extends SceneTree

var failures: int = 0

func _initialize() -> void:
	_run.call_deferred()

func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: " + message)
	else:
		failures += 1
		printerr("FAIL: " + message)

func _frames(count: int) -> void:
	for index: int in range(count):
		await physics_frame

func _run() -> void:
	print("==================================================")
	print("TEST: Luggage High Detail On Pickup")
	print("==================================================")

	var player_packed: PackedScene = load("res://scenes/player/player.tscn")
	var player: CharacterBody3D = player_packed.instantiate()
	root.add_child(player)
	player.position = Vector3(0, 0, 0)
	var camera: Camera3D = player.get_node("%Camera3D")
	var interaction: RayCast3D = player.get_node("%Interaction")
	var anchor: Marker3D = player.get_node("%CarryAnchor")

	var kinds: Array[String] = [
		"metal_case",
		"duck_bag",
		"leather_trunk",
		"spinner_suitcase",
		"travel_duffel"
	]

	for kind: String in kinds:
		var pile_scene_path: String = "res://scenes/items/%s_pile.tscn" % kind
		var pile_packed: PackedScene = load(pile_scene_path)
		var pile_bag: RigidBody3D = pile_packed.instantiate()
		root.add_child(pile_bag)
		pile_bag.position = Vector3(0, 1.62, -1.5)
		pile_bag.freeze = true

		# Configure specific properties to verify transfer
		if "bag_color" in pile_bag:
			pile_bag.set_bag_color(Color(0.2, 0.4, 0.8))
		if pile_bag.has_method("set_tag"):
			pile_bag.set_tag(2, 1)
		if kind == "metal_case" and pile_bag.has_method("set_sticker"):
			pile_bag.set_sticker(1)

		var expected_name: String = pile_bag.display_name
		var expected_color: Color = pile_bag.bag_color

		await _frames(2)
		camera.look_at(pile_bag.global_position + Vector3(0, 0.15, 0))
		await _frames(2)
		interaction.force_raycast_update()

		_check(interaction.get_collider() == pile_bag, "%s pile proxy is detected by aim" % kind)

		# Trigger pickup
		interaction.interact()
		await _frames(2)

		var held: RigidBody3D = interaction.held_item
		_check(held != null, "%s is successfully held after interact()" % kind)
		_check(held != pile_bag, "%s was replaced by its detailed live counterpart" % kind)
		_check(held.get("opening") != null, "%s has high-detail opening / lock component" % kind)
		_check(held.display_name == expected_name, "%s preserved display_name '%s'" % [kind, expected_name])
		_check(held.get("bag_color") == expected_color, "%s preserved bag_color" % kind)
		_check(held.get_parent() == anchor, "%s is attached to carry anchor" % kind)

		# Test inspection while carried: rotation & zoom
		interaction.rotate_held_item(Vector2(50.0, -30.0))
		_check(interaction.carry_component.get("_is_dragging_held_item"), "%s supports carried 3D inspection dragging" % kind)
		interaction.end_drag_held_item()
		interaction.zoom_carry(1.0)
		_check(interaction.carry_component.carry_zoom_target > 0.0, "%s supports carried zoom-in inspection" % kind)
		interaction.reset_carry_inspection()
		_check(interaction.carry_component.carry_zoom_target == 0.0, "%s inspection resets cleanly" % kind)

		# Test throwing or placing the detailed bag
		interaction.throw_item()
		await _frames(5)
		_check(interaction.held_item == null, "%s was released on throw" % kind)
		_check(held.get_parent() == root, "%s returned to root scene on throw" % kind)
		_check(not held.freeze and held.collision_layer == 2, "%s regained physics after throw" % kind)

		held.queue_free()
		await _frames(2)

	# --- Test Workbench cycle with detailed bag ---
	var bench_slot: Marker3D = Marker3D.new()
	var bench_view: Marker3D = Marker3D.new()
	root.add_child(bench_slot)
	root.add_child(bench_view)
	bench_slot.position = Vector3(2.0, 0.9, 0.0)
	bench_view.position = Vector3(2.0, 1.4, 0.5)

	var workbench_script: GDScript = load("res://scenes/world/workbench.gd") as GDScript
	var workbench: StaticBody3D = StaticBody3D.new()
	workbench.set_script(workbench_script)
	workbench.set("slot", bench_slot)
	workbench.set("inspection_view", bench_view)
	root.add_child(workbench)

	# Spawn a pile bag
	var pile_test: RigidBody3D = load("res://scenes/items/metal_case_pile.tscn").instantiate()
	root.add_child(pile_test)
	pile_test.position = Vector3(0, 1.62, -1.5)
	pile_test.freeze = true

	await _frames(2)
	camera.look_at(pile_test.global_position + Vector3(0, 0.15, 0))
	await _frames(2)
	interaction.force_raycast_update()
	interaction.interact()
	await _frames(2)

	var carried_case: RigidBody3D = interaction.held_item
	_check(carried_case != null and carried_case.get("opening") != null, "Carried item from pile is detailed in hands")

	# Place on workbench
	_check(workbench.place_item(carried_case), "Workbench accepts the already-detailed carried case")
	_check(workbench.get("item") == carried_case, "Workbench item is the exact detailed case")
	_check(carried_case.freeze, "Docked case is frozen on workbench")
	_check(carried_case.get("inspection_view") == bench_view, "Docked case has workbench inspection view")

	# Pick up from workbench
	camera.look_at(carried_case.global_position + Vector3(0, 0.15, 0))
	await _frames(2)
	interaction.held_item = carried_case
	carried_case.pick_up(anchor)
	await _frames(2)

	_check(interaction.held_item == carried_case, "Detailed case is held after pickup from workbench")
	_check(workbench.get("item") == null, "Workbench is freed after pickup")

	carried_case.queue_free()
	workbench.queue_free()
	bench_slot.queue_free()
	bench_view.queue_free()
	await _frames(2)

	player.queue_free()
	await _frames(2)

	print("==================================================")
	print("RESULT: ", "ALL TESTS PASSED!" if failures == 0 else "FAILURES: %d" % failures)
	print("==================================================")
	quit(0 if failures == 0 else 1)
