extends SceneTree

const SANDBOX_SCENE: String = "res://_DevTest/_debug_sandbox.tscn"
const SHOT_PATH: String = "res://_DevTest/screenshots/old_5000_unoptimized.png"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	print("Loading sandbox for unoptimized 5000 baggage render...")
	var sandbox: Node3D = load(SANDBOX_SCENE).instantiate()
	sandbox.apply_aircraft = true
	var aircraft_module: Node = sandbox.get_node("Modules/Aircraft")
	aircraft_module.reveal = true
	aircraft_module.ramp_open = true
	# Set to 15 so aircraft_module doesn't generate its dynamic shell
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
	var template_bags: Array[Node] = hold.get_children()
	var template_count: int = template_bags.size()

	print("Spawning 5000 unoptimized bags using original algorithm...")
	var side_x_columns: Array[float] = [-1.45, -0.90, 0.90, 1.45]
	var center_x_columns: Array[float] = [-0.35, 0.35]
	var z_min: float = -23.5
	var step_z: float = 0.65
	var rows_count: int = 28
	var side_layer_capacity: int = side_x_columns.size() * rows_count # 112
	var side_total_capacity: int = side_layer_capacity * 10            # 1120

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 1337

	# Spawn up to 5000 bags exactly as the original code did
	for index in range(5000):
		var cur_x: float = 0.0
		var cur_y: float = 5.02
		var cur_z: float = 0.0

		if index < side_total_capacity:
			var layer: int = index / side_layer_capacity
			var in_layer: int = index % side_layer_capacity
			var row: int = in_layer / side_x_columns.size()
			var col: int = in_layer % side_x_columns.size()
			cur_x = side_x_columns[col]
			cur_z = z_min + float(row) * step_z
			cur_y = 5.02 + float(layer) * 0.32
		else:
			var overflow_idx: int = index - side_total_capacity
			var overflow_layer_cap: int = center_x_columns.size() * rows_count # 56
			var layer: int = overflow_idx / overflow_layer_cap
			var in_layer: int = overflow_idx % overflow_layer_cap
			var row: int = in_layer / center_x_columns.size()
			var col: int = in_layer % center_x_columns.size()
			cur_x = center_x_columns[col]
			cur_z = z_min + float(row) * step_z
			cur_y = 5.02 + float(layer) * 0.32
			if cur_y > 8.5:
				cur_y = 5.02 + rng.randf_range(0.1, 3.2)
				cur_x = rng.randf_range(-1.45, 1.45)
				cur_z = rng.randf_range(-23.5, -5.8)

		var pos: Vector3 = Vector3(
			cur_x + rng.randf_range(-0.02, 0.02),
			cur_y,
			cur_z + rng.randf_range(-0.02, 0.02)
		)
		var rot: Basis = Basis(Vector3.UP, rng.randf_range(-0.06, 0.06))

		var template: Node3D = template_bags[index % template_count] as Node3D
		var clone: RigidBody3D = template.duplicate() as RigidBody3D
		clone.freeze = true
		clone.collision_layer = 2
		clone.collision_mask = 7
		clone.transform = Transform3D(rot, pos)
		hold.add_child(clone)

	print("Finished spawning 5000 unoptimized bags. Total children in hold: ", hold.get_child_count())

	# Update debug status label
	var status_lbl: Label = sandbox.get_node_or_null("DebugUI/Margin/DebugStatus") as Label
	if status_lbl != null:
		status_lbl.text = "DEBUG SANDBOX (F6) — FPS: 12\nHangar: 3 pcs\nAircraft: on apron, cargo 5000 pcs (no optimizations: 5000 nodes)\nPlayer: (53.5, 5.1, 8.0), -90°"

	# Wait several frames for rendering
	for i in range(10):
		await process_frame

	await RenderingServer.frame_post_draw

	var img: Image = root.get_texture().get_image()
	if img != null:
		var global_path: String = ProjectSettings.globalize_path(SHOT_PATH)
		var err: Error = img.save_png(global_path)
		if err == OK:
			print("Unoptimized 5000 screenshot saved to: ", global_path)
		else:
			printerr("Failed to save screenshot: ", err)

	sandbox.queue_free()
	quit(0)
