extends SceneTree

const SANDBOX_SCENE: String = "res://_DevTest/_debug_sandbox.tscn"
const SHOT_PATH: String = "res://_DevTest/screenshots/test_multimesh_only.png"

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var sandbox: Node3D = load(SANDBOX_SCENE).instantiate()
	sandbox.apply_aircraft = true
	var aircraft_module: Node = sandbox.get_node("Modules/Aircraft")
	aircraft_module.reveal = true
	aircraft_module.ramp_open = true
	aircraft_module.max_aircraft_baggage = 5000

	sandbox.apply_player = true
	var player_mod: Node = sandbox.get_node("Modules/Player")
	player_mod.spawn_position = Vector3(53.5, 5.05, 8.0)
	player_mod.yaw = -90.0

	root.add_child(sandbox)
	current_scene = sandbox

	for i in range(10):
		await process_frame

	var main: Node3D = sandbox.get_node("Main")
	var aircraft: An225Mriya = main.get_node("Aircraft")
	var hold: Node3D = aircraft.get_node("CargoHoldBags")
	var vol: CargoVolume = hold.get_node("CargoVolume") as CargoVolume

	# HIDE the active front container!
	var active_cont: Node3D = vol.get_node("ActiveBaggage")
	active_cont.visible = false
	print("ActiveBaggage hidden. Only VirtualMultiMeshes remain visible.")

	var mm_cont: Node3D = vol.get_node("VirtualMultiMeshes")
	print("VirtualMultiMeshes visible: ", mm_cont.visible)
	var mmis: Array[MultiMeshInstance3D] = vol.get_multimesh_instances()
	for i in range(mmis.size()):
		var mmi: MultiMeshInstance3D = mmis[i]
		print("  MMI[%d] visible=%s, count=%d" % [i, mmi.visible, mmi.multimesh.instance_count])

	for i in range(10):
		await process_frame

	var img: Image = root.get_texture().get_image()
	if img != null:
		var global_path: String = ProjectSettings.globalize_path(SHOT_PATH)
		img.save_png(global_path)
		print("Screenshot saved to: ", global_path)

	sandbox.queue_free()
	quit(0)
