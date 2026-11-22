@tool
extends SceneTree

func _init() -> void:
	print("Building bird_flock.tscn...")
	
	var flock_script: Script = load("res://scripts/world/bird_flock.gd")
	var bird_scene: PackedScene = load("res://scenes/world/birds/bird.tscn")
	
	assert(flock_script != null, "bird_flock.gd must exist")
	assert(bird_scene != null, "bird.tscn must exist")
	
	var root := Node3D.new()
	root.name = "BirdFlock"
	root.set_script(flock_script)
	
	# Add 4 birds in the flock
	for i in range(4):
		var bird: AmbientBird = bird_scene.instantiate() as AmbientBird
		bird.name = "Bird_%d" % (i + 1)
		root.add_child(bird)
		bird.owner = root
	
	var packed_scene := PackedScene.new()
	var pack_err := packed_scene.pack(root)
	if pack_err != OK:
		printerr("Failed to pack bird_flock scene: ", pack_err)
		quit(1)
		return
		
	var target_path := "res://scenes/world/birds/bird_flock.tscn"
	var save_err := ResourceSaver.save(packed_scene, target_path)
	if save_err != OK:
		printerr("Failed to save bird_flock.tscn: ", save_err)
		quit(1)
		return
		
	print("SUCCESS: Generated bird_flock.tscn successfully at ", target_path)
	quit(0)
