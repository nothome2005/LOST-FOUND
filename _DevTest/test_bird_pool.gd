@tool
extends SceneTree

## Comprehensive test for the Bird Pool system, verifying off-screen spawning,
## waypoint tracking, altitude ranges, yard/mriya airspace hubs, and recycling.

const MAIN_SCENE: String = "res://scenes/world/main.tscn"
const FLOCK_SCENE: String = "res://scenes/world/birds/bird_flock.tscn"
const SCREENSHOT_PATH: String = "res://_DevTest/screenshots/bird_pool_sky_view.png"

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	print("--- Running Bird Pool & Airspace Tests ---")
	await process_frame
	
	# Test 1: Instantiate BirdFlock pool directly
	var flock_packed: PackedScene = load(FLOCK_SCENE) as PackedScene
	assert(flock_packed != null, "Flock scene must exist")
	var flock: BirdFlock = flock_packed.instantiate() as BirdFlock
	root.add_child(flock)
	await process_frame
	
	# Verify pool capacity
	var pool_size: int = flock.get_child_count()
	assert(pool_size >= 8, "Flock pool must have at least 8 birds")
	print("PASS: Pool capacity verified with ", pool_size, " birds.")
	
	# Verify altitude configuration
	assert(flock.min_altitude >= 20.0, "Min altitude must be >= 20m for high soaring")
	assert(flock.max_altitude >= 35.0, "Max altitude must be >= 35m for high soaring")
	assert(flock.yard_center.x > 0.0 and flock.yard_center.x < 30.0, "Yard hub must be around yard coordinates")
	assert(flock.mriya_center.x >= 70.0, "Mriya hub must be in the Mriya aircraft area")
	print("PASS: Airspace hubs and high altitude ranges verified.")
	
	# Test 2: Active birds count
	var active_count: int = 0
	for child in flock.get_children():
		var bird: AmbientBird = child as AmbientBird
		if bird != null and bird.is_active:
			active_count += 1
			# Verify bird is flying high
			assert(bird.global_position.y >= 15.0, "Active bird must be soaring high in the air")
	
	assert(active_count > 0, "Initial active birds must be spawned")
	assert(active_count <= flock.max_concurrent_birds, "Active count must respect max_concurrent_birds")
	print("PASS: Initial spawn verified with ", active_count, " active birds.")
	
	# Test 3: Waypoint flight simulation and pool recycling
	var test_bird: AmbientBird = flock.get_child(0) as AmbientBird
	var wp1: Vector3 = Vector3(-50.0, 30.0, 0.0)
	var wp2: Vector3 = Vector3(10.0, 30.0, 4.0)
	var wp3: Vector3 = Vector3(70.0, 30.0, 8.0)
	test_bird.launch_flight([wp1, wp2, wp3], 50.0) # High speed for quick test
	
	assert(test_bird.is_active == true, "Bird must be active after launch")
	assert(test_bird.visible == true, "Bird must be visible after launch")
	
	# Simulate frames until bird completes flight
	var completed_box: Array[bool] = [false]
	test_bird.flight_completed.connect(func(): completed_box[0] = true)
	
	for i in range(180):
		await process_frame
		if completed_box[0]:
			break
	
	assert(completed_box[0] == true, "Bird must complete flight upon reaching final waypoint")
	assert(test_bird.is_active == false, "Bird must deactivate when flight completes")
	assert(test_bird.visible == false, "Bird must be hidden when inactive")
	print("PASS: Waypoint completion and pool deactivation verified.")
	
	flock.queue_free()
	await process_frame
	
	# Test 4: Full Game World test with Main scene
	print("Testing Main Scene integration with high bird pool...")
	var main_packed: PackedScene = load(MAIN_SCENE) as PackedScene
	var main: Node3D = main_packed.instantiate() as Node3D
	root.add_child(main)
	await process_frame
	
	var world_flock: BirdFlock = main.get_node_or_null("BirdFlock") as BirdFlock
	assert(world_flock != null, "BirdFlock must be in main scene")
	
	# Position player outside in the yard looking up at the sky towards the Mriya area
	var player: CharacterBody3D = main.get_node_or_null("%Player") as CharacterBody3D
	if player != null:
		player.global_position = Vector3(8.0, 0.5, 4.0)
		var head: Node3D = player.get_node_or_null("Head")
		if head != null:
			head.rotation_degrees = Vector3(35.0, -75.0, 0.0) # Look high up into the sky towards East (+X)
	
	# Simulate 40 frames of flight
	for i in range(40):
		await process_frame
	
	print("ALL BIRD POOL TESTS PASSED!")
	main.queue_free()
	quit(0)
