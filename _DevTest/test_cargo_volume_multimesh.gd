extends SceneTree

const CargoVolume = preload("res://scripts/baggage/cargo_volume.gd")

var _failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	print("==================================================")
	print("STARTING TEST: CargoVolume MultiMesh Rendering")
	print("==================================================")

	var volume: CargoVolume = CargoVolume.new()
	volume.dimensions = Vector3i(4, 3, 5) # 60 slots
	volume.active_front_depth = 1
	volume.frozen_support_depth = 1
	volume.generation_seed = 42

	root.add_child(volume)
	volume.generate_volume()

	var manifested: int = volume.get_manifested_node_count()
	var virtual_mm: int = volume.get_virtual_slot_count()
	var total: int = volume.get_total_slot_count()

	print("Total slots: %d" % total)
	print("Manifested nodes (Active + Frozen): %d" % manifested)
	print("Virtual MultiMesh instances: %d" % virtual_mm)

	if manifested + virtual_mm != total:
		printerr("FAIL: manifested (%d) + virtual (%d) != total (%d)" % [manifested, virtual_mm, total])
		_failures += 1
	else:
		print("PASS: 100% of volume slots are visually rendered! (manifested + virtual == total)")

	# Verify MultiMeshes have valid instance counts matching virtual slots
	var mm_list: Array[MultiMeshInstance3D] = volume.get_multimesh_instances()
	if mm_list.size() != 5:
		printerr("FAIL: Expected 5 MultiMesh instances, got ", mm_list.size())
		_failures += 1
	else:
		print("PASS: Exactly 5 MultiMesh instances configured (one per bag model)")

	var total_instances_checked: int = 0
	for mmi: MultiMeshInstance3D in mm_list:
		var mm: MultiMesh = mmi.multimesh
		total_instances_checked += mm.instance_count

	if total_instances_checked != virtual_mm:
		printerr("FAIL: MultiMesh instance count sum (%d) != virtual_mm (%d)" % [total_instances_checked, virtual_mm])
		_failures += 1
	else:
		print("PASS: Verified %d MultiMesh instances across 5 mesh models!" % total_instances_checked)

	# Verify every virtual slot has non-zero transform and valid color
	for x in range(volume.dimensions.x):
		for y in range(volume.dimensions.y):
			for z in range(volume.dimensions.z):
				var s: CargoVolume.SlotData = volume.get_slot(Vector3i(x, y, z))
				if s.state == CargoVolume.SlotState.VIRTUAL:
					if s.local_transform.origin.is_zero_approx():
						printerr("FAIL: Slot (%d,%d,%d) local_transform origin is ZERO!" % [x, y, z])
						_failures += 1
					if s.color.a == 0.0:
						printerr("FAIL: Slot (%d,%d,%d) color alpha is 0.0!" % [x, y, z])
						_failures += 1

	# Excavate a slot and verify transition
	print("\n--- Testing Excavation & MultiMesh promotion ---")
	var slot_to_promote: CargoVolume.SlotData = volume.get_slot(Vector3i(0, 0, 2))
	var original_color: Color = slot_to_promote.color
	var original_origin: Vector3 = slot_to_promote.local_transform.origin

	if slot_to_promote.state != CargoVolume.SlotState.VIRTUAL:
		printerr("FAIL: Slot (0,0,2) was expected to be VIRTUAL")
		_failures += 1

	# Excavate front bag (0,0,0)
	volume.excavate_slot(Vector3i(0, 0, 0))

	# Now slot (0,0,2) should promote from VIRTUAL to FROZEN_SUPPORT!
	if slot_to_promote.state != CargoVolume.SlotState.FROZEN_SUPPORT:
		printerr("FAIL: Slot (0,0,2) did not promote to FROZEN_SUPPORT: state = ", slot_to_promote.state)
		_failures += 1
	else:
		print("PASS: Slot (0,0,2) successfully promoted from VIRTUAL to FROZEN_SUPPORT!")

	if slot_to_promote.active_node == null:
		printerr("FAIL: Promoted slot active_node is null!")
		_failures += 1
	else:
		var node_pos: Vector3 = slot_to_promote.active_node.transform.origin
		if node_pos.distance_to(original_origin) > 0.01:
			printerr("FAIL: Promoted node position mismatch: %v vs %v" % [node_pos, original_origin])
			_failures += 1
		else:
			print("PASS: Promoted node spawned at exact slot origin!")

	var new_manifested: int = volume.get_manifested_node_count()
	var new_virtual: int = volume.get_virtual_slot_count()
	print("Post-excavation: manifested = %d, virtual = %d" % [new_manifested, new_virtual])

	var state_counts: Dictionary = {0: 0, 1: 0, 2: 0, 3: 0}
	for x in range(volume.dimensions.x):
		for y in range(volume.dimensions.y):
			for z in range(volume.dimensions.z):
				var s: CargoVolume.SlotData = volume.get_slot(Vector3i(x, y, z))
				state_counts[s.state] += 1
	print("State counts: VIRTUAL=%d, FROZEN=%d, ACTIVE=%d, EXCAVATED=%d" % [
		state_counts[0], state_counts[1], state_counts[2], state_counts[3]
	])
	if new_manifested + new_virtual != (total - 1):
		printerr("FAIL: Post-excavation manifested (%d) + virtual (%d) != %d" % [
			new_manifested, new_virtual, total - 1
		])
		_failures += 1
	else:
		print("PASS: Post-excavation visual count is 100% consistent (59 visible / 59 remaining)!")

	print("\n==================================================")
	if _failures == 0:
		print("CARGO MULTIMESH TEST: ALL PASS")
	else:
		printerr("CARGO MULTIMESH TEST: FAIL (%d errors)" % _failures)
	print("==================================================")

	volume.queue_free()
	quit(1 if _failures > 0 else 0)
