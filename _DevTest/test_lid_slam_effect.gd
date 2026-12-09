extends SceneTree

## Drives a real case lid through the player's workbench inspector.
var _failures: int = 0
var _opening: BaggageOpening
var _inspector: WorkbenchInspectorComponent
var _ray: RayCast3D
var _slams: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var player: CharacterBody3D = preload("res://scenes/player/player.tscn").instantiate()
	root.add_child(player)
	player.set_physics_process(false)
	var interaction: RayCast3D = player.get_node("%Interaction")
	interaction.set_physics_process(false)
	_inspector = interaction.get("inspector_component")
	_inspector.lid_slammed.connect(_count_slam)
	_ray = interaction.get("lock_ray")
	_opening = preload("res://scenes/baggage/metal_case.tscn").instantiate()
	root.add_child(_opening)
	_opening.rotation.y = 0.48
	var burst: Node3D = player.get_node_or_null("%LidSlamAir") as Node3D
	var front: CPUParticles3D = burst.get_node_or_null("%FrontClouds") as CPUParticles3D
	var left: CPUParticles3D = burst.get_node_or_null("%LeftClouds") as CPUParticles3D
	var right: CPUParticles3D = burst.get_node_or_null("%RightClouds") as CPUParticles3D

	_opening.set_at_workbench(true, false)
	await _opening.auto_open(0.03, true)
	await _opening.auto_close(0.03)
	_check(is_zero_approx(_opening.get_lid_progress()), "The automatic cycle closed the case")
	_check(front != null and left != null and right != null
		and not front.emitting and not left.emitting and not right.emitting, "Automation leaves the clouds idle")

	await _open_for_hand()
	_grab_lid()
	for step: int in range(19, -1, -1):
		await create_timer(0.035).timeout
		_aim_lid(float(step) / 20.0)
	_inspector.release_baggage()
	_check(is_zero_approx(_opening.get_lid_progress()), "Slow drag closes the lid")
	_check(front != null and not front.emitting, "Gentle closing leaves the clouds idle")

	await _open_for_hand()
	_grab_lid()
	_aim_lid(0.4)
	_check(_opening.get_lid_progress() > 0.1 and (front == null or not front.emitting),
		"A fast move partway down stays quiet")
	_aim_lid(0.0)
	_check(is_zero_approx(_opening.get_lid_progress()), "Fast drag reaches the shut pose")
	_check(front != null and left != null and right != null and front.emitting and left.emitting and right.emitting,
		"Slamming the lid starts clouds along the three free seams")
	if front != null and left != null and right != null:
		var center: Vector3 = burst.global_position
		var body: Vector3 = _opening.global_position
		var edge: Vector3 = _opening.lid_grip.global_position
		_check(Vector2(center.x, center.z).distance_to(Vector2(body.x, body.z)) < 0.01
			and absf(center.y - edge.y) < 0.08, "The burst is centered around the case at seam height")
		_check(front.global_basis.z.dot(_opening.global_basis.z) > 0.999,
			"The main cloud points away from the hinged edge")
		_check(front.position.z <= -0.18 and left.position.x <= -0.265 and right.position.x >= 0.265
			and left.position.z <= 0.0 and right.position.z <= 0.0,
			"Clouds originate at the front and sides of the physical case")
	_inspector.release_baggage()
	_check(_slams == 1, "Letting go of an already shut lid does not produce a second burst")
	await create_timer(0.65).timeout
	_check(front != null and left != null and right != null
		and not front.emitting and not left.emitting and not right.emitting, "The clouds stop after the burst")
	player.queue_free()
	_opening.queue_free()
	await process_frame
	print("Lid slam effect failures: ", _failures)
	quit(int(_failures > 0))


func _open_for_hand() -> void:
	_opening.set_at_workbench(true, false)
	await _opening.auto_open(0.03, true)
	_opening.set_at_workbench(true, true)


func _grab_lid() -> void:
	var grip: Area3D = _opening.lid_grip
	_inspector.operate(grip, grip.global_position, null)
	_check(_inspector.get_grabbed_lid() == _opening, "Player can grab the lid")


func _aim_lid(progress: float) -> void:
	var clip: AnimationPlayer = _opening.lid_animation
	var previous: float = clip.current_animation_position
	clip.seek(clip.get_animation(&"Open").length * progress, true, true)
	var target: Vector3 = _opening.lid_grip.global_position
	clip.seek(previous, true, true)
	var observer: Vector3 = Vector3(0.15, 1.1, -1.65)
	_ray.global_position = observer
	_ray.target_position = _ray.to_local(target + observer.direction_to(target) * 2.0)
	_inspector.update_lid_grip(_ray)


func _check(passed: bool, message: String) -> void:
	if not passed:
		printerr("FAIL: ", message)
		_failures += 1


func _count_slam(_seam: Transform3D, _along_zipper: bool) -> void:
	_slams += 1
