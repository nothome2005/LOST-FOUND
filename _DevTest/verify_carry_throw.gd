extends SceneTree

## Captures the collapsing pile first, then the carry limit at a wall and the throw release.

func _initialize() -> void:
	_run.call_deferred()

func _wait_frames(count: int) -> void:
	for index: int in range(count):
		await physics_frame

## The window can lose focus during unattended runs, which pauses the game.
func _ensure_active() -> void:
	if paused and current_scene != null and current_scene.has_method("set_paused"):
		current_scene.set_paused(false)
		await _wait_frames(2)

func _capture(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	image.save_png("res://_DevTest/screenshots/" + filename + ".png")
	print("CAPTURE: " + filename)

func _run() -> void:
	var packed: PackedScene = load("res://scenes/world/main.tscn")
	var world: Node3D = packed.instantiate()
	root.add_child(world)
	current_scene = world
	await _wait_frames(180)
	await _ensure_active()
	var player: CharacterBody3D = world.get_node("Player")
	var camera: Camera3D = player.get_node("%Camera3D")
	var interaction: RayCast3D = player.get_node("%Interaction")
	var anchor: Marker3D = player.get_node("%CarryAnchor")

	player.position = Vector3(0.6, 0.05, 2.4)
	player.velocity = Vector3.ZERO
	player.rotation = Vector3.ZERO
	camera.look_at(Vector3(-1.75, 0.8, 3.5))
	await _wait_frames(5)
	await _capture("pile_before")
	var middle: RigidBody3D = world.get_node("Baggage/MoundSpinnerD")
	middle.call("pick_up", anchor)
	await _wait_frames(150)
	middle.call("place", Transform3D(Basis.IDENTITY, Vector3(4.5, 0.03, -3.0)))
	await _wait_frames(10)
	await _capture("pile_after")

	var bag: RigidBody3D = world.get_node("Baggage/StarterCase")
	bag.freeze = true
	bag.global_transform = Transform3D(Basis.IDENTITY, Vector3(3.2, 0.03, 5.0))
	player.position = Vector3(1.9, 0.05, 5.0)
	player.velocity = Vector3.ZERO
	player.rotation = Vector3.ZERO
	camera.look_at(bag.global_position + Vector3(0, 0.15, 0))
	await _wait_frames(10)
	interaction.call("interact")
	await _wait_frames(30)

	player.position = Vector3(1.5, 0.05, 3.2)
	player.rotation = Vector3(0, -PI / 2.0, 0)
	camera.rotation = Vector3.ZERO
	await _ensure_active()
	Input.action_press("move_forward")
	await _wait_frames(120)
	Input.action_release("move_forward")
	await _wait_frames(10)
	camera.rotation = Vector3(0, 0.6, 0)
	await _wait_frames(5)
	await _capture("carry_wall_limit")

	interaction.call("throw_item")
	await _wait_frames(10)
	await _capture("throw_release")

	print("VISUAL CARRY/THROW CHECK COMPLETE")
	quit()
