class_name TestArchiveLift
extends Node3D

## Automated Verification Suite & Visual QA for Archive Lift System.
## Adheres strictly to AGENTS.md rule 6 (all tests in _DevTest/, res:// real asset references).

const METAL_CASE_SCENE: String = "res://scenes/items/metal_case.tscn"
const HANGAR_SCENE: String = "res://scenes/world/hangar.tscn"
const PLAYER_SCENE: PackedScene = preload("res://scenes/player/player.tscn")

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

	# Step 2: Red Button Interactivity & Protocol
	print("\n--- [Step 2] Verifying Red Button Interactivity Interface ---")
	_check(red_button.is_in_group("door"), "RedButton is in group 'door'")
	
	var door_leaf: Node = red_button.find_child("ButtonCollider", true, false)
	_check(door_leaf != null and door_leaf.is_in_group("door_leaf"), "RedButton contains child collider in group 'door_leaf'")
	_check(red_button.get_door_name() == "Кнопка спуска архива", "get_door_name() returns 'Кнопка спуска архива'")
	_check(red_button.get_door_prompt() == "E  ·  Запустить", "get_door_prompt() in idle state returns 'E  ·  Запустить'")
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
	_check(red_button.get_door_prompt() == "Архив в движении", "get_door_prompt() changed to 'Архив в движении'")
	_check(lift_system.is_active, "ArchiveLiftSystem activated")

	# Step 5: Verify Hatch Opening
	print("\n--- [Step 5] Verifying Hatch Opens Smoothly ---")
	var hatch_wait_frames: int = 0
	while not lift_system.hatch.is_hatch_open() and hatch_wait_frames < 120:
		await get_tree().process_frame
		hatch_wait_frames += 1
	_check(lift_system.hatch.is_hatch_open(), "ArchiveHatch entered open state")
	
	await lift_system.hatch.opened
	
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
	
	# Monitor cage descent down to -4.5m
	var descent_timeout: int = 350
	while cage.position.y > -4.4 and descent_timeout > 0:
		await get_tree().physics_frame
		descent_timeout -= 1
		if cage.position.y < prev_cage_y - 0.2:
			descent_observed = true
		if is_instance_valid(_spawned_luggage) and _spawned_luggage.global_position.y < -1.0:
			luggage_carried = true
	
	_check(descent_observed, "Cage descended smoothly into shaft")
	_check(luggage_carried, "Luggage was carried down into shaft with cage")
	_check(absf(cage.position.y - (-4.5)) < 0.1, "Cage reached shaft bottom (Y=%.2f approx -4.5)" % cage.position.y)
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
	
	# Wait 2 frames for queue_free()
	for i in range(5):
		await get_tree().process_frame
	
	var luggage_cleared: bool = (not is_instance_valid(_spawned_luggage)) or _spawned_luggage.is_queued_for_deletion()
	_check(luggage_cleared, "Luggage was removed/cleared from the world at shaft bottom")
	_check(not is_instance_valid(_second_luggage), "The second case was also cleared")
	_check(is_instance_valid(_outside_luggage), "Luggage outside the cage stays in the hangar")

	# Step 8: Verify Cage Ascent & Flush Return to Floor Y=0
	print("\n--- [Step 8] Verifying Cage Ascent & Flush Floor Alignment ---")
	var ascent_timeout: int = 440
	while lift_system.is_active and ascent_timeout > 0:
		await get_tree().physics_frame
		ascent_timeout -= 1
	
	_check(not lift_system.is_active, "Lift cycle completed and system returned to idle")
	_check(is_zero_approx(cage.position.y) or absf(cage.position.y) < 0.01,
			"Cage returned to Y=0 exactly flush with floor (Y=%.4f)" % cage.position.y)
	_check(not red_button.is_busy, "RedButton reset to idle state")
	_check(red_button.get_door_prompt() == "E  ·  Запустить", "RedButton prompt restored to 'E  ·  Запустить'")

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

	# Step 10: Verify Real Hangar Scene Integration
	print("\n--- [Step 10] Verifying Integration in scenes/world/hangar.tscn ---")
	var hangar_packed: PackedScene = load(HANGAR_SCENE) as PackedScene
	_check(hangar_packed != null, "hangar.tscn scene loaded successfully")
	if hangar_packed != null:
		var hangar_instance: Node3D = hangar_packed.instantiate() as Node3D
		_check(hangar_instance != null, "hangar.tscn instantiated successfully")
		if hangar_instance != null:
			var hangar_lift: Node = hangar_instance.get_node_or_null("Equipment/ArchiveLiftSystem")
			var hangar_button: Node = hangar_instance.get_node_or_null("Equipment/RedButton")
			_check(hangar_lift != null, "Equipment/ArchiveLiftSystem exists in hangar.tscn")
			_check(hangar_button != null, "Equipment/RedButton exists in hangar.tscn")
			if hangar_lift != null and hangar_button != null:
				var trigger_ref: Node = hangar_lift.get("trigger_button")
				_check(trigger_ref == hangar_button, "trigger_button in hangar.tscn is wired to Equipment/RedButton")
				await _verify_player_interaction(hangar_instance, hangar_lift as ArchiveLiftSystem, hangar_button as RedButton)
			await get_tree().process_frame
			hangar_instance.free()

	# Cleanup test drop body
	if is_instance_valid(_test_drop_body):
		_test_drop_body.queue_free()
	await get_tree().process_frame
	_finish_test()


## Probes the hatch itself from below the floor so the cage deck cannot mask it.
func _collider_through_hatch() -> Node:
	var from: Vector3 = lift_system.to_global(Vector3(0.35, -0.25, 0))
	var to: Vector3 = lift_system.to_global(Vector3(0.35, -0.005, 0))
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to, 1)
	return get_world_3d().direct_space_state.intersect_ray(query).get("collider") as Node


## Exercises the actual E action and the first-person interaction ray in the hangar.
func _verify_player_interaction(hangar: Node3D, lift: ArchiveLiftSystem, button: RedButton) -> void:
	# Keep the isolated test floor away from the hangar's shaft.
	hangar.position.x = 32.0
	add_child(hangar)
	var player: CharacterBody3D = PLAYER_SCENE.instantiate() as CharacterBody3D
	hangar.add_child(player)
	var camera: Camera3D = player.get_node("%Camera3D") as Camera3D
	var interaction: RayCast3D = player.get_node("%Interaction") as RayCast3D
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		camera.make_current()
		player.position = Vector3(0.55, 0.01, -2.2)
		camera.look_at(hangar.to_global(Vector3(-2.4, 0.5, -4.7)))
		await _capture_screenshot("archive_lift_hangar_hatch_closed.png")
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
	player._unhandled_input(use)
	_check(interaction.held_item == null, "A player can place luggage through the open cage entrance")
	for frame: int in range(8):
		await get_tree().physics_frame
	_check(lift.luggage_detector.get_overlapping_bodies().has(luggage), "Luggage placed with E registers inside the cage")
	player.position = Vector3(-0.62, 0.01, -3.3)
	await get_tree().physics_frame
	camera.look_at(button.to_global(Vector3(0, 0, -0.085)))
	interaction.force_raycast_update()
	var hit: Node = interaction.get_collider() as Node
	_check(hit != null and button.is_ancestor_of(hit), "Cage-side archive control is reachable by the real player ray")
	_check(_can_see_hatch_leaf(camera, lift.hatch, -0.55) and _can_see_hatch_leaf(camera, lift.hatch, 0.55),
			"Both hatch leaves are exposed in the aisle from the button position")
	await _capture_screenshot("archive_lift_hangar_button.png")
	player._unhandled_input(use)
	_check(lift.is_active and button.is_busy, "E starts the lift from the real player controller")
	if lift.is_active:
		await get_tree().create_timer(1.65, false, true).timeout
		var left_leaf: Node3D = lift.hatch.find_child("DoorLeft", true, false) as Node3D
		_check(left_leaf != null and left_leaf.position.x < -0.25 and left_leaf.position.x > -1.05
				and is_zero_approx(lift.archive_cage.position.y),
				"The leaves are visibly partway open before the cage descends")
		if DisplayServer.get_name() != "headless":
			player.position = Vector3(0.55, 0.01, -2.2)
			camera.look_at(hangar.to_global(Vector3(-2.4, 0.5, -4.7)))
			await _capture_screenshot("archive_lift_hangar_hatch_opening.png")
		var hatch_motion: StringName = await lift.hatch.animation_player.animation_started
		await get_tree().create_timer(1.0, false, true).timeout
		_check(hatch_motion == &"close" and left_leaf != null and left_leaf.position.x < -0.25
				and left_leaf.position.x > -1.05 and is_zero_approx(lift.archive_cage.position.y),
				"The hatch slides closed after the cage returns to loading height")
		await lift.cycle_completed
		_check(not is_instance_valid(luggage), "The hangar cycle archives luggage loaded by the player")
		player.position = Vector3(-0.62, 0.01, -3.3)
		await get_tree().physics_frame
		camera.look_at(button.to_global(Vector3(0, 0, -0.085)))
		player._unhandled_input(use)
		_check(lift.is_active, "The player can start another cycle after the lift resets")
		if lift.is_active:
			await lift.cycle_completed
	if test_camera != null:
		test_camera.make_current()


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
	if "--hangar-capture" in OS.get_cmdline_user_args() and not filename.begins_with("archive_lift_hangar_"):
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
