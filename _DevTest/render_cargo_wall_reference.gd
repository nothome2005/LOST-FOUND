extends SceneTree

const SANDBOX_SCENE: String = "res://_DevTest/_debug_sandbox.tscn"
const SHOT_PATH: String = "res://_DevTest/screenshots/cargo_wall_reference_test.png"
const CargoVolume = preload("res://scripts/baggage/cargo_volume.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	print("Loading sandbox for full-wall reference render...")
	var sandbox: Node3D = load(SANDBOX_SCENE).instantiate()
	sandbox.apply_aircraft = true
	var aircraft_module: Node = sandbox.get_node("Modules/Aircraft")
	aircraft_module.reveal = true
	aircraft_module.ramp_open = true
	# Set to 15 so aircraft_module doesn't generate its dual shelves
	aircraft_module.max_aircraft_baggage = 15

	sandbox.apply_player = true
	var player_mod: Node = sandbox.get_node("Modules/Player")
	player_mod.spawn_position = Vector3(53.5, 5.05, 8.0) # On the aircraft ramp
	player_mod.yaw = -90.0 # Facing forward into the aircraft hold (global +X)

	root.add_child(sandbox)
	current_scene = sandbox

	# Wait 2 frames for scene to initialize
	await process_frame
	await process_frame

	var main: Node3D = sandbox.get_node("Main")
	var aircraft: An225Mriya = main.get_node("Aircraft")
	var hold: Node3D = aircraft.get_node("CargoHoldBags")

	# Clean up default bags
	for child in hold.get_children():
		hold.remove_child(child)
		child.queue_free()

	# Create the monolithic full-hold CargoVolume matching the reference
	var vol: CargoVolume = CargoVolume.new()
	vol.name = "CargoVolumeFull"
	# 7 columns across X, 12 layers high in Y, 60 rows deep in Z = 5040 bags!
	vol.dimensions = Vector3i(7, 12, 60)
	vol.slot_spacing = Vector3(0.46, 0.27, 0.33)
	vol.origin_offset = Vector3.ZERO
	# Center X at 0.0, floor Y at 5.02, start Z at -23.5 (ramp edge)
	vol.position = Vector3(0.0, 5.02, -23.5)
	vol.active_front_depth = 1
	vol.frozen_support_depth = 0 # Front layer is active, rest is MultiMesh
	vol.generation_seed = 1337
	vol.yaw_jitter_deg = 8.0
	vol.tilt_jitter_deg = 3.0
	vol.position_jitter = Vector3(0.03, 0.015, 0.02)

	hold.add_child(vol)
	vol.generate_volume()

	var manifested: int = vol.get_manifested_node_count()
	var virtual_mm: int = vol.get_virtual_slot_count()
	var total: int = vol.get_total_slot_count()

	print("CargoVolume created: %d total slots (%d manifested nodes, %d virtual MultiMesh)" % [
		total, manifested, virtual_mm
	])

	# Update debug status label
	var status_lbl: Label = sandbox.get_node_or_null("DebugUI/Margin/DebugStatus") as Label
	if status_lbl != null:
		status_lbl.text = "DEBUG SANDBOX (F6) — FPS: %.0f\nHangar: 3 pcs\nAircraft: on apron, cargo %d pcs (active nodes: %d, 3-Tier Shell)\nPlayer: (53.5, 5.1, 8.0), -90°" % [
			Engine.get_frames_per_second(), total, manifested
		]

	# Wait several frames for rendering
	for i in range(10):
		await process_frame

	await RenderingServer.frame_post_draw

	var img: Image = root.get_texture().get_image()
	if img != null:
		var global_path: String = ProjectSettings.globalize_path(SHOT_PATH)
		var err: Error = img.save_png(global_path)
		if err == OK:
			print("Full-wall reference test screenshot saved to: ", global_path)
		else:
			printerr("Failed to save screenshot: ", err)

	sandbox.queue_free()
	quit(0)
