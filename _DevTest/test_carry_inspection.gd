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
	var pivot_offset: Vector3 = suitcase.get_carry_pivot_offset()
	suitcase.position = -pivot_offset
	suitcase.rotation = Vector3.ZERO

	# 2. Test LMB Rotation around CarryPivot
	var initial_basis: Basis = suitcase.transform.basis
	assert(initial_basis.is_equal_approx(Basis.IDENTITY), "Initial basis must be identity")

	# Simulate dragging mouse right by 100 pixels
	interaction.rotate_held_item(Vector2(100.0, 0.0))
	assert(not suitcase.transform.basis.is_equal_approx(initial_basis), "Suitcase must have rotated after mouse drag")
	var pivot_in_anchor: Vector3 = suitcase.transform * pivot_offset
	assert(pivot_in_anchor.is_equal_approx(Vector3.ZERO), "CarryPivot must stay centered at carry anchor during yaw rotation")

	# Check direction: front (-Z) should have turned right (+X)
	var front: Vector3 = suitcase.transform.basis * Vector3(0, 0, -1)
	assert(front.x > 0.0, "Suitcase front must turn right when dragging right")
	print("PASS 2: LMB 3D rotation works with correct yaw direction and stays centered on CarryPivot")

	# Simulate dragging mouse up by 100 pixels
	interaction.rotate_held_item(Vector2(0.0, -100.0))
	var tilted_front: Vector3 = suitcase.transform.basis * Vector3(0, 0, -1)
	assert(tilted_front.y > 0.0, "Suitcase front must tilt up when dragging up")
	assert((suitcase.transform * pivot_offset).is_equal_approx(Vector3.ZERO), "CarryPivot must stay centered at carry anchor during pitch rotation")
	print("PASS 3: LMB 3D rotation works with correct pitch direction and stays centered on CarryPivot")

	# Test all luggage types have their proper CarryPivot defined
	for kind: String in ["spinner_suitcase", "duck_bag", "leather_trunk", "metal_case", "travel_duffel"]:
		for variant: String in [kind, kind + "_pile"]:
			var scene: PackedScene = load("res://scenes/items/" + variant + ".tscn")
			assert(scene != null, "Scene %s must exist" % variant)
			var item: RigidBody3D = scene.instantiate() as RigidBody3D
			assert(item.has_method("get_carry_pivot_offset"), "%s must provide get_carry_pivot_offset" % variant)
			var offset: Vector3 = item.get_carry_pivot_offset()
			assert(offset.y > 0.05, "%s pivot must be inside the body, not on the floor (y > 0.05)" % variant)
			var pivot_marker: Marker3D = item.get_node_or_null("%CarryPivot")
			assert(pivot_marker != null, "%s must have %%CarryPivot Marker3D node" % variant)
			assert(pivot_marker.position.is_equal_approx(offset), "%s CarryPivot must match offset" % variant)
			item.queue_free()
	print("PASS 3b: All 10 baggage scenes define distinct CarryPivot nodes centered inside their bodies")

	# 3. Test Mouse Wheel Zoom
	interaction._update_carry_position()
	var rest_anchor_pos: Vector3 = carry_anchor.position
	print("  Rest carry position: ", rest_anchor_pos)
	assert(is_zero_approx(rest_anchor_pos.x), "Rest carry position must be centered in view (x = 0)")
	assert(rest_anchor_pos.z < -0.8, "Rest carry should be far (~ -0.85)")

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
	assert(is_zero_approx(carry_anchor.position.x), "Zoomed-in carry must remain strictly centered in view (x = 0)")
	print("PASS 4: Mouse wheel smoothly brings bag closer along the center line")

	# Zoom out back to rest position
	interaction.zoom_carry(-1.0)
	interaction.zoom_carry(-1.0)
	interaction.zoom_carry(-1.0)
	for step: int in range(20):
		interaction._physics_process(0.016)
	print("  Zoomed-out carry position: ", carry_anchor.position)
	assert(is_equal_approx(carry_anchor.position.z, rest_anchor_pos.z), "Zoomed-out position should return to rest anchor")
	assert(is_zero_approx(carry_anchor.position.x), "Zoomed-out position must remain strictly centered in view (x = 0)")
	print("PASS 5: Mouse wheel zooms back out to standard resting position in center of view")

	# Extra zoom out (pushing baggage further away)
	interaction.zoom_carry(-1.0)
	interaction.zoom_carry(-1.0)
	interaction.zoom_carry(-1.0)
	for step: int in range(20):
		interaction._physics_process(0.016)
	print("  Further zoomed-out carry position: ", carry_anchor.position)
	assert(carry_anchor.position.z < rest_anchor_pos.z, "Extra zoom out must push baggage further away (more negative Z)")
	assert(is_zero_approx(carry_anchor.position.x), "Extra zoom out must remain strictly centered in view (x = 0)")
	print("PASS 6: Extra zoom out pushes baggage further away along center view without drifting sideways")

	# 4. Test Middle Click Reset
	interaction.rotate_held_item(Vector2(50.0, 50.0))
	interaction.reset_carry_inspection()
	assert(interaction.carry_zoom_target == 0.0, "Middle click reset should zero zoom target")
	for step: int in range(20):
		interaction._physics_process(0.016)
	assert(is_equal_approx(carry_anchor.position.z, rest_anchor_pos.z), "Reset should return to standard hip carry position")
	print("PASS 7: Middle-click inspection reset zeroes target zoom and restores resting pose")

	# 4b. Test LMB Double-Click Reset
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	interaction.rotate_held_item(Vector2(50.0, 50.0))
	interaction.zoom_carry(1.0)
	assert(not suitcase.transform.basis.is_equal_approx(Basis.IDENTITY), "Suitcase must be rotated before double-click")
	assert(interaction.carry_zoom_target > 0.0, "Carry zoom must be active before double-click")

	var click1: InputEventMouseButton = InputEventMouseButton.new()
	click1.button_index = MOUSE_BUTTON_LEFT
	click1.pressed = true
	player._unhandled_input(click1)
	var release1: InputEventMouseButton = InputEventMouseButton.new()
	release1.button_index = MOUSE_BUTTON_LEFT
	release1.pressed = false
	player._unhandled_input(release1)

	var click2: InputEventMouseButton = InputEventMouseButton.new()
	click2.button_index = MOUSE_BUTTON_LEFT
	click2.pressed = true
	click2.double_click = true
	player._unhandled_input(click2)

	assert(interaction.carry_zoom_target == 0.0, "Double-click reset should zero zoom target")
	for step: int in range(20):
		interaction._physics_process(0.016)
	assert(is_equal_approx(carry_anchor.position.z, rest_anchor_pos.z), "Double-click should return zoom to standard hip carry position")
	print("PASS 7b: Double-click reset zeroes target zoom and restores resting pose")

	# Also test rapid click without engine double_click flag
	interaction.rotate_held_item(Vector2(40.0, -40.0))
	interaction.zoom_carry(1.0)
	var fast_click1: InputEventMouseButton = InputEventMouseButton.new()
	fast_click1.button_index = MOUSE_BUTTON_LEFT
	fast_click1.pressed = true
	player._unhandled_input(fast_click1)
	var fast_release1: InputEventMouseButton = InputEventMouseButton.new()
	fast_release1.button_index = MOUSE_BUTTON_LEFT
	fast_release1.pressed = false
	player._unhandled_input(fast_release1)
	var fast_click2: InputEventMouseButton = InputEventMouseButton.new()
	fast_click2.button_index = MOUSE_BUTTON_LEFT
	fast_click2.pressed = true
	fast_click2.double_click = false
	player._unhandled_input(fast_click2)
	assert(interaction.carry_zoom_target == 0.0, "Rapid double-click without engine flag should also reset")
	for step: int in range(20):
		interaction._physics_process(0.016)
	assert(is_equal_approx(carry_anchor.position.z, rest_anchor_pos.z), "Rapid double-click should return zoom to standard hip carry position")
	print("PASS 7c: Rapid double-click without engine flag also zeroes target zoom and restores resting pose")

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

	# 6. Test Rotational Inertia (Spin Fling upon LMB release)
	player.set("_inspection_item", null)
	interaction.held_item = suitcase
	interaction.reset_carry_inspection()
	for step: int in range(25):
		interaction._physics_process(0.016)
	
	interaction.rotate_held_item(Vector2(60.0, 0.0))
	var basis_at_release: Basis = suitcase.transform.basis
	interaction.end_drag_held_item()
	# Step physics a few frames: angular momentum must continue rotating
	for step: int in range(5):
		interaction._physics_process(0.016)
	assert(not suitcase.transform.basis.is_equal_approx(basis_at_release), "Suitcase must continue spinning with inertia after releasing drag")
	# Step physics until angular momentum decays to rest
	for step: int in range(50):
		interaction._physics_process(0.016)
	assert(interaction.get("_carry_rot_velocity") == Vector2.ZERO, "Carry rotation velocity must decay to zero")
	print("PASS 9: Rotational momentum smoothly spins the item upon LMB release and decays to rest")

	# 7. Test Presentation Tilt
	interaction.zoom_carry(1.0)
	interaction.zoom_carry(1.0)
	interaction.zoom_carry(1.0)
	for step: int in range(20):
		interaction._physics_process(0.016)
	assert(carry_anchor.rotation.x > deg_to_rad(4.0), "CarryAnchor must tilt up toward camera when zoomed in")
	interaction.reset_carry_inspection()
	for step: int in range(20):
		interaction._physics_process(0.016)
	assert(is_zero_approx(carry_anchor.rotation.x), "CarryAnchor pitch must return to zero after reset")
	print("PASS 10: Luggage naturally tilts top face up toward the camera when inspected close-up")

	# 8. Test Camera Turn Sway
	interaction.apply_camera_sway(Vector2(40.0, 0.0))
	assert(interaction.get("_sway_offset").x < 0.0, "Turning right must cause negative X inertia lag sway on held item")
	for step: int in range(30):
		interaction._physics_process(0.016)
	assert(interaction.get("_sway_offset") == Vector2.ZERO, "Sway offset must decay back to zero when camera stops")
	print("PASS 11: Camera turn produces subtle inertia lag sway that smoothly returns to center")

	# 9. Test Walking Bobbing
	player.velocity = Vector3(3.0, 0.0, 0.0)
	for step: int in range(15):
		interaction._physics_process(0.016)
	player.velocity = Vector3.ZERO
	for step: int in range(30):
		interaction._physics_process(0.016)
	assert(interaction.get("_bob_offset") == Vector3.ZERO, "Bob offset must decay to zero when player stops")
	print("PASS 12: Walking bobbing settles back to zero when stopping")

	# Cleanup
	player.queue_free()
	suitcase.queue_free()

	print("\n==================================================")
	print("ALL CARRY INSPECTION TESTS PASSED!")
	print("==================================================")
	quit(0)
