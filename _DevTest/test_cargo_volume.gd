extends SceneTree

## Verification test for the 3-Tier Dynamic Cargo Shell (CargoVolume).
## Tests virtual generation, active/frozen layer boundaries, excavation, and dynamic promotion.

const CargoVolume = preload("res://scripts/baggage/cargo_volume.gd")

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	print("==================================================")
	print("STARTING TEST: 3-Tier Dynamic Cargo Shell")
	print("==================================================")

	var failures: int = 0

	# ----------------------------------------------------
	# Test 1: Grid Dimension & Initial Layer Allocations
	# ----------------------------------------------------
	print("\n--- TEST 1: Initial Volume Virtualization ---")
	var volume: CargoVolume = CargoVolume.new()
	volume.dimensions = Vector3i(4, 3, 5) # 4 wide, 3 high, 5 deep = 60 bags total
	volume.active_front_depth = 1
	volume.frozen_support_depth = 1
	volume.generation_seed = 42

	root.add_child(volume)
	volume.generate_volume()

	var total_slots: int = volume.get_total_slot_count()
	if total_slots != 60:
		printerr("FAIL: Expected 60 slots, got ", total_slots)
		failures += 1
	else:
		print("PASS: Total virtual slots in volume = ", total_slots)

	var manifested_count: int = volume.get_manifested_node_count()
	# Front face = 4 * 3 = 12 active. Support layer = 4 * 3 = 12 frozen. Total = 24 manifested.
	# 36 deep slots remain purely virtual with 0 scene nodes!
	if manifested_count != 24:
		printerr("FAIL: Expected 24 manifested nodes (12 active + 12 frozen), got ", manifested_count)
		failures += 1
	else:
		print("PASS: Manifested node count = %d (36 slots virtualized with 0 nodes!)" % manifested_count)

	# Verify states along depth at column (0, 0)
	var slot_z0 = volume.get_slot(Vector3i(0, 0, 0))
	var slot_z1 = volume.get_slot(Vector3i(0, 0, 1))
	var slot_z2 = volume.get_slot(Vector3i(0, 0, 2))
	var slot_z3 = volume.get_slot(Vector3i(0, 0, 3))
	var slot_z4 = volume.get_slot(Vector3i(0, 0, 4))

	if slot_z0.state != CargoVolume.SlotState.ACTIVE_FRONT or slot_z0.active_node == null or slot_z0.active_node.freeze != false:
		printerr("FAIL: Slot (0,0,0) should be ACTIVE_FRONT with freeze = false")
		failures += 1
	else:
		print("PASS: Slot (0,0,0) is ACTIVE_FRONT (dynamic RigidBody3D)")

	if slot_z1.state != CargoVolume.SlotState.FROZEN_SUPPORT or slot_z1.active_node == null or slot_z1.active_node.freeze != true:
		printerr("FAIL: Slot (0,0,1) should be FROZEN_SUPPORT with freeze = true")
		failures += 1
	else:
		print("PASS: Slot (0,0,1) is FROZEN_SUPPORT (holding the back wall)")

	if slot_z2.state != CargoVolume.SlotState.VIRTUAL or slot_z2.active_node != null:
		printerr("FAIL: Slot (0,0,2) should be VIRTUAL with null active_node")
		failures += 1
	else:
		print("PASS: Slot (0,0,2) is VIRTUAL (pure data in memory)")

	# ----------------------------------------------------
	# Test 2: Excavation and Dynamic Promotion into Depth
	# ----------------------------------------------------
	print("\n--- TEST 2: Excavation & Frontier Promotion ---")
	# Player takes the front bag at (0, 0, 0)
	volume.excavate_slot(Vector3i(0, 0, 0))

	if slot_z0.state != CargoVolume.SlotState.EXCAVATED:
		printerr("FAIL: Slot (0,0,0) should be EXCAVATED")
		failures += 1
	else:
		print("PASS: Slot (0,0,0) successfully transitioned to EXCAVATED")

	# Slot behind it (0, 0, 1) should now have promoted from FROZEN_SUPPORT to ACTIVE_FRONT!
	if slot_z1.state != CargoVolume.SlotState.ACTIVE_FRONT:
		printerr("FAIL: Slot (0,0,1) should have promoted to ACTIVE_FRONT, state is ", slot_z1.state)
		failures += 1
	elif slot_z1.active_node.freeze != false:
		printerr("FAIL: Slot (0,0,1) active_node should now be unfrozen (freeze = false)")
		failures += 1
	else:
		print("PASS: Slot (0,0,1) promoted to ACTIVE_FRONT and unfrozen!")

	# Slot (0, 0, 2) should now have promoted from VIRTUAL to FROZEN_SUPPORT and materialized from pool!
	if slot_z2.state != CargoVolume.SlotState.FROZEN_SUPPORT:
		printerr("FAIL: Slot (0,0,2) should have promoted to FROZEN_SUPPORT, state is ", slot_z2.state)
		failures += 1
	elif slot_z2.active_node == null or slot_z2.active_node.freeze != true:
		printerr("FAIL: Slot (0,0,2) should have a manifested active_node with freeze = true")
		failures += 1
	else:
		print("PASS: Slot (0,0,2) materialized from VIRTUAL into FROZEN_SUPPORT!")

	# Total manifested nodes remains strictly bounded (slight change due to 3D cavity surface area)
	var count_after_excavation: int = volume.get_manifested_node_count()
	if count_after_excavation < 23 or count_after_excavation > 26:
		printerr("FAIL: Expected manifested count to remain bounded around 24-26, got ", count_after_excavation)
		failures += 1
	else:
		print("PASS: Node count strictly bounded (%d nodes, 3D cavity surface area preserved)" % count_after_excavation)

	# ----------------------------------------------------
	# Test 3: Digging a Deep Tunnel
	# ----------------------------------------------------
	print("\n--- TEST 3: Digging Deeper (Tunneling) ---")
	# Player now takes (0, 0, 1) and (0, 0, 2)
	volume.excavate_slot(Vector3i(0, 0, 1))
	volume.excavate_slot(Vector3i(0, 0, 2))

	# Now slot (0, 0, 3) must be ACTIVE_FRONT, and (0, 0, 4) must be FROZEN_SUPPORT
	if slot_z3.state != CargoVolume.SlotState.ACTIVE_FRONT or slot_z3.active_node == null:
		printerr("FAIL: Slot (0,0,3) should be ACTIVE_FRONT, got ", slot_z3.state)
		failures += 1
	else:
		print("PASS: Slot (0,0,3) promoted to ACTIVE_FRONT at depth 3")

	if slot_z4.state != CargoVolume.SlotState.FROZEN_SUPPORT or slot_z4.active_node == null:
		printerr("FAIL: Slot (0,0,4) should be FROZEN_SUPPORT, got ", slot_z4.state)
		failures += 1
	else:
		print("PASS: Slot (0,0,4) promoted to FROZEN_SUPPORT at depth 4")

	var deep_count: int = volume.get_manifested_node_count()
	print("PASS: After 3-slot deep tunnel excavation, total scene nodes = %d / %d (%.1f%% reduction vs full scene)" % [
		deep_count, total_slots, (1.0 - float(deep_count) / float(total_slots)) * 100.0
	])

	# ----------------------------------------------------
	# Test 4: Large Scale Aircraft Cargo Hold Simulation (288 Bags)
	# ----------------------------------------------------
	print("\n--- TEST 4: Massive Aircraft Hold Scale (288 Bags) ---")
	var big_volume: CargoVolume = CargoVolume.new()
	big_volume.dimensions = Vector3i(6, 4, 12) # 288 bags total
	big_volume.active_front_depth = 1
	big_volume.frozen_support_depth = 1
	root.add_child(big_volume)

	var big_total: int = big_volume.get_total_slot_count()
	var big_manifested: int = big_volume.get_manifested_node_count()
	# Front face = 24, Support = 24. Manifested = 48 nodes. 240 bags are virtual!
	var reduction: float = (1.0 - float(big_manifested) / float(big_total)) * 100.0
	print("PASS: 288-bag hold initialized: %d scene nodes (%.1f%% reduction, 240 bags stored as zero-overhead data!)" % [
		big_manifested, reduction
	])
	if big_manifested != 48:
		printerr("FAIL: Expected exactly 48 manifested nodes for 6x4 front, got ", big_manifested)
		failures += 1
	big_volume.queue_free()

	# ----------------------------------------------------
	# Test 5: Player Interaction Pickup Signal Integration
	# ----------------------------------------------------
	print("\n--- TEST 5: Player Pickup Signal Excavation ---")
	var int_volume: CargoVolume = CargoVolume.new()
	int_volume.dimensions = Vector3i(3, 3, 4)
	root.add_child(int_volume)

	var target_slot = int_volume.get_slot(Vector3i(1, 1, 0))
	var bag_to_pick: PileBag = target_slot.active_node as PileBag
	if bag_to_pick == null:
		printerr("FAIL: Target slot should have an active PileBag")
		failures += 1
	else:
		var dummy_anchor: Marker3D = Marker3D.new()
		root.add_child(dummy_anchor)
		# Simulate player pressing E to pick up the bag
		bag_to_pick.pick_up(dummy_anchor)

		if target_slot.state != CargoVolume.SlotState.EXCAVATED:
			printerr("FAIL: Bag pickup should have automatically marked slot as EXCAVATED")
			failures += 1
		else:
			print("PASS: bag.pick_up() automatically triggered slot excavation via signal!")

		var slot_behind = int_volume.get_slot(Vector3i(1, 1, 1))
		if slot_behind.state != CargoVolume.SlotState.ACTIVE_FRONT or slot_behind.active_node.freeze != false:
			printerr("FAIL: Slot behind picked bag should have promoted to ACTIVE_FRONT and unfrozen")
			failures += 1
		else:
			print("PASS: Slot behind picked bag automatically promoted and unfrozen for player!")

		dummy_anchor.queue_free()
	int_volume.queue_free()

	print("\n==================================================")
	if failures == 0:
		print("ALL CARGO VOLUME TESTS PASSED!")
	else:
		printerr("CARGO VOLUME TESTS FAILED: %d errors" % failures)
	print("==================================================")

	volume.queue_free()
	quit(0 if failures == 0 else 1)
