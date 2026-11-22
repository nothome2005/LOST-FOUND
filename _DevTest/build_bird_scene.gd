@tool
extends SceneTree

func _init() -> void:
	print("Building bird.tscn...")
	
	var bird_scene_dir := "res://scenes/world/birds"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(bird_scene_dir))
	
	var bird_script: Script = load("res://scripts/world/bird.gd")
	var glb_scene: PackedScene = load("res://assets/3d/wildlife/bird/bird.glb")
	var shadow_glide_tex: Texture2D = load("res://assets/textures/world/bird/bird_shadow_glide.png")
	
	assert(bird_script != null, "bird.gd must exist")
	assert(glb_scene != null, "bird.glb must exist")
	assert(shadow_glide_tex != null, "bird_shadow_glide.png must exist")
	
	var root := Node3D.new()
	root.name = "AmbientBird"
	root.set_script(bird_script)
	
	# Visual container
	var visual := Node3D.new()
	visual.name = "Visual"
	visual.unique_name_in_owner = true
	root.add_child(visual)
	visual.owner = root
	
	var model: Node3D = glb_scene.instantiate()
	model.name = "Model"
	visual.add_child(model)
	model.owner = root
	# Set owner for all children of model so they serialize properly
	for child in model.get_children():
		child.owner = root
		for subchild in child.get_children():
			subchild.owner = root
	
	# Decal
	var decal := Decal.new()
	decal.name = "ShadowDecal"
	decal.unique_name_in_owner = true
	decal.top_level = true
	decal.size = Vector3(2.6, 50.0, 2.6)
	decal.texture_albedo = shadow_glide_tex
	decal.modulate = Color(0.0, 0.0, 0.0, 0.65)
	root.add_child(decal)
	decal.owner = root
	
	# AnimationPlayer & AnimationLibrary
	var anim_player := AnimationPlayer.new()
	anim_player.name = "AnimationPlayer"
	anim_player.unique_name_in_owner = true
	root.add_child(anim_player)
	anim_player.owner = root
	
	var anim_lib := AnimationLibrary.new()
	
	# 1. Glide Animation
	var anim_glide := Animation.new()
	anim_glide.length = 1.0
	anim_glide.loop_mode = Animation.LOOP_LINEAR
	
	var track_l := anim_glide.add_track(Animation.TYPE_VALUE)
	anim_glide.track_set_path(track_l, NodePath("Visual/Model/LeftWing:rotation"))
	anim_glide.track_insert_key(track_l, 0.0, Vector3.ZERO)
	anim_glide.track_insert_key(track_l, 1.0, Vector3.ZERO)
	
	var track_r := anim_glide.add_track(Animation.TYPE_VALUE)
	anim_glide.track_set_path(track_r, NodePath("Visual/Model/RightWing:rotation"))
	anim_glide.track_insert_key(track_r, 0.0, Vector3.ZERO)
	anim_glide.track_insert_key(track_r, 1.0, Vector3.ZERO)
	
	anim_lib.add_animation("glide", anim_glide)
	
	# 2. Flap Animation
	var anim_flap := Animation.new()
	anim_flap.length = 0.32
	anim_flap.loop_mode = Animation.LOOP_LINEAR
	
	var flap_l := anim_flap.add_track(Animation.TYPE_VALUE)
	anim_flap.track_set_path(flap_l, NodePath("Visual/Model/LeftWing:rotation"))
	anim_flap.track_insert_key(flap_l, 0.00, Vector3.ZERO)
	anim_flap.track_insert_key(flap_l, 0.09, Vector3(0.0, 0.0, 0.55))
	anim_flap.track_insert_key(flap_l, 0.20, Vector3(0.0, 0.0, -0.65))
	anim_flap.track_insert_key(flap_l, 0.32, Vector3.ZERO)
	
	var flap_r := anim_flap.add_track(Animation.TYPE_VALUE)
	anim_flap.track_set_path(flap_r, NodePath("Visual/Model/RightWing:rotation"))
	anim_flap.track_insert_key(flap_r, 0.00, Vector3.ZERO)
	anim_flap.track_insert_key(flap_r, 0.09, Vector3(0.0, 0.0, -0.55))
	anim_flap.track_insert_key(flap_r, 0.20, Vector3(0.0, 0.0, 0.65))
	anim_flap.track_insert_key(flap_r, 0.32, Vector3.ZERO)
	
	anim_lib.add_animation("flap", anim_flap)
	anim_player.add_animation_library("", anim_lib)
	anim_player.autoplay = "glide"
	
	var packed_scene := PackedScene.new()
	var pack_err := packed_scene.pack(root)
	if pack_err != OK:
		printerr("Failed to pack bird scene: ", pack_err)
		quit(1)
		return
		
	var target_path := "res://scenes/world/birds/bird.tscn"
	var save_err := ResourceSaver.save(packed_scene, target_path)
	if save_err != OK:
		printerr("Failed to save bird.tscn: ", save_err)
		quit(1)
		return
		
	print("SUCCESS: Generated bird.tscn successfully at ", target_path)
	quit(0)
