extends SceneTree

## Exercises lock targeting and the imported animations in the real hangar.
var _failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var scene: PackedScene = load("res://scenes/world/main.tscn")
	var world: Node3D = scene.instantiate()
	root.add_child(world)
	current_scene = world
	await _frames(30)
	var player: CharacterBody3D = world.get_node("%Player")
	var camera: Camera3D = player.get_node("%Camera3D")
	var interaction: RayCast3D = player.get_node("%Interaction")
	var click: InputEventMouseButton = InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	_check(click.is_action_pressed("operate_baggage"), "The opening action uses the left mouse button")
	var hangar: Node3D = world.get_node("Hangar")
	var bench: StaticBody3D = hangar.get_node("%Workbench")
	var pile_starter: RigidBody3D = world.get_node("Baggage/StarterCase")
	_check(pile_starter.find_child("PickArea", true, false) == null
		and pile_starter.get("live_scene") != null,
		"The pile starter case carries no lock, lid or audio rig")
	_check(bench.call("place_item", pile_starter), "The workbench accepts the pile starter case")
	var starter: RigidBody3D = bench.get("item") as RigidBody3D
	await _frames(30)
	_check(is_instance_valid(starter) and starter.get("opening") is BaggageOpening,
		"The workbench swaps the pile bag for the full interactive case")
	var lid: Node3D = starter.find_child("Lid", true, false) as Node3D
	var zipper: Area3D = starter.find_child("PickArea", true, false) as Area3D
	var spinner_rows: Array[MeshInstance3D] = _zipper_rows(starter)
	var closed: Quaternion = lid.quaternion
	var spinner_lock: BaggageLock = zipper.owner as BaggageLock
	var spinner_start: Vector3 = _zipper_end(starter, spinner_lock, false)
	var spinner_end: Vector3 = _zipper_end(starter, spinner_lock, true)
	_check(spinner_start.z < -0.30 and spinner_end.z > 0.30 and spinner_start.x < -0.14
		and spinner_end.x < -0.14, "The spinner zipper wraps around all three unhinged sides")

	player.position = Vector3(0.85, 0.05, 0)
	player.velocity = Vector3.ZERO
	_check(zipper.get_collision_layer_value(4), "Placing the case on the mat enables its zipper target")
	_aim(camera, zipper.global_position)
	interaction.call("operate_baggage")
	world.call("set_paused", true)
	_check(not interaction.call("is_dragging"), "Pausing releases the grabbed mechanism")
	world.call("set_paused", false)
	interaction.call("operate_baggage")
	interaction.call("interact")
	_check(interaction.get("held_item") == null, "A case cannot be picked up while its zipper is grabbed")
	await _frames(30)
	_check(lid.quaternion.is_equal_approx(closed), "Holding the zipper still does not unlock it")
	var zipper_start: Vector3 = zipper.global_position
	_drag_zipper(interaction, camera, zipper, 0.0, 0.35)
	_release(interaction)
	_check(zipper.global_position.distance_to(zipper_start) > 0.06 and lid.quaternion.is_equal_approx(closed),
		"A partial pull moves the zipper and leaves the case closed")
	_check(_rows_at_progress(spinner_rows, 0.25, 0.45), "Both rows split at the partially pulled slider")
	await _frames(2)
	_aim(camera, zipper.global_position)
	interaction.call("operate_baggage")
	_drag_zipper(interaction, camera, zipper, 0.35, 0.12)
	_check(_rows_at_progress(spinner_rows, 0.04, 0.22), "Dragging backward joins the teeth again")
	_drag_zipper(interaction, camera, zipper, 0.12, 0.35)
	_drag_zipper(interaction, camera, zipper, 0.35, 1.0)
	var released_pose: Transform3D = _zipper_pose_relative_to(zipper, starter)
	_release(interaction)
	await _frames(115)
	_check(lid.quaternion.is_equal_approx(closed), "Unzipping the spinner does not lift its lid")
	await _exercise_lid_grip(interaction, camera, starter, lid, closed)
	_check(_zipper_pose_relative_to(zipper, starter).is_equal_approx(released_pose),
		"The spinner's zipper stays on the body seam while the lid swings sideways")
	_check(_rows_at_progress(spinner_rows, 0.99, 1.0), "Both rows stay fully apart while the lid is open")
	_check(absf(starter.to_local(spinner_lock.slider.global_position).y - (spinner_end.y - 0.0105)) < 0.002,
		"The spinner slider stays seated on the lower zipper tape")
	_check(_zipper_pose_relative_to(zipper, starter).is_equal_approx(released_pose),
		"The spinner's zipper stays on the body seam with the lid fully open")

	_aim(camera, starter.global_position + Vector3.UP * 0.12)
	interaction.call("interact")
	_check(interaction.get("held_item") == null, "An open case cannot be picked up")
	_move_lid(interaction, camera, starter, 0.0)
	await _frames(10)
	_check(_rows_at_progress(spinner_rows, 0.05, 0.95) and not zipper.get_collision_layer_value(4),
		"The slider reconnects the seam before the zipper can be grabbed again")
	await _frames(23)
	_check(lid.quaternion.is_equal_approx(closed) and zipper.get_collision_layer_value(4)
		and zipper.global_position.is_equal_approx(zipper_start),
		"Closing restores the original lid and zipper positions")
	_check(_rows_at_progress(spinner_rows, 0.0, 0.01), "Closing reconnects the spinner's zipper teeth")
	if bench.get("item") == starter:
		starter.emit_signal(&"picked_up")
	starter.queue_free()
	await _frames(3)

	var metal: RigidBody3D = world.get_node("Baggage/LooseMetal")
	metal = _place_fixture(bench, metal)
	await _frames(12)
	var metal_lid: Node3D = metal.find_child("Lid", true, false) as Node3D
	var catches: MeshInstance3D = metal.find_child("LatchCatches", true, false) as MeshInstance3D
	_check(catches != null and catches.get_parent() == metal_lid,
		"The two latch catches move with the metal lid")
	var metal_closed: Quaternion = metal_lid.quaternion
	var latches: Array[Node] = metal.find_children("PickArea", "Area3D", true, false)
	_aim(camera, (latches[0] as Area3D).global_position)
	var latch: Area3D = latches[0] as Area3D
	var lever: Node3D = latch.owner.find_child("Lever", true, false) as Node3D
	var lever_closed: Quaternion = lever.quaternion
	interaction.call("operate_baggage")
	_check(not interaction.call("is_dragging"), "Clicking a latch does not grab the mouse")
	_release(interaction)
	await _frames(36)
	_check((latch.owner as BaggageLock).is_released() and lever_closed.angle_to(lever.quaternion) > 0.8,
		"A click flicks the lever open without any mouse motion")
	_check(metal_lid.quaternion.is_equal_approx(metal_closed), "One released latch keeps the metal case closed")
	_aim(camera, (latches[1] as Area3D).global_position)
	interaction.call("operate_baggage")
	_release(interaction)
	await _frames(120)
	_check(metal_lid.quaternion.is_equal_approx(metal_closed), "Releasing both latches keeps the metal lid shut")
	await _exercise_lid_grip(interaction, camera, metal, metal_lid, metal_closed)
	_move_lid(interaction, camera, metal, 0.0)
	await _frames(4)
	_check(lever.quaternion.is_equal_approx(lever_closed)
		and latch.get_collision_layer_value(4), "Closing the case resets the latches")
	if bench.get("item") == metal:
		metal.emit_signal(&"picked_up")
	metal.queue_free()
	await _frames(3)

	var trunk: RigidBody3D = world.get_node("Baggage/PileTrunkA")
	trunk = _place_fixture(bench, trunk)
	await _frames(12)
	var trunk_lid: Node3D = trunk.find_child("Lid", true, false) as Node3D
	var trunk_closed: Quaternion = trunk_lid.quaternion
	var trunk_opening: BaggageOpening = trunk.get("opening") as BaggageOpening
	var combination_lock: BaggageLock = trunk_opening.locks[0]
	var dial_at_rest: Quaternion = combination_lock.dials[0].quaternion
	_aim(camera, trunk.global_position + Vector3.UP * 0.15)
	var inspect: InputEventAction = InputEventAction.new()
	inspect.action = &"inspect_baggage"
	inspect.pressed = true
	root.push_input(inspect, true)
	await _frames(25)
	_check(player.call("is_inspecting"), "The trunk enters workbench inspection through the input action")
	var digits: Array[Vector2] = []
	for target: Area3D in combination_lock.targets:
		digits.append(camera.unproject_position(target.global_position))
	digits.sort_custom(func(left: Vector2, right: Vector2) -> bool: return left.x < right.x)
	_click_inspection(digits[0])
	_check(combination_lock.dials[0].quaternion.is_equal_approx(dial_at_rest),
		"The left dial begins its rotation without snapping")
	await _frames(5)
	var angle: float = dial_at_rest.angle_to(combination_lock.dials[0].quaternion)
	_check(angle > 0.03 and angle < TAU / 10.0, "The left dial turns visibly between detents")
	for turn: int in range(9):
		_click_inspection(digits[0])
	await _frames(18)
	_check(combination_lock.dials[0].quaternion.is_equal_approx(dial_at_rest),
		"Ten clicks on the left dial return it to zero even during a turn")
	for dial_index: int in range(digits.size()):
		for turn: int in range(dial_index + 1):
			_click_inspection(digits[dial_index])
		if dial_index == 1:
			await _frames(14)
			_check(trunk_lid.quaternion.is_equal_approx(trunk_closed) and not combination_lock.is_released(),
				"The incomplete code 120 keeps the trunk closed")
	await _frames(34)
	_check(combination_lock.is_released(), "Reading 123 from left to right releases the trunk lock")
	var lid_angle: float = trunk_closed.angle_to(trunk_lid.quaternion)
	_check(lid_angle > 0.02 and lid_angle < 0.07,
		"The unlocked trunk lid softly pops ajar (%.1f degrees)" % rad_to_deg(lid_angle))
	# Leave the dials and aim at the newly available lid before sampling its hint.
	var motion: InputEventMouseMotion = InputEventMouseMotion.new()
	motion.position = camera.unproject_position(trunk_opening.lid_grip.global_position)
	root.push_input(motion, true)
	await _frames(3)
	var action: Label = world.get_node("%HUD").get_node("%Action")
	_check(action.text.contains("Lock opened"), "Inspection confirms that the trunk lock opened (%s)" % action.text)
	player.call("_end_inspection", false)
	await _exercise_lid_grip(interaction, camera, trunk, trunk_lid, trunk_closed)
	_move_lid(interaction, camera, trunk, 0.0)
	await _frames(4)
	_check(trunk_lid.quaternion.is_equal_approx(trunk_closed) and combination_lock.targets[0].get_collision_layer_value(4)
		and combination_lock.dials[0].quaternion.is_equal_approx(dial_at_rest),
		"Closing the trunk restores its combination lock")
	if bench.get("item") == trunk:
		trunk.emit_signal(&"picked_up")
	trunk.queue_free()
	await _frames(3)

	for bag_name: String in ["PinkBag", "LooseDuffel"]:
		var bag: RigidBody3D = world.get_node("Baggage/" + bag_name)
		bag = _place_fixture(bench, bag)
		await _frames(12)
		var bag_lid: Node3D = bag.find_child("Lid", true, false) as Node3D
		var bag_closed: Quaternion = bag_lid.quaternion
		var pull: Area3D = bag.find_child("PickArea", true, false) as Area3D
		var lock: BaggageLock = pull.owner as BaggageLock
		var route_start: Vector3 = _zipper_end(bag, lock, false)
		var route_end: Vector3 = _zipper_end(bag, lock, true)
		if bag_name == "PinkBag":
			_check(route_start.x > 0.24 and route_end.x < -0.24 and route_start.z > 0.06
				and route_end.z > 0.06, "The duck bag zipper reaches the rear of both sides")
		else:
			_check(route_start.x > 0.24 and route_end.x < -0.24 and absf(route_start.z) < 0.003
				and absf(route_end.z) < 0.003, "The duffel zipper lies between the top flaps from end to end")
		var rows: Array[MeshInstance3D] = _zipper_rows(bag)
		var pull_start: Transform3D = pull.global_transform
		_aim(camera, pull.global_position)
		interaction.call("operate_baggage")
		_drag_zipper(interaction, camera, pull, 0.0, 1.0)
		var bag_released_pose: Transform3D = _zipper_pose_relative_to(pull, bag)
		_release(interaction)
		await _frames(120)
		_check(bag_lid.quaternion.is_equal_approx(bag_closed), "Unzipping %s leaves its lid shut" % bag_name)
		await _exercise_lid_grip(interaction, camera, bag, bag_lid, bag_closed)
		_check(_rows_at_progress(rows, 0.99, 1.0), "%s opens both rows of zipper teeth" % bag_name)
		if bag_name == "PinkBag":
			_check(_zipper_pose_relative_to(pull, bag).is_equal_approx(bag_released_pose),
				"The duck bag's zipper stays on the body seam with the lid fully open")
			_check(absf(bag.to_local(lock.slider.global_position).y - (route_end.y - 0.0105)) < 0.002,
				"The duck bag slider stays seated on the lower zipper tape")
		else:
			var tape_end: Vector3 = Vector3(-0.2483, 0.115, -0.179)
			_check(bag_lid.to_local(lock.slider.global_position).distance_to(tape_end) < 0.002,
				"The duffel slider stays seated on the rear flap's zipper tape")
		_move_lid(interaction, camera, bag, 0.0)
		await _frames(35)
		if bag_name == "LooseDuffel":
			var front_grip: Area3D = bag.find_child("FrontFlapGrip", true, false) as Area3D
			_check(front_grip != null, "TravelDuffel has a grabbable front flap")
			if front_grip != null:
				_aim(camera, pull.global_position)
				interaction.call("operate_baggage")
				_drag_zipper(interaction, camera, pull, 0.0, 1.0)
				_release(interaction)
				await _frames(120)
				_aim(camera, front_grip.global_position)
				interaction.call("operate_baggage")
				_check(interaction.call("is_dragging"), "TravelDuffel front flap can be grabbed after unlocking")
				var front_ray: RayCast3D = interaction.get("lock_ray") as RayCast3D
				_aim_held_point(interaction, camera, bag, front_grip, front_grip.to_local(front_ray.get_collision_point()), 1.0)
				_release(interaction)
				_check(bag_closed.angle_to(bag_lid.quaternion) > 1.0, "Pulling the front flap opens TravelDuffel fully")
				await _frames(2)
				_aim(camera, front_grip.global_position)
				interaction.call("operate_baggage")
				front_ray = interaction.get("lock_ray") as RayCast3D
				var front_local: Vector3 = front_grip.to_local(front_ray.get_collision_point())
				_aim_held_point(interaction, camera, bag, front_grip, front_local, 0.5)
				_aim_held_point(interaction, camera, bag, front_grip, front_local, 0.0)
				_release(interaction)
				await _frames(35)
		_check(pull.global_transform.is_equal_approx(pull_start) and pull.get_collision_layer_value(4),
			"Closing %s restores the zipper's starting pose and interaction" % bag_name)
		_check(_rows_at_progress(rows, 0.0, 0.01), "Closing %s reconnects both rows" % bag_name)
		if bag_name == "LooseDuffel":
			var slot_marker: Marker3D = bench.get("slot") as Marker3D
			bag.get("compartment").call("on_undocked")
			await _frames(2)
			var can_put: bool = bag.call("can_place", slot_marker.global_transform)
			if not can_put:
				var q := PhysicsShapeQueryParameters3D.new()
				q.shape = (bag.get("collision") as CollisionShape3D).shape
				q.transform = slot_marker.global_transform * (bag.get("collision") as CollisionShape3D).transform
				q.collision_mask = 7
				q.exclude = [bag.get_rid()]
				q.margin = 0.008
				print("DEBUG can_place hits: ", bag.get_world_3d().direct_space_state.intersect_shape(q, 4))
			_check(can_put, "Live TravelDuffel can be placed back on the workbench slot")
		if bench.get("item") == bag:
			bag.emit_signal(&"picked_up")
		bag.queue_free()
		await _frames(3)
	world.queue_free()
	await process_frame
	print("BAGGAGE OPENING: %s" % ("PASS" if _failures == 0 else "FAIL"))
	quit(int(_failures > 0))


## Sends a click through the player's inspection input at a projected dial position.
func _click_inspection(pointer: Vector2) -> void:
	var click: InputEventMouseButton = InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.position = pointer
	click.pressed = true
	root.push_input(click, true)
	click.pressed = false
	root.push_input(click, true)


## Checks the grip through the same ray and mouse route as the player uses.
func _exercise_lid_grip(interaction: RayCast3D, camera: Camera3D, bag: Node3D,
		lid: Node3D, closed: Quaternion) -> void:
	var grip: Area3D = bag.find_child("LidGrip", true, false) as Area3D
	_check(grip != null, "%s has a grabbable lid" % bag.name)
	if grip == null:
		return
	_aim(camera, grip.global_position)
	interaction.call("operate_baggage")
	_check(interaction.call("is_dragging"), "%s lid can be grabbed after unlocking" % bag.name)
	var ray: RayCast3D = interaction.get("lock_ray") as RayCast3D
	var held_point: Vector3 = grip.to_local(ray.get_collision_point())
	var resting_pose: Quaternion = lid.quaternion
	await _frames(8)
	_check(lid.quaternion.is_equal_approx(resting_pose), "%s lid stays still under a stationary grip" % bag.name)
	_aim_held_point(interaction, camera, bag, grip, held_point, 0.375)
	_release(interaction)
	var partial: Quaternion = lid.quaternion
	await _frames(8)
	_check(closed.angle_to(partial) > 0.1 and lid.quaternion.is_equal_approx(partial),
		"%s lid stops partway on release" % bag.name)
	_move_lid(interaction, camera, bag, 1.0)
	_check(partial.angle_to(lid.quaternion) > 0.25 and closed.angle_to(lid.quaternion) > 1.0,
		"%s can be grabbed again and opened fully" % bag.name)
	await _frames(2)


## Grabs the edge and aims along the hinge arc to the desired pose.
func _move_lid(interaction: RayCast3D, camera: Camera3D, bag: Node3D, progress: float) -> void:
	var grip: Area3D = bag.find_child("LidGrip", true, false) as Area3D
	if grip == null:
		return
	_aim(camera, grip.global_position)
	interaction.call("operate_baggage")
	var ray: RayCast3D = interaction.get("lock_ray") as RayCast3D
	_aim_held_point(interaction, camera, bag, grip, grip.to_local(ray.get_collision_point()), progress)
	_release(interaction)


## Aims at the place where the clicked point should be at the given pose.
func _aim_held_point(interaction: RayCast3D, camera: Camera3D, bag: Node3D,
		grip: Area3D, local_point: Vector3, progress: float) -> void:
	var opening: BaggageOpening = bag.get("opening") as BaggageOpening
	var player: AnimationPlayer = opening.lid_animation
	var previous_time: float = player.current_animation_position
	player.seek(player.get_animation(&"Open").length * progress, true)
	var expected: Vector3 = grip.to_global(local_point)
	player.seek(previous_time, true)
	_aim(camera, expected)
	interaction.call("update_lid_grip")
	_check(grip.to_global(local_point).distance_to(expected) < 0.012,
		"%s holds the same point at the reticle" % bag.name)


## Finds the two modelled rows on the production baggage scene.
func _zipper_rows(bag: Node3D) -> Array[MeshInstance3D]:
	var rows: Array[MeshInstance3D] = []
	for row: Node in bag.find_children("Zipper*Row", "MeshInstance3D", true, false):
		rows.append(row as MeshInstance3D)
	return rows


## Checks both edges of the seam receive the same progress from the mechanism.
func _rows_at_progress(rows: Array[MeshInstance3D], low: float, high: float) -> bool:
	if rows.size() != 2:
		return false
	for row: MeshInstance3D in rows:
		var progress: Variant = row.get_instance_shader_parameter(&"unzip_progress")
		if not progress is float or progress < low or progress > high:
			return false
	return rows[0].get_instance_shader_parameter(&"unzip_progress") == rows[1].get_instance_shader_parameter(&"unzip_progress")


## Docks a pile bag and returns the full interactive scene the workbench swapped in.
func _place_fixture(bench: StaticBody3D, bag: RigidBody3D) -> RigidBody3D:
	_check(bench.call("place_item", bag), "The workbench accepts %s" % bag.name)
	return bench.get("item") as RigidBody3D


func _aim(camera: Camera3D, target: Vector3) -> void:
	camera.look_at(target)


func _zipper_pose_relative_to(target: Area3D, part: Node3D) -> Transform3D:
	return part.global_transform.affine_inverse() * target.global_transform


## Measures the actual Godot curve endpoints relative to the luggage body.
func _zipper_end(bag: Node3D, lock: BaggageLock, at_end: bool) -> Vector3:
	var distance: float = lock.drag_path.get_baked_length() if at_end else 0.0
	return bag.to_local(lock.to_global(lock.drag_path.sample_baked(distance)))


func _drag_zipper(interaction: RayCast3D, camera: Camera3D, target: Area3D, start: float, end: float) -> void:
	if not interaction.has_method("drag_baggage"):
		return
	var lock: Node3D = target.owner as Node3D
	var curve: Curve3D = lock.get("drag_path") as Curve3D
	var length: float = curve.get_baked_length()
	var previous: Vector2 = camera.unproject_position(lock.to_global(curve.sample_baked(start * length)))
	for step: int in range(1, 51):
		var progress: float = lerpf(start, end, float(step) / 50.0)
		var next: Vector2 = camera.unproject_position(lock.to_global(curve.sample_baked(progress * length)))
		interaction.call("drag_baggage", (next - previous) * 1.035, camera)
		previous = next


func _release(interaction: RayCast3D) -> void:
	if interaction.has_method("release_baggage"):
		interaction.call("release_baggage")


func _frames(count: int) -> void:
	for frame: int in range(count):
		await physics_frame


func _check(condition: bool, message: String) -> void:
	if condition:
		print("PASS: " + message)
	else:
		_failures += 1
		printerr("FAIL: " + message)
