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
	print("--- Running Baggage Contents & Packing Tests ---")
	
	# Root test node
	var root_node: Node3D = Node3D.new()
	root.add_child(root_node)
	current_scene = root_node
	await _frames(2)
	
	var slot: Marker3D = Marker3D.new()
	slot.position = Vector3(0.0, 0.9, 0.0)
	root_node.add_child(slot)
	
	var view: Marker3D = Marker3D.new()
	view.position = Vector3(0.0, 1.4, -0.8)
	root_node.add_child(view)
	
	var anchor: Marker3D = Marker3D.new()
	anchor.position = Vector3(0.0, 1.0, 0.0)
	root_node.add_child(anchor)
	
	# =========================================================================
	# Test 1 & 2: First Opening and Physical Presence ONLY on Workbench
	# =========================================================================
	var suitcase_scene: PackedScene = load("res://scenes/items/spinner_suitcase.tscn")
	_check(suitcase_scene != null, "spinner_suitcase.tscn loads successfully")
	
	var bag: RigidBody3D = suitcase_scene.instantiate() as RigidBody3D
	root_node.add_child(bag)
	await _frames(2)
	
	var comp: BaggageCompartment = bag.call("get_compartment") as BaggageCompartment
	_check(comp != null, "Suitcase initializes BaggageCompartment component")
	_check(comp.contents_data != null, "Compartment has BaggageContentsData resource")
	_check(not comp.contents_data.is_generated, "Baggage contents are initially ungenerated")
	_check(comp.live_items.is_empty(), "No physical items exist inside baggage while off table")
	
	# Dock onto workbench
	bag.dock(slot, view)
	await _frames(2)
	_check(not comp.contents_data.is_generated, "Docking unopened bag does not populate until opened")
	_check(comp.live_items.is_empty(), "Unopened bag has 0 physical items on table before lid opens")
	
	# Open lid for the first time
	var opening: BaggageOpening = bag.get("opening") as BaggageOpening
	_check(opening != null, "Suitcase has BaggageOpening")
	opening._set_lid_progress(0.4)
	await _frames(2)
	
	_check(comp.contents_data.is_generated, "Opening lid for the first time marks contents as generated")
	var initial_count: int = comp.contents_data.slots.size()
	_check(initial_count >= 1 and initial_count <= 4,
		"Generated 1 to 4 items matching GDD specification (got %d)" % initial_count)
	_check(comp.live_items.size() == initial_count,
		"Physical FindItem nodes spawned inside compartment on the table (got %d)" % comp.live_items.size())
	
	# Verify spawned items properties
	var first_item_id: StringName = comp.contents_data.slots[0].item_id
	var first_item: FindItem = comp.live_items[first_item_id] as FindItem
	_check(is_instance_valid(first_item), "FindItem is valid instance")
	_check(first_item.is_in_group("find_item"), "FindItem belongs to group 'find_item'")
	_check(not first_item.display_name.is_empty(), "FindItem has localized display name: %s" % first_item.display_name)
	_check(comp.is_point_inside(first_item.global_position), "Item sits inside compartment bounding cavity")
	
	# =========================================================================
	# Test 3: Items physically inside only when luggage is on workbench
	# =========================================================================
	# Pick up bag from table (simulates player carrying bag away)
	opening._set_lid_progress(0.0) # Close lid to allow carry
	await _frames(2)
	bag.pick_up(anchor)
	await _frames(2)
	
	_check(comp.live_items.is_empty(), "All physical items inside the bag are despawned when carried away from table")
	_check(comp.get_child_count() == 0, "No child FindItem nodes remain in compartment while in hands/world")
	_check(comp.contents_data.is_generated, "Persistent data remembers that the bag has contents")
	_check(comp.contents_data.get_active_records().size() == initial_count,
		"Persistent data retains all %d item records" % initial_count)
	
	# Place back on table (dock)
	bag.dock(slot, view)
	await _frames(2)
	_check(comp.live_items.size() == initial_count,
		"Physical items respawn on table at saved layout when re-docked (got %d)" % comp.live_items.size())
	
	# =========================================================================
	# Test 4: Taking an Item OUT onto Workbench Table
	# =========================================================================
	first_item = comp.live_items[first_item_id] as FindItem
	var table_pose: Transform3D = Transform3D(Basis.IDENTITY, Vector3(0.5, 0.92, 0.2))
	comp.put_item_outside(first_item, root_node, table_pose)
	await _frames(2)
	
	_check(comp.contents_data.find_record(first_item_id).is_removed,
		"Item is recorded as removed (taken out) in contents data")
	_check(not comp.live_items.has(first_item_id), "Item removed from compartment live_items dictionary")
	_check(first_item.get_parent() == root_node, "Removed item reparented to table/world")
	_check(first_item.global_position.is_equal_approx(table_pose.origin), "Item sits at table position")
	
	# Pick up bag: remaining items despawn, removed item STAYS in world!
	bag.pick_up(anchor)
	await _frames(2)
	_check(is_instance_valid(first_item), "Removed item remains in the world even when bag leaves table")
	_check(comp.live_items.is_empty(), "Inside items despawned")
	
	# Return bag to table: only remaining inside items respawn
	bag.dock(slot, view)
	await _frames(2)
	_check(comp.live_items.size() == initial_count - 1,
		"Re-docking only respawns items still inside, NOT removed items (got %d, expected %d)" % [comp.live_items.size(), initial_count - 1])
	_check(not comp.live_items.has(first_item_id), "Removed item was not respawned inside")
	
	# =========================================================================
	# Test 5: Repacking / Rearranging Items Inside (repacking by player)
	# =========================================================================
	if comp.contents_data.get_active_records().size() > 0:
		var second_item_id: StringName = comp.contents_data.get_active_records()[0].item_id
		var second_item: FindItem = comp.live_items[second_item_id] as FindItem
		var old_local_pose: Transform3D = comp.contents_data.find_record(second_item_id).local_transform
		
		# Move to new position inside
		var new_local_pose: Transform3D = Transform3D(Basis(Vector3.UP, 0.45), Vector3(0.08, comp.compartment_offset.y, -0.12))
		second_item.global_transform = comp.global_transform * new_local_pose
		comp.put_item_inside(second_item)
		await _frames(2)
		
		var updated_record: BaggageSlotRecord = comp.contents_data.find_record(second_item_id)
		var snapped_origin: Vector3 = updated_record.local_transform.origin
		_check(not snapped_origin.is_equal_approx(old_local_pose.origin) and comp.is_point_inside(second_item.global_position),
			"New item layout position is recorded cleanly inside compartment in persistent data")
		
		# Pick up and re-dock to verify layout persistence
		bag.pick_up(anchor)
		await _frames(2)
		bag.dock(slot, view)
		await _frames(2)
		
		var respawned_item: FindItem = comp.live_items[second_item_id] as FindItem
		_check(is_instance_valid(respawned_item), "Repacked item respawned")
		_check(respawned_item.position.is_equal_approx(snapped_origin),
			"Item respawned at the EXACT newly arranged coordinates")
	
	# =========================================================================
	# Test 6: Putting a Removed Item Back Inside Baggage
	# =========================================================================
	first_item.global_transform = comp.global_transform * Transform3D(Basis.IDENTITY, Vector3(0.0, comp.compartment_offset.y, 0.0))
	comp.put_item_inside(first_item)
	await _frames(2)
	
	_check(not comp.contents_data.find_record(first_item_id).is_removed,
		"Item marked as no longer removed when put back inside")
	_check(comp.live_items.has(first_item_id), "Item registered back in live_items")
	_check(comp.live_items.size() == initial_count,
		"All original items are once again inside (count: %d)" % comp.live_items.size())
	
	# =========================================================================
	# Test 7: Verify All 5 Baggage Types Support Contents Generation
	# =========================================================================
	var bag_scenes: Dictionary = {
		"duck_bag": "res://scenes/items/duck_bag.tscn",
		"travel_duffel": "res://scenes/items/travel_duffel.tscn",
		"metal_case": "res://scenes/items/metal_case.tscn",
		"leather_trunk": "res://scenes/items/leather_trunk.tscn",
		"spinner_suitcase": "res://scenes/items/spinner_suitcase.tscn",
	}
	for kind: String in bag_scenes:
		var b_scene: PackedScene = load(bag_scenes[kind]) as PackedScene
		_check(b_scene != null, "%s scene loaded" % kind)
		var test_bag: RigidBody3D = b_scene.instantiate() as RigidBody3D
		root_node.add_child(test_bag)
		await _frames(2)
		
		var b_comp: BaggageCompartment = test_bag.call("get_compartment") as BaggageCompartment
		_check(b_comp != null, "%s has BaggageCompartment" % kind)
		test_bag.dock(slot, view)
		await _frames(2)
		
		var b_open: BaggageOpening = test_bag.get("opening") as BaggageOpening
		b_open._set_lid_progress(0.4)
		await _frames(2)
		
		_check(b_comp.contents_data.is_generated, "%s generated contents on first open" % kind)
		_check(b_comp.live_items.size() >= 1 and b_comp.live_items.size() <= 4,
			"%s spawned 1-4 items (got %d)" % [kind, b_comp.live_items.size()])
		test_bag.queue_free()
		await _frames(2)
	
	root_node.queue_free()
	await _frames(2)
	
	print("--- Baggage Contents Tests Complete: %s (Failures: %d) ---" % [
		"PASS" if failures == 0 else "FAIL", failures
	])
	quit(0 if failures == 0 else 1)
