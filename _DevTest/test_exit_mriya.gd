extends SceneTree

## Verifies player can both enter and exit the AN-225 Mriya cargo hold smoothly.

var _failures: int = 0

func _initialize() -> void:
	_run.call_deferred()

func _frames(count: int) -> void:
	for index: int in range(count):
		await physics_frame

func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: ", message)

func _run() -> void:
	var packed: PackedScene = load("res://scenes/world/main.tscn")
	var world: Node3D = packed.instantiate()
	root.add_child(world)
	current_scene = world
	await _frames(20)

	var aircraft: An225Mriya = world.get_node("Aircraft")
	var player: CharacterBody3D = world.get_node("Player")
	aircraft.reveal()
	aircraft.open_ramp()
	var ramp_animation: AnimationPlayer = aircraft.get_node("%AnimationPlayer")
	ramp_animation.seek(ramp_animation.current_animation_length, true)
	await _frames(10)

	# --- Test 1: Walk in and walk out along open aisle (Z = 7.3) ---
	print("--- Test 1: Enter and exit along aisle Z=7.3 ---")
	player.global_position = Vector3(42.0, 0.1, 7.3)
	player.rotation = Vector3(0, -PI / 2.0, 0) # facing +X into hold
	player.velocity = Vector3.ZERO
	await _frames(5)

	Input.action_press("move_forward")
	var entered: bool = false
	for i in range(350):
		await physics_frame
		if player.global_position.x > 56.0:
			entered = true
			break
	Input.action_release("move_forward")
	await _frames(5)
	_check(entered, "Player failed to enter cargo hold (pos: %s)" % player.global_position)
	print("Entered hold at pos: ", player.global_position)

	# Turn around to face exit (-X)
	player.rotation = Vector3(0, PI / 2.0, 0)
	await _frames(5)

	Input.action_press("move_forward")
	var exited: bool = false
	for i in range(350):
		await physics_frame
		if player.global_position.x < 42.0:
			exited = true
			break
	Input.action_release("move_forward")
	await _frames(5)
	_check(exited, "Player failed to exit cargo hold (pos: %s)" % player.global_position)
	print("Exited hold at pos: ", player.global_position)

	# --- Test 2: Enter, pick up luggage, and exit carrying luggage ---
	print("--- Test 2: Enter, pick up bag, and exit carrying it ---")
	var bag: RigidBody3D = aircraft.get_node("CargoHoldBags/HoldDuffelA")
	var interaction: RayCast3D = player.get_node("%Interaction")
	var camera: Camera3D = player.get_node("%Camera3D")

	player.global_position = bag.global_position + Vector3(-1.0, 0.0, 0.0)
	player.rotation = Vector3(0, -PI / 2.0, 0)
	camera.look_at(bag.global_position + Vector3(0, 0.1, 0))
	await _frames(5)

	interaction.interact()
	await _frames(10)
	var held_item = interaction.get("held_item")
	_check(held_item != null, "Failed to pick up bag")
	print("Holding: ", held_item)

	# Move to aisle Z=7.5 and face exit
	player.global_position = Vector3(55.0, 5.0, 7.5)
	player.rotation = Vector3(0, PI / 2.0, 0)
	camera.rotation = Vector3.ZERO
	await _frames(5)

	Input.action_press("move_forward")
	var carry_exited: bool = false
	for i in range(350):
		await physics_frame
		if player.global_position.x < 42.0:
			carry_exited = true
			break
	Input.action_release("move_forward")
	await _frames(5)
	_check(carry_exited, "Player failed to exit cargo hold while carrying bag (pos: %s)" % player.global_position)
	print("Exited carrying bag at pos: ", player.global_position)

	print("==================================================")
	if _failures == 0:
		print("AN-225 EXIT TEST: ALL PASS (0 failures)")
		quit(0)
	else:
		printerr("AN-225 EXIT TEST: FAIL (%d failures)" % _failures)
		quit(1)
