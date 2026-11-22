extends SceneTree

const FindItemRegistry = preload("res://scripts/resources/find_item_registry.gd")
const FindItemData = preload("res://scripts/resources/find_item_data.gd")
const BaggageCompartment = preload("res://scripts/baggage/baggage_compartment.gd")

func _init() -> void:
	print("--- Running Baggage Prop Placement Simulation ---")
	var comp: BaggageCompartment = BaggageCompartment.new()
	var all_items: Array[StringName] = FindItemRegistry.get_all_item_ids()
	
	var bag_kinds: Array[String] = [
		"spinner_suitcase",
		"duck_bag",
		"travel_duffel",
		"metal_case",
		"leather_trunk",
	]
	
	for kind: String in bag_kinds:
		comp.set_bag_kind(kind)
		print("\nTesting Bag Kind: ", kind)
		print("  compartment_size: ", comp.compartment_size, " offset: ", comp.compartment_offset)
		for count: int in [1, 2, 3, 4]:
			var poses: Array[Transform3D] = comp._calculate_slot_poses(count, comp.compartment_offset.y)
			print("  Count ", count, " poses:")
			for p: Transform3D in poses:
				print("    origin=", p.origin)
	
	comp.free()
	print("Done simulation script")
	quit(0)
