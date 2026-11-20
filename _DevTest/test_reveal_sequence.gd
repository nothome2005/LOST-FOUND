extends SceneTree

const SANDBOX_SCENE: String = "res://_DevTest/_debug_sandbox.tscn"
const SHOT_PATH: String = "res://_DevTest/screenshots/test_reveal_sequence.png"

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	print("Testing exact gameplay sequence: reveal = false, then landing sequence...")
	var sandbox: Node3D = load(SANDBOX_SCENE).instantiate()
	root.add_child(sandbox)
	current_scene = sandbox

	# Initially aircraft is offscreen
	for i in range(5):
		await process_frame

	var main: Node3D = sandbox.get_node("Main")
	var aircraft: An225Mriya = main.get_node("Aircraft")
	var hold: Node3D = aircraft.get_node("CargoHoldBags")
	var vol: CargoVolume = hold.get_node("CargoVolume") as CargoVolume

	print("Before reveal:")
	print("  Aircraft global_pos: ", aircraft.global_position)
	print("  Aircraft visible: ", aircraft.visible)
	print("  CargoVolume global_pos: ", vol.global_position)
	print("  CargoVolume visible: ", vol.visible)

	# Simulate Landing Sequence
	print("\nSimulating LandingSequence:")
	aircraft.reveal()
	aircraft.open_ramp()
	var anim: AnimationPlayer = aircraft.get_node("%AnimationPlayer")
	anim.seek(anim.current_animation_length, true)

	for i in range(5):
		await process_frame

	print("After reveal:")
	print("  Aircraft global_pos: ", aircraft.global_position)
	print("  Aircraft visible: ", aircraft.visible)
	print("  CargoVolume global_pos: ", vol.global_position)
	print("  CargoVolume visible: ", vol.visible)

	var mm_cont: Node3D = vol.get_node("VirtualMultiMeshes")
	print("  VirtualMultiMeshes visible: ", mm_cont.visible, " is_inside_tree: ", mm_cont.is_inside_tree())
	var mmis: Array[MultiMeshInstance3D] = vol.get_multimesh_instances()
	for i in range(mmis.size()):
		var mmi: MultiMeshInstance3D = mmis[i]
		print("    MMI[%d] visible=%s, count=%d, global_pos=%v" % [
			i, mmi.visible, mmi.multimesh.instance_count, mmi.global_position
		])

	# Render camera from ramp looking into hold
	var player: Node3D = main.get_node("Player")
	player.global_position = Vector3(53.5, 5.05, 8.0)
	var cam: Camera3D = player.get_node("ShakePivot/Camera3D")
	cam.global_rotation_degrees = Vector3(0, -90, 0)

	for i in range(5):
		await process_frame

	var img: Image = root.get_texture().get_image()
	if img != null:
		var global_path: String = ProjectSettings.globalize_path(SHOT_PATH)
		img.save_png(global_path)
		print("Screenshot saved to: ", global_path)

	sandbox.queue_free()
	quit(0)
