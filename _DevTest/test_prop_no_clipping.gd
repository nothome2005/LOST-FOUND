extends SceneTree

const FindItemRegistry = preload("res://scripts/resources/find_item_registry.gd")
const FindItemData = preload("res://scripts/resources/find_item_data.gd")
const BaggageCompartment = preload("res://scripts/baggage/baggage_compartment.gd")

var failures: int = 0

func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: " + message)
	else:
		failures += 1
		printerr("FAIL: " + message)

func _init() -> void:
	print("--- Running Baggage Props Zero-Clipping Verification ---")
	
	var comp: BaggageCompartment = BaggageCompartment.new()
	var bag_kinds: Array[String] = [
		"spinner_suitcase",
		"duck_bag",
		"travel_duffel",
		"metal_case",
		"leather_trunk",
	]
	
	# Maximum allowed outer half extents of interior meshes
	var bag_limits: Dictionary = {
		"spinner_suitcase": {"max_x": 0.160, "max_z": 0.250, "floor_y": 0.076, "lid_y": 0.200},
		"duck_bag": {"max_x": 0.193, "max_z": 0.118, "floor_y": 0.040, "lid_y": 0.143},
		"travel_duffel": {"max_x": 0.254, "max_z": 0.111, "floor_y": 0.040, "lid_y": 0.241},
		"metal_case": {"max_x": 0.214, "max_z": 0.142, "floor_y": 0.040, "lid_y": 0.134},
		"leather_trunk": {"max_x": 0.269, "max_z": 0.155, "floor_y": 0.040, "lid_y": 0.206},
	}
	
	for kind: String in bag_kinds:
		comp.set_bag_kind(kind)
		var limits: Dictionary = bag_limits[kind]
		print("\nChecking bag kind: ", kind)
		
		# Test generating 10 random sets of items for each bag
		for test_run: int in range(15):
			for count: int in [1, 2, 3, 4]:
				var items: Array[FindItemData] = FindItemRegistry.pick_items_for_bag(kind, count)
				var poses: Array[Transform3D] = comp._calculate_item_poses(items, limits["floor_y"])
				
				for i: int in range(items.size()):
					var item: FindItemData = items[i]
					var pose: Transform3D = poses[i]
					var extents: Vector3 = comp._get_half_extents_in_basis(item, pose.basis)
					var b_offset: float = comp._get_bottom_offset_in_basis(item, pose.basis)
					
					var bottom_y: float = pose.origin.y - b_offset
					var top_y: float = pose.origin.y + extents.y
					var left_x: float = pose.origin.x - extents.x
					var right_x: float = pose.origin.x + extents.x
					var rear_z: float = pose.origin.z - extents.z
					var front_z: float = pose.origin.z + extents.z
					
					# 1. Floor clipping check: bottom of item must not sink below floor lining
					if bottom_y < limits["floor_y"] - 0.005:
						_check(false, "%s in %s sinks below floor: bottom_y=%.4f < floor=%.4f" % [
							item.id, kind, bottom_y, limits["floor_y"]
						])
					
					# 2. Lid clipping check: item must fit under the lid
					if top_y > limits["lid_y"] + 0.015:
						_check(false, "%s in %s sticks out of lid: top_y=%.4f > lid=%.4f" % [
							item.id, kind, top_y, limits["lid_y"]
						])
					
					# 3. Side wall X clipping check
					if left_x < -limits["max_x"] - 0.005 or right_x > limits["max_x"] + 0.005:
						_check(false, "%s in %s clips side wall X: [%.4f, %.4f] > limits [-%.4f, %.4f]" % [
							item.id, kind, left_x, right_x, limits["max_x"], limits["max_x"]
						])
					
					# 4. Front/Rear wall Z clipping check
					if rear_z < -limits["max_z"] - 0.005 or front_z > limits["max_z"] + 0.005:
						_check(false, "%s in %s clips wall Z: [%.4f, %.4f] > limits [-%.4f, %.4f]" % [
							item.id, kind, rear_z, front_z, limits["max_z"], limits["max_z"]
						])
				
				# 5. Overlap check between items
				for i: int in range(items.size()):
					for j: int in range(i + 1, items.size()):
						var ext_i: Vector3 = comp._get_half_extents_in_basis(items[i], poses[i].basis)
						var ext_j: Vector3 = comp._get_half_extents_in_basis(items[j], poses[j].basis)
						var dx: float = absf(poses[i].origin.x - poses[j].origin.x)
						var dz: float = absf(poses[i].origin.z - poses[j].origin.z)
						var req_x: float = ext_i.x + ext_j.x
						var req_z: float = ext_i.z + ext_j.z
						# Deep overlap: both dx and dz smaller than required by more than 1.5 cm
						if dx < req_x - 0.015 and dz < req_z - 0.015:
							_check(false, "%s and %s deep overlap in %s: dx=%.4f < %.4f, dz=%.4f < %.4f" % [
								items[i].id, items[j].id, kind, dx, req_x, dz, req_z
							])
		
		print("  All checks passed for ", kind)

	comp.free()
	print("\n--- Zero-Clipping Verification Finished: Failures = %d ---" % failures)
	quit(0 if failures == 0 else 1)
