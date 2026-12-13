extends SceneTree

## Captures review shots of the landing beat and verifies the ramp is walkable.

var camera: Camera3D
var _failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(1280, 720)
	var world: Node3D = load("res://scenes/world/main.tscn").instantiate()
	root.add_child(world)
	current_scene = world
	await _frames(30)
	var hud: Node = world.get_node_or_null("HUD")
	if hud != null:
		hud.visible = false

	camera = Camera3D.new()
	camera.fov = 66.0
	camera.far = 2200.0
	world.add_child(camera)
	camera.make_current()

	var aircraft: An225Mriya = world.get_node("Aircraft")
	var door: HangarDoor = world.get_node("Hangar/Architecture/Walls/RightFront")
	door.toggle_door()
	await _frames(90)
	aircraft.reveal()
	aircraft.open_ramp()
	var anim: AnimationPlayer = aircraft.get_node("%AnimationPlayer")
	anim.seek(anim.current_animation_length, true)
	await _frames(10)

	await _shot(Vector3(5.3, 1.7, 4.0), Vector3(48, 5, 8), "an225_exit_view")
	await _shot(Vector3(27, 7, 22), Vector3(78, 7, 8), "an225_yard_wide")
	await _shot(Vector3(28, 4, 18), Vector3(52, 3, 8), "an225_tail_ramp")
	await _shot(Vector3(20, 14, 40), Vector3(92, 8, 6), "an225_profile")
	await _shot(Vector3(38.5, 2.2, 12.5), Vector3(50, 2.6, 8), "an225_ramp_deck")
	await _shot(Vector3(56, 6.7, 8), Vector3(74, 6.2, 8), "an225_hold_front")
	await _shot(Vector3(74, 6.7, 8), Vector3(49, 6.0, 8), "an225_hold_rear")
	await _shot(Vector3(20, 2.0, 10.5), Vector3(30, 1.2, 10.5), "an225_gate_open")
	await _shot(Vector3(34, 2.2, 16), Vector3(26, 1.4, 9.5), "an225_gate_from_apron")

	var player: CharacterBody3D = world.get_node("Player")
	(player.get_node("ShakePivot/Camera3D") as Camera3D).make_current()
	player.global_position = Vector3(24.0, 0.1, 10.5)
	player.rotation = Vector3(0, -PI / 2, 0)
	player.velocity = Vector3.ZERO
	await _frames(20)
	Input.action_press("move_forward")
	await _frames(150)
	Input.action_release("move_forward")
	await _frames(10)
	var gate_end: Vector3 = player.global_position
	print("GATE WALK END: ", gate_end)
	_check(gate_end.x > 31.5, "player could not pass the yard gate (x %f)" % gate_end.x)

	player.global_position = Vector3(40.5, 0.1, 8.0)
	player.rotation = Vector3(0, -PI / 2, 0)
	player.velocity = Vector3.ZERO
	await _frames(20)
	Input.action_press("move_forward")
	await _frames(300)
	Input.action_release("move_forward")
	await _frames(10)
	var walked: Vector3 = player.global_position
	print("WALK END: ", walked)
	_check(walked.y > 4.6, "player did not climb the ramp (y %f)" % walked.y)
	_check(walked.x > 53.0, "player did not reach the hold threshold (x %f)" % walked.x)
	await _shot_current("an225_hold_player_view")

	print("AN225 REVIEW ", "PASS" if _failures == 0 else "FAIL", " (", _failures, " failures)")
	quit(0 if _failures == 0 else 1)


func _frames(count: int) -> void:
	for index: int in range(count):
		await physics_frame


func _shot(position: Vector3, target: Vector3, name: String) -> void:
	camera.position = position
	camera.look_at(target)
	camera.make_current()
	await _frames(4)
	await _shot_current(name)


## Keep the walk-through checks available without a rendering device.
func _shot_current(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	image.save_png("res://_DevTest/screenshots/" + name + ".png")
	print("CAPTURE: ", name)


func _check(condition: bool, label: String) -> void:
	if condition:
		return
	_failures += 1
	push_error("FAIL: " + label)
