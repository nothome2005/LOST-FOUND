extends SceneTree

## Visual check of the lightweight pile and the live swap on the workbench.
## Run with a window: godot --path . --script res://_DevTest/verify_pile_variant.gd

var _failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _frames(count: int) -> void:
	for index: int in range(count):
		await physics_frame


func _ensure_active() -> void:
	if paused and current_scene != null and current_scene.has_method("set_paused"):
		current_scene.set_paused(false)
		await _frames(2)


func _capture(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	image.save_png("res://_DevTest/screenshots/" + filename + ".png")
	print("CAPTURE: " + filename)


func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: " + message)
	else:
		_failures += 1
		printerr("FAIL: " + message)


func _run() -> void:
	root.size = Vector2i(1600, 900)
	var packed: PackedScene = load("res://scenes/world/main.tscn")
	var world: Node3D = packed.instantiate()
	root.add_child(world)
	current_scene = world
	await _frames(150)
	await _ensure_active()
	var player: CharacterBody3D = world.get_node("Player")
	var camera: Camera3D = player.get_node("%Camera3D")
	var hud: CanvasLayer = world.get_node("%HUD")
	var bench: StaticBody3D = world.get_node("Hangar").get_node("%Workbench")
	hud.hide()
	player.velocity = Vector3.ZERO

	player.position = Vector3(1.4, 0.05, 1.6)
	camera.look_at(Vector3(-1.6, 0.7, 4.0))
	await _frames(10)
	await _ensure_active()
	await _capture("pile_variant_mound")

	player.position = Vector3(0.35, 0.05, 5.55)
	camera.look_at(Vector3(-0.8, 0.65, -0.9))
	await _frames(10)
	await _ensure_active()
	await _capture("pile_variant_hangar")

	var pile: RigidBody3D = world.get_node("Baggage/StarterCase")
	_check(bench.call("place_item", pile), "the workbench accepts the pile bag")
	var live: RigidBody3D = bench.get("item") as RigidBody3D
	_check(is_instance_valid(live) and live != pile, "the live bag replaces the pile proxy")
	await _frames(10)
	var slot: Marker3D = bench.get("slot") as Marker3D
	player.position = slot.global_position + Vector3(1.1, 0.0, 1.5)
	camera.look_at(slot.global_position + Vector3.UP * 0.15)
	await _frames(10)
	await _ensure_active()
	await _capture("pile_variant_live_on_bench")

	world.queue_free()
	await process_frame
	print("PILE VISUAL: %s" % ("PASS" if _failures == 0 else "FAIL"))
	quit(0 if _failures == 0 else 1)