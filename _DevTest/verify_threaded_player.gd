extends SceneTree

## Runs input between physics ticks to exercise threaded space access.
func _initialize() -> void:
	_run.call_deferred()


## Exercise the real player, its step timer and inspection rays.
func _run() -> void:
	print("Threaded physics: ", ProjectSettings.get_setting("physics/3d/run_on_separate_thread"))
	var player: CharacterBody3D = load("res://scenes/player/player.tscn").instantiate()
	root.add_child(player)
	# Keep the camera stationary in the empty test world.
	player.set_physics_process(false)
	var steps: FootstepAudio = player.get_node("Footsteps")
	await physics_frame
	await process_frame
	steps.play_scripted_step()
	steps.step_timer.start(0.01)
	var event: InputEventAction = InputEventAction.new()
	event.pressed = true
	for action: StringName in [&"interact", &"inspect_baggage", &"throw_item"]:
		event.action = action
		player.call("_unhandled_input", event)
	await physics_frame
	await process_frame
	var interaction: RayCast3D = player.get_node("%Interaction")
	interaction.call("set_inspection_item", null)
	interaction.call("refresh_context")
	await create_timer(0.08).timeout
	var restarted: bool = steps.step_timer.time_left > 0.01
	steps.step_timer.stop()
	print("Step timer restarted: ", restarted)
	var bag: RigidBody3D = load("res://scenes/items/metal_case_pile.tscn").instantiate()
	bag.freeze = true
	root.add_child(bag)
	var camera: Camera3D = player.get_node("%Camera3D")
	bag.global_position = camera.global_position - camera.global_basis.z * 1.5 - Vector3.UP * 0.15
	for tick: int in range(3):
		await physics_frame
	await process_frame
	event.action = &"interact"
	player.call("_unhandled_input", event)
	for tick: int in range(3):
		await physics_frame
	await process_frame
	var picked_up: bool = interaction.held_item != null
	print("Picked up after idle input: ", picked_up)
	await create_timer(0.4).timeout
	player.queue_free()
	await physics_frame
	await physics_frame
	var menu: Node3D = load("res://scenes/ui/main_menu.tscn").instantiate()
	root.add_child(menu)
	await physics_frame
	await process_frame
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.position = root.get_visible_rect().size * 0.5
	menu.call("_unhandled_input", motion)
	await physics_frame
	await process_frame
	menu.queue_free()
	await physics_frame
	await physics_frame
	quit(int(not restarted or not picked_up))
