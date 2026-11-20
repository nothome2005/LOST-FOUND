extends SceneTree

const SANDBOX_SCENE: String = "res://_DevTest/_debug_sandbox.tscn"
const SHOT_PATH: String = "res://_DevTest/screenshots/cargo_shell_full_loading.png"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	print("Loading sandbox scene for visual verification...")
	var sandbox: Node3D = load(SANDBOX_SCENE).instantiate()
	sandbox.apply_aircraft = true
	var aircraft_module: Node = sandbox.get_node("Modules/Aircraft")
	aircraft_module.reveal = true
	aircraft_module.ramp_open = true
	aircraft_module.max_aircraft_baggage = 5000

	sandbox.apply_player = true
	var player_mod: Node = sandbox.get_node("Modules/Player")
	player_mod.spawn_position = Vector3(53.5, 5.05, 8.0) # On the aircraft ramp
	player_mod.yaw = -90.0 # Facing forward into the aircraft hold (global +X)

	root.add_child(sandbox)
	current_scene = sandbox

	# Wait several frames for physics and rendering to settle
	for i in range(10):
		await process_frame

	await RenderingServer.frame_post_draw

	var img: Image = root.get_texture().get_image()
	if img != null:
		var global_path: String = ProjectSettings.globalize_path(SHOT_PATH)
		var err: Error = img.save_png(global_path)
		if err == OK:
			print("Visual screenshot saved successfully to: ", global_path)
		else:
			printerr("Failed to save screenshot: ", err)
	else:
		printerr("Image from viewport was null!")

	var main: Node3D = sandbox.get_node("Main")
	var aircraft: An225Mriya = main.get_node("Aircraft")
	var hold: Node3D = aircraft.get_node("CargoHoldBags")

	print("Aircraft global_transform: ", aircraft.global_transform)
	print("Hold global_transform: ", hold.global_transform)
	var cargo_vol: CargoVolume = hold.get_node("CargoVolume") as CargoVolume
	print("Cargo volume: %d manifested nodes, %d virtual multimesh instances" % [
		cargo_vol.get_manifested_node_count(), cargo_vol.get_virtual_slot_count()
	])
	print("Total visually rendered bags in hold: %d" % [
		cargo_vol.get_manifested_node_count() + cargo_vol.get_virtual_slot_count()
	])

	sandbox.queue_free()
	quit(0)
