extends SceneTree

## Visual and structural checks for the yard flagpole and its wind-driven flag.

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
	player.position = Vector3(3.0, 0.05, 10.0)
	player.velocity = Vector3.ZERO
	await _frames(110)

	var flagpole: Node3D = world.get_node_or_null("Yard/Props/Flagpole")
	_check(flagpole != null, "Flagpole is placed in the yard")
	_check(world.get_node_or_null("Yard/Props/Flagpole/Collision") != null, "Flagpole has collision")
	_check(world.get_node_or_null("Yard/Props/Flagpole/Collision/Base") != null, "Flagpole base collision exists")
	_check(world.get_node_or_null("Yard/Props/Flagpole/Collision/Pole") != null, "Flagpole mast collision exists")

	var flag: MeshInstance3D = null
	if flagpole != null:
		flag = flagpole.get_node_or_null("Flag") as MeshInstance3D
	_check(flag != null, "Flag mesh is present")
	if flag != null:
		_check(flag.mesh is QuadMesh, "Flag uses a subdivided quad")
		var quad: QuadMesh = flag.mesh as QuadMesh
		_check(quad.subdivide_width >= 32 and quad.subdivide_depth >= 16, "Flag mesh is finely subdivided")
		_check(quad.size.x >= 3.4 and quad.size.y >= 1.7, "Flag cloth is large enough for the mast")
		var hoist_x: float = flag.position.x - quad.size.x * 0.5
		_check(absf(hoist_x) < 0.03, "Flag hoist meets the halyard")
		_check(quad.material is ShaderMaterial, "Flag uses the wind shader material")
		var material: ShaderMaterial = quad.material as ShaderMaterial
		_check(material.get_shader_parameter("albedo_texture") != null, "Flag albedo texture is assigned")
		var pole_top: float = flag.global_position.y + quad.size.y * 0.5
		_check(pole_top > 8.9 and pole_top < 9.4, "Flag hangs below the mast truck")

	var hit: Dictionary = _ray(world, Vector3(8.5, 1.2, 18.0), Vector3(8.5, 1.2, 20.25))
	_check(hit.get("collider") != null, "Flagpole mast blocks the player")

	await _shot(Vector3(0.5, 1.7, 7.8), Vector3(8.5, 6.9, 20.0), "flagpole_exit")
	await _shot(Vector3(3.0, 2.2, 17.0), Vector3(8.5, 7.4, 20.0), "flagpole_close")
	await _shot(Vector3(13.5, 2.2, 26.0), Vector3(8.5, 7.0, 20.0), "flagpole_yard")

	camera.position = Vector3(13.5, 2.2, 26.0)
	camera.look_at(Vector3(8.5, 7.0, 20.0))
	await _frames(4)
	var first: Image = await _capture()
	await create_timer(0.45).timeout
	await _frames(2)
	var second: Image = await _capture()
	_check(_changed_bytes(first, second) > 800, "Flag cloth deforms over time")
	first.save_png("res://_DevTest/screenshots/flagpole_wave_a.png")
	second.save_png("res://_DevTest/screenshots/flagpole_wave_b.png")

	print("FLAGPOLE VERIFY: %s" % ("PASS" if failures == 0 else "FAIL"))
	quit(0 if failures == 0 else 1)


func _ray(world: Node3D, from: Vector3, to: Vector3) -> Dictionary:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to)
	query.collide_with_areas = false
	return world.get_world_3d().direct_space_state.intersect_ray(query)


func _capture() -> Image:
	await RenderingServer.frame_post_draw
	return root.get_texture().get_image()


func _shot(position: Vector3, target: Vector3, filename: String) -> void:
	camera.position = position
	camera.look_at(target)
	for index: int in range(4):
		await physics_frame
	var image: Image = await _capture()
	image.save_png("res://_DevTest/screenshots/" + filename + ".png")
	print("CAPTURE: " + filename)


func _changed_bytes(first: Image, second: Image) -> int:
	var a: PackedByteArray = first.get_data()
	var b: PackedByteArray = second.get_data()
	var changed: int = 0
	for index: int in range(mini(a.size(), b.size())):
		if a[index] != b[index]:
			changed += 1
	return changed
