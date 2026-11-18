extends SceneTree

var failures: int = 0
var _context_name: String = ""
var _context_action: String = ""

func _initialize() -> void:
	_run.call_deferred()

func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: " + message)
	else:
		failures += 1
		printerr("FAIL: " + message)

func _frames(count: int) -> void:
	for index: int in range(count):
		await physics_frame

func _record_context(item_name: String, action: String, _carrying: bool) -> void:
	_context_name = item_name
	_context_action = action

func _run() -> void:
	var world: Node3D = load("res://scenes/world/main.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	await _frames(30)
	var player: CharacterBody3D = world.get_node("Player")
	var camera: Camera3D = player.get_node("%Camera3D")
	var interaction: RayCast3D = player.get_node("%Interaction")
	interaction.connect("context_changed", _record_context)
	var door: Node3D = world.get_node("Hangar/Architecture/Walls/RightFront")
	var leaf: Node3D = door.get_node("Model/HangarDoor/DoorLeaf")
	var body: AnimatableBody3D = door.get_node("LeafCollision")
	var animation: AnimationPlayer = door.get_node("%AnimationPlayer")
	_check(door.call("get_door_name") == "Дверь выхода", "Door reports its display name")
	_check(not door.get("is_open"), "Door starts closed")

	player.position = Vector3(3.3, 0.05, 4.0)
	player.velocity = Vector3.ZERO
	camera.look_at(Vector3(3.985, 1.1, 4.02))
	await _frames(5)
	_check(_context_name == "Дверь выхода" and _context_action == "E  ·  Открыть",
		"Aiming the closed leaf shows the open prompt")
	_check(_doorway_ray(world) == body, "Closed leaf blocks the doorway")

	player.position = Vector3(3.3, 0.05, 4.0)
	player.rotation = Vector3(0, -PI / 2, 0)
	camera.rotation = Vector3.ZERO
	await _frames(5)
	Input.action_press("move_forward")
	await _frames(70)
	Input.action_release("move_forward")
	await _frames(5)
	_check(player.position.x < 3.75, "Player cannot walk through the closed door")

	interaction.call("interact")
	await _frames(4)
	_check(_context_action == "Дверь движется", "Door reports motion while opening")
	interaction.call("interact")
	await _frames(2)
	_check(animation.current_animation == &"open", "Clicks during motion do not reverse the swing")
	await _frames(90)
	_check(door.get("is_open"), "Door opens")
	_check(-101.0 < rad_to_deg(wrapf(leaf.rotation.y, -PI, PI)) and rad_to_deg(wrapf(leaf.rotation.y, -PI, PI)) < -99.0,
		"Visual leaf reaches the 100 degree open angle")
	_check(-101.0 < rad_to_deg(wrapf(body.rotation.y, -PI, PI)),
		"Leaf collision follows the visual leaf")
	_check(_doorway_ray(world) != body, "Open leaf clears the doorway")

	player.position = Vector3(3.3, 0.05, 4.0)
	player.rotation = Vector3(0, -PI / 2, 0)
	camera.rotation = Vector3.ZERO
	await _frames(5)
	Input.action_press("move_forward")
	for index: int in range(100):
		await _frames(1)
		if player.position.x > 4.8:
			break
	Input.action_release("move_forward")
	await _frames(5)
	_check(player.position.x > 4.3 and player.position.y > -0.4,
		"Player walks through the open door onto the stoop")

	player.position = Vector3(5.2, 0.05, 3.7)
	player.rotation = Vector3.ZERO
	camera.look_at(leaf.to_global(Vector3(0.53, 1.1, -0.015)))
	await _frames(5)
	_check(_context_name == "Дверь выхода" and _context_action == "E  ·  Закрыть",
		"Aiming the open leaf shows the close prompt")
	interaction.call("interact")
	await _frames(70)
	_check(not door.get("is_open"), "Door closes")
	_check(absf(body.rotation.y) < 0.01, "Leaf collision returns to the closed pose")
	_check(_doorway_ray(world) == body, "Closed leaf blocks the doorway again")

	print("HANGAR DOOR TESTS: %s" % ("PASS" if failures == 0 else "FAIL"))
	quit(0 if failures == 0 else 1)

## Casts through the doorway centre and returns the blocking collider, if any.
func _doorway_ray(world: Node3D) -> Object:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		Vector3(3.8, 1.1, 4.0), Vector3(6.0, 1.1, 4.0))
	query.collide_with_areas = false
	var hit: Dictionary = world.get_world_3d().direct_space_state.intersect_ray(query)
	return hit.get("collider")
