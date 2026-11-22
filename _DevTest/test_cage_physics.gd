extends SceneTree

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	print("--- Running ArchiveCage Physics & Structure Test ---")
	var hangar_scene: PackedScene = load("res://scenes/world/hangar.tscn") as PackedScene
	if hangar_scene == null:
		printerr("FAIL: Could not load hangar.tscn")
		quit(1)
		return

	var hangar: Node3D = hangar_scene.instantiate() as Node3D
	root.add_child(hangar)

	var lift: ArchiveLiftSystem = hangar.get_node_or_null("Equipment/ArchiveLiftSystem") as ArchiveLiftSystem
	var cage: AnimatableBody3D = lift.archive_cage if lift != null else null
	if cage == null:
		printerr("FAIL: Could not find the lift platform in the hangar scene")
		quit(1)
		return

	var floor_col: CollisionShape3D = cage.get_node_or_null("FloorCollision") as CollisionShape3D
	if floor_col == null:
		printerr("FAIL: FloorCollision is missing from the lift platform")
		quit(1)
		return

	var shape: BoxShape3D = floor_col.shape as BoxShape3D
	if shape == null:
		printerr("FAIL: FloorCollision shape is not BoxShape3D")
		quit(1)
		return

	print("PASS: FloorCollision found with size: ", shape.size)
	assert(shape.size.is_equal_approx(Vector3(2.4, 0.12, 1.86)), "Shape size should match 2.4 x 0.12 x 1.86")

	# Check model datablocks / node hierarchy
	var model: Node3D = cage.get_node_or_null("Model") as Node3D
	if model == null:
		printerr("FAIL: Model is missing from ArchiveCage")
		quit(1)
		return

	print("PASS: ArchiveCage model loaded successfully.")

	# Test dynamic drop test: drop a rigid body inside the cage
	var drop_body: RigidBody3D = RigidBody3D.new()
	var drop_shape: CollisionShape3D = CollisionShape3D.new()
	var box_shape: BoxShape3D = BoxShape3D.new()
	box_shape.size = Vector3(0.4, 0.2, 0.3)
	drop_shape.shape = box_shape
	drop_body.add_child(drop_shape)

	# Position above cage floor in global coordinates
	var cage_global_pos: Vector3 = cage.global_position
	root.add_child(drop_body)
	drop_body.global_position = cage_global_pos + Vector3(0.0, 1.0, 0.0)

	# Step physics for 30 frames (0.5s)
	for i in range(30):
		await physics_frame

	var final_y: float = drop_body.global_position.y - cage_global_pos.y
	print("Drop body final Y relative to cage: ", final_y)

	# Bottom of box is at final_y - 0.1 (half-height of box). Top of floor is at 0.12.
	# So final_y should be around 0.12 + 0.1 = 0.22.
	if final_y < 0.15:
		printerr("FAIL: Body fell through the cage floor! final_y = ", final_y)
		quit(1)
		return

	print("PASS: Dynamic body successfully landed on cage floor! final_y = ", final_y)
	print("--- All tests PASSED! ---")
	quit(0)
