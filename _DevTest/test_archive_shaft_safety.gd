class_name TestArchiveShaftSafety
extends SceneTree

## Automated Verification Suite for Archive Shaft Safety & Button Interlocking.
## Strict adherence to AGENTS.md rule 6 (all tests in _DevTest/, res:// real asset references).

var _failures: int = 0
var _pass_count: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, test_name: String) -> void:
	if condition:
		_pass_count += 1
		print("[PASS] ", test_name)
	else:
		_failures += 1
		printerr("[FAIL] ", test_name)


func _run() -> void:
	print("====================================================")
	print("--- ARCHIVE SHAFT SAFETY & INTERLOCK TEST ---")
	print("====================================================")
	
	var main_scene: PackedScene = load("res://scenes/world/main.tscn") as PackedScene
	_check(main_scene != null, "Main scene loaded")
	if main_scene == null:
		_finish()
		return
	
	var main: Node3D = main_scene.instantiate() as Node3D
	root.add_child(main)
	
	var hangar: Node3D = main.get_node("Hangar") as Node3D
	var player: CharacterBody3D = main.get_node("%Player") as CharacterBody3D
	var lift: ArchiveLiftSystem = hangar.get_node("Equipment/ArchiveLiftSystem") as ArchiveLiftSystem
	var button: RedButton = hangar.get_node("Equipment/RedButton") as RedButton
	
	_check(player != null, "Player found in scene")
	_check(lift != null, "ArchiveLiftSystem found in scene")
	_check(button != null, "RedButton found in scene")
	_check(lift.entrance_barrier != null, "EntranceBarrier present in lift system")
	
	# Initial State Verification
	print("\n--- [Phase 1] Initial Idle Safety State ---")
	_check(not lift.is_active, "Lift is initially inactive")
	_check(not button.is_busy, "Button is not busy")
	_check(not button.is_locked_by_cage, "Button is not locked initially")
	_check(button.get_door_prompt() == "E  ·  Start Lift", "Button prompt is 'E  ·  Start Lift'")
	
	var barrier_col: CollisionShape3D = lift.entrance_barrier.get_node("CollisionShape3D") as CollisionShape3D
	_check(barrier_col != null and barrier_col.disabled, "EntranceBarrier collision is disabled in idle (entrance open)")
	_check(lift.entrance_barrier.find_children("", "MeshInstance3D", false, false).is_empty(), "EntranceBarrier has ZERO visual meshes (pure collider only)")
	var enclosure: Node = lift.get_node_or_null("ShaftEnclosure")
	_check(enclosure != null and enclosure.find_children("", "MeshInstance3D", false, false).is_empty(), "ShaftEnclosure has ZERO visual meshes (pure colliders only)")
	var curb: Node = lift.get_node_or_null("RightShaftCurb")
	_check(curb != null and curb.find_children("", "MeshInstance3D", false, false).is_empty(), "RightShaftCurb has ZERO visual meshes (pure colliders only)")
	
	# Step 1: Player walks inside the cage
	print("\n--- [Phase 2] Player Enters Cage & Interlock Check ---")
	# Lift is at (-2.5, 0, -4.75) rotated 180 degrees. Cage center in world is (-2.5, 0, -4.75).
	player.global_position = lift.archive_cage.global_position + Vector3(0.0, 0.05, 0.0)
	for i in range(10):
		await physics_frame
	
	_check(lift.has_player_in_cage(), "Lift detects player is inside the cage")
	_check(button.is_locked_by_cage, "RedButton enters locked_by_cage state")
	_check(button.get_door_prompt() == "Cannot activate from inside cage", "Button prompt shows 'Cannot activate from inside cage'")
	
	# Step 2: Player attempts to press button from inside the cage
	print("\n--- [Phase 3] Player Cannot Launch From Inside Cage ---")
	button.interact()
	button.toggle_door()
	_check(not lift.is_active, "Lift does NOT start when button is pressed from inside cage")
	_check(not button.is_busy, "Button does not become busy")
	
	lift.start_cycle()
	_check(not lift.is_active, "lift.start_cycle() rejects activation while player is in cage")
	
	# Step 3: Player exits the cage back to the hangar aisle
	print("\n--- [Phase 4] Player Exits Cage -> Button Restores ---")
	# Place player in front of the cage in the aisle (world Z = -2.6)
	player.global_position = Vector3(-2.0, 0.05, -2.6)
	for i in range(10):
		await physics_frame
	
	_check(not lift.has_player_in_cage(), "Player has safely exited the cage")
	_check(not button.is_locked_by_cage, "Button is no longer locked by cage")
	_check(button.get_door_prompt() == "E  ·  Start Lift", "Button prompt restored to 'E  ·  Start Lift'")
	
	# Step 4: Player launches lift from outside
	print("\n--- [Phase 5] Launch Lift & Verify Entrance Barrier Seals Shaft ---")
	button.toggle_door()
	await physics_frame
	_check(lift.is_active, "Lift activated after player pressed button from outside")
	_check(button.is_busy, "Button is busy during cycle")
	_check(not barrier_col.disabled, "EntranceBarrier collision is physically active / blocking immediately upon launch")
	
	# Step 5: Player attempts to jump or walk into shaft during descent
	print("\n--- [Phase 6] Verify Player Cannot Fall Into Shaft During Descent ---")
	# Wait for hatch to open and cage to start descending
	while lift.archive_cage.position.y > -2.0 and lift.is_active:
		await physics_frame
	
	_check(lift.archive_cage.position.y < -1.0, "Cage is descending into shaft")
	
	# Now player aggressively tries to walk straight into the shaft towards -Z
	player.global_position = Vector3(-2.5, 0.05, -2.7)
	for i in range(30):
		player.velocity = Vector3(0.0, 0.0, -8.0) # Sprints towards shaft opening
		player.move_and_slide()
		await physics_frame
	
	# Shaft opening starts at Z = -3.10. Entrance barrier is at Z = -3.05.
	# Player radius is 0.28. Player center cannot go past Z = -2.8.
	var final_z: float = player.global_position.z
	var final_y: float = player.global_position.y
	_check(final_z > -3.0, "Player was BLOCKED by EntranceBarrier: Z=%.3f (> -3.0)" % final_z)
	_check(final_y > -1.0, "Player stayed on floor and did NOT fall into shaft: Y=%.3f" % final_y)
	
	# Step 6: Verify perimeter fencing blocks approach from sides
	print("\n--- [Phase 7] Verify Perimeter Fencing Blocks Approach From Sides ---")
	# Try walking into shaft from the right (walkway side: X = -0.8 towards X = -2.5)
	player.global_position = Vector3(-0.95, 0.05, -4.5)
	for i in range(25):
		player.velocity = Vector3(-8.0, 0.0, 0.0) # Walk towards shaft from right
		player.move_and_slide()
		await physics_frame
	
	var side_x: float = player.global_position.x
	var side_y: float = player.global_position.y
	_check(side_x > -1.15, "Player was BLOCKED by right perimeter barrier: X=%.3f (> -1.15)" % side_x)
	_check(side_y > -1.0, "Player did NOT fall into shaft from the side: Y=%.3f" % side_y)
	
	# Step 7: Wait for cycle to complete and verify reset
	print("\n--- [Phase 8] Cycle Completion & Reset ---")
	while lift.is_active:
		await physics_frame
	
	# Allow hatch close to finalize
	for i in range(20):
		await process_frame
	
	_check(not lift.is_active, "Lift cycle completed")
	_check(barrier_col.disabled, "EntranceBarrier collision disabled upon completion (reopened)")
	_check(not button.is_busy, "Button is no longer busy")
	_check(button.get_door_prompt() == "E  ·  Start Lift", "Button prompt restored to 'E  ·  Start Lift'")
	
	main.queue_free()
	_finish()


func _finish() -> void:
	print("\n====================================================")
	print("--- ARCHIVE SHAFT SAFETY QA RESULTS ---")
	print("Passed checks: %d" % _pass_count)
	print("Failed checks: %d" % _failures)
	print("RESULT: %s" % ("PASS" if _failures == 0 else "FAIL"))
	print("====================================================")
	
	if _failures == 0:
		quit(0)
	else:
		quit(1)
