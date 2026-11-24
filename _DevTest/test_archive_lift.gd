class_name TestArchiveLift
extends Node3D

## Automated Verification Suite & Visual QA for Archive Lift System.
## Adheres strictly to AGENTS.md rule 6 (all tests in _DevTest/, res:// real asset references).

const METAL_CASE_SCENE: String = "res://scenes/items/metal_case.tscn"
const DUFFEL_SCENE: PackedScene = preload("res://scenes/items/travel_duffel.tscn")

@export var lift_system: ArchiveLiftSystem
@export var red_button: RedButton
@export var test_camera: Camera3D

var _failures: int = 0
var _pass_count: int = 0
var _luggage_archived_event: bool = false
var _luggage_archived_count: int = 0
var _spawned_luggage: RigidBody3D = null
var _second_luggage: RigidBody3D = null
var _outside_luggage: RigidBody3D = null
var _test_drop_body: RigidBody3D = null
var _saved_screenshots: Array[String] = []


func _ready() -> void:
	print("====================================================")
	print("--- STARTING ARCHIVE LIFT SYSTEM QA & VERIFICATION ---")
	print("====================================================")
	
	if test_camera != null:
		test_camera.make_current()
		test_camera.look_at(Vector3(-0.4, 0.3, -0.4), Vector3.UP)
	
	# Run verification asynchronously
	_run_verification.call_deferred()


func _check(condition: bool, test_name: String) -> void:
	if condition:
		_pass_count += 1
		print("[PASS] ", test_name)
	else:
		_failures += 1
		printerr("[FAIL] ", test_name)
		push_error("TEST FAILURE: " + test_name)


func _run_verification() -> void:
	# Step 1: Initial Scene & Component Setup
	print("\n--- [Step 1] Verifying System Setup & Node Hierarchy ---")
	_check(lift_system != null, "ArchiveLiftSystem instance is present")
	_check(red_button != null, "RedButton instance is present")
	if lift_system == null or red_button == null:
		_finish_test()
		return
	
	_check(lift_system.hatch != null, "ArchiveHatch is linked to lift system")
	_check(lift_system.archive_cage != null, "ArchiveCage is present in lift system")
	_check(lift_system.animation_player != null, "AnimationPlayer is present in lift system")
	_check(lift_system.luggage_detector != null, "LuggageDetector Area3D is present in cage")
	_check(lift_system.trigger_button == red_button, "RedButton is wired as trigger_button on lift system")
	_check(_wire_ropes_connected(lift_system), "Both wire ropes run from their drum exits into the spreader sockets at rest")

	var motor_stream: AudioStreamWAV = lift_system.motor_audio.stream as AudioStreamWAV
	_check(motor_stream != null and motor_stream.loop_mode != AudioStreamWAV.LOOP_DISABLED,
			"The winch motor is wired to the looping crane take")
	_check(motor_stream != null and absf(motor_stream.get_length() - 4.7) < 0.3,
			"The motor loop is cut from the provided chain-motor recording")

	# Step 2: Red Button Interactivity & Protocol
	print("\n--- [Step 2] Verifying Red Button Interactivity Interface ---")
	_check(red_button.is_in_group("door"), "RedButton is in group 'door'")
	
	var door_leaf: Node = red_button.find_child("ButtonCollider", true, false)
	_check(door_leaf != null and door_leaf.is_in_group("door_leaf"), "RedButton contains child collider in group 'door_leaf'")
	_check(red_button.get_door_name() == "Archive Lift Button", "get_door_name() returns 'Archive Lift Button'")
	_check(red_button.get_door_prompt() == "E  ·  Start Lift", "get_door_prompt() in idle state returns 'E  ·  Start Lift'")
	_check(not red_button.is_busy, "RedButton is not busy at startup")
	_check(not lift_system.is_active, "ArchiveLiftSystem is not active at startup")
	_check(not lift_system.hatch.is_hatch_open(), "ArchiveHatch is initially closed")
	
	# Settle initial frame and capture initial idle screenshot
	for i in range(10):
		await get_tree().process_frame
	await _capture_screenshot("archive_lift_01_idle_button.png")

	# Step 3: Spawn Luggage inside Cage
	print("\n--- [Step 3] Spawning Luggage in Archive Cage ---")
	var luggage_packed: PackedScene = load(METAL_CASE_SCENE) as PackedScene
	_check(luggage_packed != null, "Loaded metal_case.tscn successfully")
	if luggage_packed != null:
		_spawned_luggage = luggage_packed.instantiate() as RigidBody3D
		add_child(_spawned_luggage)
		# Place luggage slightly above cage floor
		_spawned_luggage.global_position = lift_system.archive_cage.global_position + Vector3(0.0, 0.4, 0.0)
		_second_luggage = luggage_packed.instantiate() as RigidBody3D
		add_child(_second_luggage)
		_second_luggage.position = Vector3(0.77, 0.4, 0.0)
		_outside_luggage = luggage_packed.instantiate() as RigidBody3D
		add_child(_outside_luggage)
		_outside_luggage.position = Vector3(2.45, 0.4, 0.0)
		
		# Settle luggage with physics simulation
		for i in range(30):
			await get_tree().physics_frame
		
		var cage_y: float = lift_system.archive_cage.global_position.y
		var lug_y: float = _spawned_luggage.global_position.y
		_check(lug_y > cage_y and lug_y < cage_y + 0.6, "Luggage settled properly on cage floor (Y=%.2f)" % lug_y)
		
		# Verify LuggageDetector detects the luggage
		var overlapping: Array[Node3D] = lift_system.luggage_detector.get_overlapping_bodies()
		_check(overlapping.has(_spawned_luggage), "LuggageDetector Area3D detected the luggage inside cage")
		
		await _capture_screenshot("archive_lift_02_luggage_in_cage.png")

	# Step 4: Interact with Red Button and Trigger Lift Sequence
	print("\n--- [Step 4] Interacting with Red Button to Start Lift Cycle ---")
	lift_system.luggage_archived.connect(_on_luggage_archived)
	
	# Player interacts via toggle_door() / interact()
	red_button.toggle_door()
	
	# Verify button responds immediately
	_check(red_button.is_busy, "RedButton state changed to busy")
	_check(red_button.get_door_prompt() == "Archive in motion", "get_door_prompt() changed to 'Archive in motion'")
	_check(lift_system.is_active, "ArchiveLiftSystem activated")
	_check(not lift_system.motor_audio.playing, "The winch motor stays silent while the hatch opens")

	# Step 5: Verify Hatch Opening
	print("\n--- [Step 5] Verifying Hatch Opens Smoothly ---")
	var hatch_wait_frames: int = 0
	while not lift_system.hatch.is_hatch_open() and hatch_wait_frames < 120:
		await get_tree().process_frame
		hatch_wait_frames += 1
	_check(lift_system.hatch.is_hatch_open(), "ArchiveHatch entered open state")
	
	var hatch_slide: AudioStreamPlayer3D = lift_system.hatch.slide_audio
	var hatch_slide_stream: AudioStreamWAV = hatch_slide.stream as AudioStreamWAV
	_check(hatch_slide.playing, "The hatch slide sound starts with the opening leaves")
	_check(hatch_slide_stream != null and absf(hatch_slide_stream.get_length() - 2.25) < 0.1,
			"The hatch slide matches the 2.25 s leaf animation")
	
	await lift_system.hatch.opened
	_check(not hatch_slide.playing, "The hatch slide stops when the leaves settle")
	
	var door_left: Node3D = lift_system.hatch.find_child("DoorLeft", true, false) as Node3D
	var door_right: Node3D = lift_system.hatch.find_child("DoorRight", true, false) as Node3D
	if door_left != null and door_right != null:
		_check(door_left.position.x < -0.8, "DoorLeft slid open (X=%.2f < -0.8)" % door_left.position.x)
		_check(door_right.position.x > 0.8, "DoorRight slid open (X=%.2f > 0.8)" % door_right.position.x)
		_check(door_left.position.y < -0.015 and door_right.position.y < -0.015,
				"Both sliding leaves retract below the surrounding concrete")
	
	await _capture_screenshot("archive_lift_03_hatch_opened_descending.png")

	# Step 6: Verify Cage Descent with Luggage
	print("\n--- [Step 6] Verifying Cage Descends into Shaft with Luggage ---")
	var cage: AnimatableBody3D = lift_system.archive_cage
	var prev_cage_y: float = cage.position.y
	var descent_observed: bool = false
	var luggage_carried: bool = false
	
	# Measure the descent while the actual physics platform carries the load.
	var descent_timeout: int = 410
	var entry_step: float = 0.0
	var travel_step: float = 0.0
	var landing_step: float = 0.0
	var motor_started: bool = false
	while cage.position.y > -8.1 and descent_timeout > 0 and not _luggage_archived_event:
		await get_tree().physics_frame
		descent_timeout -= 1
		if lift_system.motor_audio.playing:
			motor_started = true
		var step: float = prev_cage_y - cage.position.y
		prev_cage_y = cage.position.y
		if step > 0.001:
			descent_observed = true
		if cage.position.y >= -0.2:
			entry_step = maxf(entry_step, step)
		if cage.position.y < -3.7 and cage.position.y > -4.3:
			travel_step = maxf(travel_step, step)
		if cage.position.y < -7.95:
			landing_step = maxf(landing_step, step)
		if is_instance_valid(_spawned_luggage) and _spawned_luggage.global_position.y < -1.0:
			luggage_carried = true
	
	_check(descent_observed, "Cage descended smoothly into shaft")
	_check(motor_started, "The winch motor runs while the cage descends")
	_check(luggage_carried, "Luggage was carried down into shaft with cage")
	_check(cage.position.y <= -8.1, "Cage descends more than eight meters (Y=%.2f)" % cage.position.y)
	_check(_wire_ropes_connected(lift_system), "Both wire ropes still reach their spreader sockets near the bottom")
	_check(entry_step > 0.0 and travel_step > 2.0 * entry_step,
			"The cage leaves the loading level slowly and runs faster mid-shaft")
	_check(landing_step > 0.0 and travel_step > 2.0 * landing_step,
			"The cage slows down before coming to rest at the bottom")
	_check(_collider_through_hatch() == null, "Open hatch leaves clear the shaft")
	
	await _capture_screenshot("archive_lift_04_bottom_archived.png")

	# Step 7: Verify Luggage Archiving / Removal at Bottom
	print("\n--- [Step 7] Verifying Luggage Cleared at Shaft Bottom ---")
	var archive_wait: int = 150
	while not _luggage_archived_event and archive_wait > 0:
		await get_tree().process_frame
		archive_wait -= 1
	
	_check(_luggage_archived_event, "luggage_archived signal emitted by lift system")
	_check(_luggage_archived_count == 2, "The lift archives both cases from inside the cage")
	_check(not lift_system.motor_audio.playing, "The winch motor stops when the cage reaches the shaft bottom")
	
	# Wait 2 frames for queue_free()
	for i in range(5):
		await get_tree().process_frame
	
	var luggage_cleared: bool = (not is_instance_valid(_spawned_luggage)) or _spawned_luggage.is_queued_for_deletion()
	_check(luggage_cleared, "Luggage was removed/cleared from the world at shaft bottom")
	_check(not is_instance_valid(_second_luggage), "The second case was also cleared")
	_check(is_instance_valid(_outside_luggage), "Luggage outside the cage stays in the hangar")

	# Step 8: Verify Cage Ascent & Flush Return to Floor Y=0
	print("\n--- [Step 8] Verifying Cage Ascent & Flush Floor Alignment ---")
	var ascent_timeout: int = 650
	var ascent_motor_started: bool = false
	while lift_system.is_active and ascent_timeout > 0:
		await get_tree().physics_frame
		ascent_timeout -= 1
		if lift_system.motor_audio.playing:
			ascent_motor_started = true
	
	_check(not lift_system.is_active, "Lift cycle completed and system returned to idle")
	_check(ascent_motor_started, "The winch motor runs again while the cage climbs")
	_check(not lift_system.motor_audio.playing, "The winch motor is off after the cage returns")
	_check(is_zero_approx(cage.position.y) or absf(cage.position.y) < 0.01,
			"Cage returned to Y=0 exactly flush with floor (Y=%.4f)" % cage.position.y)
	_check(not red_button.is_busy, "RedButton reset to idle state")
	_check(red_button.get_door_prompt() == "E  ·  Start Lift", "RedButton prompt restored to 'E  ·  Start Lift'")

	# Step 9: Verify Hatch Closes and Door Collision Holds
	print("\n--- [Step 9] Verifying Hatch Closes & Door Collision Holds ---")
	# Allow hatch close animation to finalize
	for i in range(30):
		await get_tree().process_frame
	
	_check(not lift_system.hatch.is_hatch_open(), "ArchiveHatch entered closed state")
	var hatch_collider: Node = _collider_through_hatch()
	_check(hatch_collider != null and lift_system.hatch.is_ancestor_of(hatch_collider), "Closed hatch leaves physically seal the opening below the cage")
	
	# Dynamic drop test on closed hatch leaves
	_test_drop_body = RigidBody3D.new()
	var drop_col: CollisionShape3D = CollisionShape3D.new()
	var box_shape: BoxShape3D = BoxShape3D.new()
	box_shape.size = Vector3(0.5, 0.3, 0.4)
	drop_col.shape = box_shape
	_test_drop_body.add_child(drop_col)
	add_child(_test_drop_body)
	_test_drop_body.global_position = lift_system.global_position + Vector3(0.0, 1.0, 0.0)
	
	# Run physics for 35 frames to let it drop onto the closed hatch
	for i in range(35):
		await get_tree().physics_frame
	
	var drop_final_y: float = _test_drop_body.global_position.y - lift_system.global_position.y
	_check(drop_final_y > 0.05, "Closed hatch collision holds: test body landed at Y=%.3f (>0.05) and did not fall through" % drop_final_y)
	
	await _capture_screenshot("archive_lift_05_flush_and_closed_collision.png")

	# Replace the isolated setup with the exact scene launched by F5.
	for child: Node in get_children():
		child.queue_free()
	await get_tree().process_frame
	await _verify_main_scene()
	_finish_test()


## Checks the exported rope mesh endpoints against the fixed and moving hardware.
func _wire_ropes_connected(lift: ArchiveLiftSystem) -> bool:
	for side: String in ["Left", "Right"]:
		var rope: MeshInstance3D = lift.find_child("WireRope" + side, true, false) as MeshInstance3D
		var exit: Node3D = lift.find_child("DrumExit" + side, true, false) as Node3D
		var socket: Node3D = lift.find_child("SpreaderSocket" + side, true, false) as Node3D
		if rope == null or exit == null or socket == null:
			return false
		var bounds: AABB = rope.get_aabb()
		var center: Vector3 = bounds.get_center()
		var top: Vector3 = rope.to_global(Vector3(center.x, bounds.end.y, center.z))
		var bottom: Vector3 = rope.to_global(Vector3(center.x, bounds.position.y, center.z))
		if top.distance_to(exit.global_position) > 0.015 or bottom.distance_to(socket.global_position) > 0.015:
			return false
	return true


## Probes the hatch itself from below the floor so the cage deck cannot mask it.
func _collider_through_hatch() -> Node:
	var from: Vector3 = lift_system.to_global(Vector3(0.35, -0.25, 0))
	var to: Vector3 = lift_system.to_global(Vector3(0.35, -0.005, 0))
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to, 1)
	return get_world_3d().direct_space_state.intersect_ray(query).get("collider") as Node


## Exercises the lift with the real player, outdoor ground and rendering setup.
func _verify_main_scene() -> void:
	var main_path: String = ProjectSettings.get_setting("application/run/main_scene")
	print("\n--- [Step 10] Verifying the F5 startup scene: %s ---" % main_path)
	var startup: PackedScene = load(main_path) as PackedScene
	_check(startup != null, "The configured startup scene loads")
	var gameplay: PackedScene = load("res://scenes/world/main.tscn") as PackedScene
	_check(gameplay != null, "The shift scene loads")
	if startup == null or gameplay == null:
		return
	var main: Node3D = gameplay.instantiate() as Node3D
	add_child(main)
	var hangar: Node3D = main.get_node("Hangar") as Node3D
	var player: CharacterBody3D = main.get_node("%Player") as CharacterBody3D
	var lift: ArchiveLiftSystem = hangar.get_node("Equipment/ArchiveLiftSystem") as ArchiveLiftSystem
	var button: RedButton = hangar.get_node("Equipment/RedButton") as RedButton
	_check(lift.trigger_button == button, "The button is wired in the shift scene")
	var camera: Camera3D = player.get_node("%Camera3D") as Camera3D
	var interaction: RayCast3D = player.get_node("%Interaction") as RayCast3D
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		camera.make_current()
		var normal_fov: float = camera.fov
		camera.fov = 52.0
		player.position = Vector3(-1.85, 0.01, -2.92)
		camera.look_at(hangar.to_global(Vector3(-2.5, 3.74, -4.75)))
		await _capture_screenshot("archive_lift_main_winch_closeup.png")
		camera.fov = normal_fov
		player.position = Vector3(0.55, 0.01, -2.2)
		camera.look_at(hangar.to_global(Vector3(-2.0, 1.95, -4.7)))
		await _capture_screenshot("archive_lift_main_winch_overview.png")
	var use: InputEventAction = InputEventAction.new()
	use.action = &"interact"
	use.pressed = true
	var luggage: RigidBody3D = (load(METAL_CASE_SCENE) as PackedScene).instantiate() as RigidBody3D
	hangar.add_child(luggage)
	player.position = Vector3(-2.2, 0.01, -2.65)
	luggage.position = Vector3(-1.45, 0.12, -2.8)
	await get_tree().physics_frame
	interaction.pick_up_direct(luggage)
	camera.look_at(lift.archive_cage.to_global(Vector3(-0.28, 0.12, -0.32)))
	get_viewport().push_input(use)
	_check(interaction.held_item == null, "A player can place luggage through the open cage entrance")
	for frame: int in range(8):
		await get_tree().physics_frame
	_check(lift.luggage_detector.get_overlapping_bodies().has(luggage), "Luggage placed with E registers inside the cage")
	var duffel: RigidBody3D = DUFFEL_SCENE.instantiate() as RigidBody3D
	main.add_child(duffel)
	duffel.position = Vector3(-1.45, 0.12, -2.8)
	await get_tree().physics_frame
	interaction.pick_up_direct(duffel)
	camera.look_at(lift.archive_cage.to_global(Vector3(0.68, 0.12, -0.32)))
	get_viewport().push_input(use)
	for frame: int in range(8):
		await get_tree().physics_frame
	_check(interaction.held_item == null and lift.luggage_detector.get_overlapping_bodies().has(duffel),
			"A second piece of luggage can be loaded with E")
	player.position = Vector3(-0.62, 0.01, -3.3)
	await get_tree().physics_frame
	camera.look_at(button.to_global(Vector3(0, 0, -0.085)))
	interaction.force_raycast_update()
	var hit: Node = interaction.get_collider() as Node
	_check(hit != null and button.is_ancestor_of(hit), "Cage-side archive control is reachable by the real player ray")
	_check(_can_see_hatch_leaf(camera, lift.hatch, -0.55) and _can_see_hatch_leaf(camera, lift.hatch, 0.55),
			"Both hatch leaves are exposed in the aisle from the button position")
	get_viewport().push_input(use)
	_check(lift.is_active and button.is_busy, "E starts the lift from the real player controller")
	if lift.is_active:
		await get_tree().create_timer(1.65, false, true).timeout
		var left_leaf: Node3D = lift.hatch.find_child("DoorLeft", true, false) as Node3D
		_check(left_leaf != null and left_leaf.position.x < -0.25 and left_leaf.position.x > -1.05
				and is_zero_approx(lift.archive_cage.position.y),
				"The leaves are visibly partway open before the cage descends")
		await lift.hatch.opened
		if DisplayServer.get_name() != "headless":
			player.position = Vector3(-1.4, 0.01, -2.78)
			camera.look_at(hangar.to_global(Vector3(-2.45, -0.68, -4.55)))
		await get_tree().create_timer(1.86, false, true).timeout
		var shaft_ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
				lift.to_global(Vector3(0, 0.2, -1.25)), lift.to_global(Vector3(0, -0.65, -1.25)), 1)
		var obstruction: Node = get_world_3d().direct_space_state.intersect_ray(shaft_ray).get("collider") as Node
		_check(obstruction == null, "The open shaft is clear in the full scene (hit: %s)" % obstruction)
		_check(is_instance_valid(luggage) and lift.to_local(luggage.global_position).y < -1.0
				and is_instance_valid(duffel) and lift.to_local(duffel.global_position).y < -1.0,
				"Both loaded bags descend below the hangar floor before being archived")
		_check(_wire_ropes_connected(lift), "Both wire ropes remain connected while lowering luggage in the startup scene")
		var drums: Node3D = lift.find_child("Drums", true, false) as Node3D
		_check(drums != null and not drums.basis.is_equal_approx(Basis.IDENTITY), "The drums turn as the wire ropes pay out")
		await _capture_screenshot("archive_lift_main_winch_descent.png")
		var hatch_motion: StringName = await lift.hatch.animation_player.animation_started
		await get_tree().create_timer(1.0, false, true).timeout
		_check(hatch_motion == &"close" and left_leaf != null and left_leaf.position.x < -0.25
				and left_leaf.position.x > -1.05 and is_zero_approx(lift.archive_cage.position.y),
				"The hatch slides closed after the cage returns to loading height")
		await lift.cycle_completed
		_check(not is_instance_valid(luggage) and not is_instance_valid(duffel),
				"The cage returns after archiving both bags loaded by the player")
		player.position = Vector3(-0.62, 0.01, -3.3)
		await get_tree().physics_frame
		camera.look_at(button.to_global(Vector3(0, 0, -0.085)))
		get_viewport().push_input(use)
		_check(lift.is_active, "The player can start another cycle after the lift resets")
		if lift.is_active:
			await lift.cycle_completed
	await get_tree().process_frame
	main.queue_free()
	await get_tree().process_frame


## Checks the exposed section in front of the cage from standing eye height.
func _can_see_hatch_leaf(camera: Camera3D, hatch: ArchiveHatch, x: float) -> bool:
	var target: Vector3 = hatch.to_global(Vector3(x, -0.015, -1.27))
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(camera.global_position, target, 1)
	var hit: Node = get_world_3d().direct_space_state.intersect_ray(query).get("collider") as Node
	return hit != null and hatch.is_ancestor_of(hit) and hit is AnimatableBody3D


func _on_luggage_archived(count: int) -> void:
	_luggage_archived_event = true
	_luggage_archived_count += count
	print("[EVENT] luggage_archived signal received with count: ", count)


func _capture_screenshot(filename: String) -> void:
	if DisplayServer.get_name() == "headless":
		print("[SCREENSHOT] Headless mode: skipping visual pixel capture for: ", filename)
		return
	if "--hangar-capture" in OS.get_cmdline_user_args() and not filename.begins_with("archive_lift_main_"):
		return
	for i in range(3):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var vp: Viewport = get_viewport()
	if vp != null:
		var tex: ViewportTexture = vp.get_texture()
		if tex != null:
			var img: Image = tex.get_image()
			if img != null and not img.is_empty():
				var out_dir: String = ProjectSettings.globalize_path("res://_DevTest/screenshots")
				DirAccess.make_dir_recursive_absolute(out_dir)
				var full_path: String = out_dir + "/" + filename
				if img.save_png(full_path) == OK:
					_saved_screenshots.append("res://_DevTest/screenshots/" + filename)
					print("[SCREENSHOT] Saved: res://_DevTest/screenshots/%s" % filename)


func _finish_test() -> void:
	print("\n====================================================")
	print("--- ARCHIVE LIFT SYSTEM QA RESULTS ---")
	print("Passed checks: %d" % _pass_count)
	print("Failed checks: %d" % _failures)
	if _saved_screenshots.size() > 0:
		print("Captured screenshots:")
		for path: String in _saved_screenshots:
			print("  - ", path)
	print("RESULT: %s" % ("PASS" if _failures == 0 else "FAIL"))
	print("====================================================")
	
	if _failures == 0:
		get_tree().quit(0)
	else:
		get_tree().quit(1)
