extends SceneTree

var failures: int = 0
var camera: Camera3D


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
	camera.fov = 62.0
	camera.far = 2000.0
	world.add_child(camera)
	camera.make_current()
	var player: CharacterBody3D = world.get_node("Player")
	player.position = Vector3(14, 0.05, 14)
	player.velocity = Vector3.ZERO
	await _frames(100)

	var yard: Node3D = world.get_node("Yard")
	_check(yard.get_node_or_null("HangarExterior/RollingDoor") != null, "Rolling door is placed on the front gable")
	_check(yard.get_node_or_null("Background/AirlinerA") != null, "Background airfield is present")
	_check(_ray(world, Vector3(10, 3, 10), Vector3(10, -1, 10)).get("collider") != null, "Yard ground has collision")
	var fence_hit: Dictionary = _ray(world, Vector3(16, 1.2, 16), Vector3(20, 1.2, 16))
	_check(fence_hit.get("collider") != null, "East fence blocks the compound boundary")
	var gate_hit: Dictionary = _ray(world, Vector3(16, 1.2, 10.5), Vector3(20, 1.2, 10.5))
	_check(gate_hit.get("collider") != null, "The east gate is closed before the aircraft arrives")

	await _shot(Vector3(34, 16, 26), Vector3(3, 2, 6), "yard_overview")
	await _shot(Vector3(3, 40, 3), Vector3(3, 0, 4), "yard_top")
	await _shot(Vector3(5.3, 1.7, 4.0), Vector3(14, 1.0, 9.5), "yard_exit")
	await _shot(Vector3(10, 2.0, 16), Vector3(0, 3.0, 4), "yard_front")
	await _shot(Vector3(22, 2.2, 10.5), Vector3(6, 2.0, 8), "yard_gate")
	await _shot(Vector3(26, 2.0, 26), Vector3(75, 10, 35), "yard_airfield")
	await _shot(Vector3(9, 2.0, -1), Vector3(4, 2.5, 4), "yard_personnel_door")
	await _shot(Vector3(-10, 2.2, 7), Vector3(-4.15, 2.6, 0), "yard_west")
	await _shot(Vector3(24, 7, 18), Vector3(120, 3, 10), "yard_airfield_wide")
	await _shot(Vector3(14.5, 1.7, 14.5), Vector3(18, 1.4, 10.5), "yard_player_view")
	await _shot(Vector3(8, 1.4, 9), Vector3(6, 0.1, 12), "yard_cracks")
	player.position = Vector3(0, 0.05, 4.6)
	player.velocity = Vector3.ZERO
	await _frames(100)
	await _shot(Vector3(0, 1.6, 4.6), Vector3(0, 2.6, -4), "hangar_interior")
	player.position = Vector3(14, 0.05, 14)
	player.velocity = Vector3.ZERO
	await _frames(100)

	var sequence: Node = world.get_node("LandingSequence")
	sequence.sequence_finished.emit()
	await _frames(330)
	var opened: Dictionary = _ray(world, Vector3(16, 1.2, 10.5), Vector3(20, 1.2, 10.5))
	_check(opened.is_empty(), "The east gate opens after the landing sequence finishes")
	await _shot(Vector3(22, 2.2, 10.5), Vector3(6, 2.0, 8), "yard_gate_open")

	print("HANGAR YARD VERIFY: %s" % ("PASS" if failures == 0 else "FAIL"))
	quit(0 if failures == 0 else 1)


func _ray(world: Node3D, from: Vector3, to: Vector3) -> Dictionary:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to)
	query.collide_with_areas = false
	return world.get_world_3d().direct_space_state.intersect_ray(query)


func _shot(position: Vector3, target: Vector3, filename: String) -> void:
	camera.position = position
	camera.look_at(target)
	for index: int in range(4):
		await physics_frame
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	image.save_png("res://_DevTest/screenshots/" + filename + ".png")
	print("CAPTURE: " + filename)