@tool
extends SceneTree

func _init() -> void:
	print("\n==================================================")
	print("TEST: Carry Inspection (LMB 3D Rotation & Wheel Zoom)")
	print("==================================================")

	var player_scene: PackedScene = load("res://scenes/player/player.tscn")
	assert(player_scene != null, "Player scene must load")
	var player: CharacterBody3D = player_scene.instantiate() as CharacterBody3D
	root.add_child(player)

	var suitcase_scene: PackedScene = load("res://scenes/items/spinner_suitcase_pile.tscn")
	assert(suitcase_scene != null, "Suitcase pile scene must load")
	var suitcase: RigidBody3D = suitcase_scene.instantiate() as RigidBody3D
	root.add_child(suitcase)

	# Await 1 frame for all nodes to enter tree and execute _ready()
	await process_frame

	var interaction: RayCast3D = player.get_node("%Interaction") as RayCast3D
	var camera: Camera3D = player.get_node("%Camera3D") as Camera3D
	var carry_anchor: Marker3D = player.get_node("%CarryAnchor") as Marker3D
	assert(interaction != null and camera != null and carry_anchor != null, "Player nodes must exist")

	# 1. Test Pick Up
	interaction.held_item = suitcase
	suitcase.pick_up(carry_anchor)
	interaction.carry_clearance.add_exception(suitcase)
	assert(interaction.held_item == suitcase, "Suitcase must be held")
	assert(suitcase.get_parent() == carry_anchor, "Suitcase must be child of carry anchor")
	print("PASS 1: Item successfully picked up and attached to CarryAnchor")

	# Let pickup tween complete
	suitcase.cancel_pickup_tween()
	suitcase.position = Vector3.ZERO
	suitcase.rotation = Vector3.ZERO

	# 2. Test LMB Rotation
	var initial_basis: Basis = suitcase.transform.basis
	assert(initial_basis.is_equal_approx(Basis.IDENTITY), "Initial basis must be identity")

	# Simulate dragging mouse right by 100 pixels
	interaction.rotate_held_item(Vector2(100.0, 0.0))
	assert(not suitcase.transform.basis.is_equal_approx(initial_basis), "Suitcase must have rotated after mouse drag")
	assert(suitcase.position.is_equal_approx(Vector3.ZERO), "Suitcase position must stay at Vector3.ZERO")

	# Check direction: front (-Z) should have turned right (+X)
	var front: Vector3 = suitcase.transform.basis * Vector3(0, 0, -1)
	assert(front.x > 0.0, "Suitcase front must turn right when dragging right")
	print("PASS 2: LMB 3D rotation works with correct yaw direction and stays centered")

	# Simulate dragging mouse up by 100 pixels
	interaction.rotate_held_item(Vector2(0.0, -100.0))
	var tilted_front: Vector3 = suitcase.transform.basis * Vector3(0, 0, -1)
	assert(tilted_front.y > 0.0, "Suitcase front must tilt up when dragging up")
	print("PASS 3: LMB 3D rotation works with correct pitch direction")

	# 3. Test Mouse Wheel Zoom
	interaction._update_carry_position()
	var rest_anchor_pos: Vector3 = carry_anchor.position
	print("  Rest carry position: ", rest_anchor_pos)
	assert(rest_anchor_pos.z < -0.8, "Rest carry should be far (~ -0.95)")

	# Zoom in 3 steps
	interaction.zoom_carry(1.0)
	interaction.zoom_carry(1.0)
	interaction.zoom_carry(1.0)
	assert(interaction.carry_zoom_target > 0.5, "carry_zoom_target should have increased")

	# Run physics steps to let zoom smoothly interpolate
	for step: int in range(20):
		interaction._physics_process(0.016)

	print("  Zoomed-in carry position: ", carry_anchor.position)
	assert(carry_anchor.position.z > rest_anchor_pos.z, "Zoomed-in carry must be closer to camera (less negative Z)")
	assert(carry_anchor.position.x < rest_anchor_pos.x, "Zoomed-in carry must move toward center (smaller X)")
	print("PASS 4: Mouse wheel smoothly brings bag closer and centers it in view")

	# Zoom out back to rest position
	interaction.zoom_carry(-1.0)
	interaction.zoom_carry(-1.0)
	interaction.zoom_carry(-1.0)
	for step: int in range(20):
		interaction._physics_process(0.016)
	print("  Zoomed-out carry position: ", carry_anchor.position)
	assert(is_equal_approx(carry_anchor.position.z, rest_anchor_pos.z), "Zoomed-out position should return to rest anchor")
	print("PASS 5: Mouse wheel zooms back out to standard hip carry position")

	# Extra zoom out (pushing baggage further away)
	interaction.zoom_carry(-1.0)
	interaction.zoom_carry(-1.0)
	interaction.zoom_carry(-1.0)
	for step: int in range(20):
		interaction._physics_process(0.016)
	print("  Further zoomed-out carry position: ", carry_anchor.position)
	assert(carry_anchor.position.z < rest_anchor_pos.z, "Extra zoom out must push baggage further away (more negative Z)")
	print("PASS 6: Extra zoom out pushes baggage further away than resting pose")

	# 4. Test Middle Click Reset
	interaction.rotate_held_item(Vector2(50.0, 50.0))
	interaction.reset_carry_inspection()
	assert(interaction.carry_zoom_target == 0.0, "Middle click reset should zero zoom target")
	for step: int in range(20):
		interaction._physics_process(0.016)
	assert(is_equal_approx(carry_anchor.position.z, rest_anchor_pos.z), "Reset should return to standard hip carry position")
	print("PASS 7: Middle-click inspection reset zeroes target zoom and restores resting pose")

	# 5. Test Workbench FOV Zoom
	player.set("_inspection_item", suitcase)
	camera.fov = player.inspection_fov
	var original_fov: float = camera.fov
	# Wheel up in inspection
	var wheel_up_event: InputEventMouseButton = InputEventMouseButton.new()
	wheel_up_event.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel_up_event.pressed = true
	player._handle_inspection_input(wheel_up_event)
	assert(camera.fov < original_fov, "Camera FOV must zoom in on workbench wheel up")

	# Wheel down in inspection (back to original)
	var wheel_down_event: InputEventMouseButton = InputEventMouseButton.new()
	wheel_down_event.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel_down_event.pressed = true
	player._handle_inspection_input(wheel_down_event)
	assert(is_equal_approx(camera.fov, original_fov), "Camera FOV must zoom back out on workbench wheel down")

	# Wheel down further past 55.0 up to inspection_fov_max
	for click: int in range(12):
		player._handle_inspection_input(wheel_down_event)
	print("  Workbench max zoom-out FOV: ", camera.fov)
	assert(camera.fov > 55.0, "Workbench FOV must allow zooming out beyond 55 degrees")
	assert(is_equal_approx(camera.fov, player.inspection_fov_max), "Workbench FOV must zoom out up to inspection_fov_max")
	print("PASS 8: Workbench inspection mouse wheel FOV zoom allows zooming out further up to inspection_fov_max")

	# Cleanup
	player.queue_free()
	suitcase.queue_free()

	print("\n==================================================")
	print("ALL CARRY INSPECTION TESTS PASSED!")
	print("==================================================")
	quit(0)
