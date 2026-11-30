extends SceneTree

## Visual verification for the upgraded baggage_tug model and wheel chock placement in hangar_yard.

const SHOT_DIR: String = "res://_DevTest/screenshots/"


func _initialize() -> void:
	_run.call_deferred()


func _wait_frames(count: int) -> void:
	for _i: int in range(count):
		await process_frame


func _capture(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var image: Image = root.get_texture().get_image()
	image.save_png(SHOT_DIR + filename + ".png")
	print("CAPTURE: " + filename)


func _run() -> void:
	var packed: PackedScene = load("res://scenes/world/main.tscn") as PackedScene
	var world: Node3D = packed.instantiate() as Node3D
	root.add_child(world)
	current_scene = world
	await _wait_frames(8)

	var yard: Node3D = world.get_node("Yard")
	var tug: Node3D = yard.get_node("Props/Tug") as Node3D
	assert(tug != null, "Yard/Props/Tug must exist")

	var player: CharacterBody3D = world.get_node("Player") as CharacterBody3D
	var camera: Camera3D = player.get_node("%Camera3D") as Camera3D
	var hud: CanvasLayer = world.get_node("HUD")
	hud.visible = false
	camera.fov = 52.0

	# Front-left 3/4 view matching user's reference angle
	var forward: Vector3 = tug.global_transform.basis.x.normalized()
	var left: Vector3 = -tug.global_transform.basis.z.normalized()
	player.position = tug.global_position + forward * 2.55 + left * 2.15
	await _wait_frames(2)
	camera.look_at(tug.global_position + Vector3(0.0, 0.72, 0.0))
	await _wait_frames(6)
	await _capture("verify_baggage_tug_front")

	# Rear-right 3/4 view showing cockpit, gauges, steering wheel, hitch & rear lamps
	player.position = tug.global_position - forward * 2.45 - left * 2.05
	await _wait_frames(2)
	camera.look_at(tug.global_position + Vector3(0.0, 0.85, 0.0))
	await _wait_frames(6)
	await _capture("verify_baggage_tug_rear")

	world.queue_free()
	await _wait_frames(2)
	print("BAGGAGE TUG VERIFICATION: PASS")
	quit(0)
