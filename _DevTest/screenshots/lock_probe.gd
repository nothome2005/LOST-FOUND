extends SceneTree
func _initialize() -> void:
	run.call_deferred()
func run() -> void:
	for kind: String in ["duck_bag","travel_duffel","spinner_suitcase","metal_case"]:
		var bag: Suitcase = (load("res://scenes/items/"+kind+".tscn") as PackedScene).instantiate()
		bag.freeze = true
		bag.shipment_seed = 1
		root.add_child(bag)
		for lock: BaggageLock in bag.opening.locks:
			print(kind," ",lock.name," ",lock.global_transform)
			if lock.slider:
				print("slider ",lock.slider.global_transform," tab ",lock.find_child("PullTab",true,false).global_transform)
		bag.free()
	quit()
