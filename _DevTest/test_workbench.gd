extends SceneTree

var failures: int = 0
var _inspection_cursor: StringName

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
	var packed: PackedScene = load("res://scenes/world/main.tscn")
	var world: Node3D = packed.instantiate()
	root.add_child(world)
	current_scene = world
	await _frames(30)
	var player: CharacterBody3D = world.get_node("Player")
	var camera: Camera3D = player.get_node("%Camera3D")
	var interaction: RayCast3D = player.get_node("%Interaction")
	if interaction.has_signal("inspection_cursor_changed"):
		interaction.connect("inspection_cursor_changed", _record_inspection_cursor)
	var bag: RigidBody3D = world.get_node("Baggage/StarterCase")
	var hangar: Node3D = world.get_node("Hangar")
	var bench: StaticBody3D = hangar.get_node("%Workbench")
	var mat: CollisionShape3D = bench.get_node("MatCollision")
	player.position = Vector3(0, 0.05, 2.2)
	player.velocity = Vector3.ZERO
	camera.look_at(bag.global_position + Vector3(0, 0.15, 0))
	await _frames(5)
	interaction.call("interact")
	await _frames(20)
	player.position = Vector3(0.2, 0.05, 0.6)
	camera.look_at(Vector3(2.65, 0.91, 0.3))
	await _frames(5)
	interaction.call("interact")
	await _frames(30)
	_check(interaction.get("held_item") == null, "Workbench accepts carried luggage")
	bag = bench.get("item") as RigidBody3D
	_check(is_instance_valid(bag) and bag.get("opening") != null,
		"The workbench swaps the pile bag for the full interactive case")
	var mat_center: Vector3 = mat.global_position
	var mat_shape: BoxShape3D = mat.shape as BoxShape3D
	var resting_point: Vector3 = mat_center + Vector3.UP * (mat_shape.size.y * 0.5)
	_check(bag.global_position.distance_to(resting_point) < 0.01, "Bag snaps to the dedicated mat position, not the crosshair")
	_check((-bag.global_basis.z).dot(Vector3.LEFT) > 0.999, "Bag faces the operator regardless of approach angle")
	_check(bag.freeze, "Docked bag stays fixed instead of falling or sliding")
	var pose: Transform3D = bag.global_transform
	bag.apply_central_impulse(Vector3(10, 4, 0))
	await _frames(20)
	_check(bag.global_transform.is_equal_approx(pose), "Physics impulses cannot dislodge docked luggage")
	camera.look_at(bag.global_position + Vector3.UP * 0.12)
	var view_before: Transform3D = camera.transform
	var inspect: InputEventKey = InputEventKey.new()
	inspect.physical_keycode = KEY_F
	inspect.pressed = true
	player.call("_unhandled_input", inspect)
	await _frames(24)
	_check(player.has_method("is_inspecting") and player.call("is_inspecting")
		and not camera.transform.is_equal_approx(view_before), "Inspecting docked luggage moves to a fixed view")
	await _exercise_pointer(player, camera, bag)
	var leave: InputEventKey = InputEventKey.new()
	leave.physical_keycode = KEY_ESCAPE
	leave.pressed = true
	player.call("_unhandled_input", leave)
	await _frames(24)
	_check(not paused and not player.call("is_inspecting") and camera.transform.is_equal_approx(view_before),
		"Escape leaves inspection and restores the walking view")
	_check(_inspection_cursor == &"", "Leaving inspection clears the custom cursor")
	var second: RigidBody3D = world.get_node("Baggage/LooseMetal")
	player.position = Vector3(0.2, 0.05, -2.2)
	player.velocity = Vector3.ZERO
	camera.look_at(second.global_position + Vector3(0, 0.12, 0))
	await _frames(5)
	interaction.call("interact")
	await _frames(20)
	player.position = Vector3(0, 0.05, 0)
	camera.look_at(Vector3(2.65, 0.91, 0.65))
	await _frames(5)
	interaction.call("interact")
	await _frames(20)
	_check(is_instance_valid(interaction.get("held_item")) and interaction.get("held_item") != bag,
		"Occupied workbench refuses a second suitcase, including at the edge")
	var second_path: String = "Baggage/" + str(interaction.get("held_item").name)
	camera.look_at(Vector3(0, 0, -1.35))
	interaction.call("interact")
	_check(interaction.get("held_item") == null, "The inspection fixture has free hands")
	bag.queue_free()
	player.position = Vector3(0.85, 0.05, 0)
	player.velocity = Vector3.ZERO
	await _frames(3)
	for path: String in [second_path, "Baggage/PileTrunkA"]:
		var fixture: RigidBody3D = world.get_node(path)
		_check(bench.call("place_item", fixture), "%s fits the inspection mat" % path)
		fixture = bench.get("item") as RigidBody3D
		await _frames(3)
		camera.look_at(fixture.global_position + Vector3.UP * 0.12)
		player.call("_unhandled_input", inspect)
		await _frames(24)
		_check(player.call("is_inspecting"), "%s enters the inspection view" % fixture.name)
		var opening: BaggageOpening = fixture.get("opening") as BaggageOpening
		for lock: BaggageLock in opening.locks:
			for index: int in range(lock.targets.size()):
				var turns: int = 1 if lock.dials.is_empty() else lock.combination[index]
				var pointer: Vector2 = camera.unproject_position(lock.targets[index].global_position)
				_move_pointer(player, pointer, Vector2.ZERO)
				var expected: StringName = &"latch" if lock.dials.is_empty() else &"dial"
				_check(_inspection_cursor == expected, "Hovering %s shows its own cursor" % expected)
				for turn: int in range(turns):
					_click(player, pointer, true)
					if turn == 0:
						var pressed: StringName = &"latch_held" if expected == &"latch" else &"dial_held"
						_check(_inspection_cursor == pressed, "Pressing %s shows the hand operating it" % expected)
					_click(player, pointer, false)
				_check(_inspection_cursor != &"latch_held" and _inspection_cursor != &"dial_held",
					"Releasing the mouse restores hover feedback")
		await _frames(35)
		_check(opening.can_grab_lid(opening.lid_grip), "%s unlocks through cursor clicks" % fixture.name)
		world.call("set_paused", true)
		_check(not player.call("is_inspecting"), "Pausing restores first-person mode")
		_check(_inspection_cursor == &"", "Pausing clears the custom cursor")
		world.call("set_paused", false)
		fixture.queue_free()
		await _frames(3)
	world.queue_free()
	await process_frame
	print("WORKBENCH TESTS: %s" % ("PASS" if failures == 0 else "FAIL"))
	quit.call_deferred(0 if failures == 0 else 1)


## Sends cursor events through the same player input handler used on the workbench.
func _exercise_pointer(player: CharacterBody3D, camera: Camera3D, bag: RigidBody3D) -> void:
	var opening: BaggageOpening = bag.get("opening") as BaggageOpening
	var lock: BaggageLock = opening.locks[0]
	var view: Transform3D = camera.transform
	var target: Area3D = lock.targets[0]
	_move_pointer(player, Vector2.ZERO, Vector2.ZERO)
	_check(_inspection_cursor == &"pointer", "Empty space shows the inspection pointer")
	var zipper_pointer: Vector2 = camera.unproject_position(target.global_position)
	_move_pointer(player, zipper_pointer, Vector2.ZERO)
	_check(_inspection_cursor == &"zipper", "Hovering the zipper shows its pull cursor")
	_click(player, zipper_pointer, true)
	_move_pointer(player, Vector2.ZERO, Vector2.ZERO)
	_check(_inspection_cursor == &"zipper_held", "The held zipper cursor survives leaving the hitbox")
	var curve: Curve3D = lock.drag_path
	var length: float = curve.get_baked_length()
	var previous: Vector2 = camera.unproject_position(lock.slider.global_position)
	var pick_offset: Vector2 = camera.unproject_position(target.global_position) - previous
	for index: int in range(1, 91):
		var sample: Vector3 = lock.to_global(curve.sample_baked(length * float(index) / 90.0))
		var pointer: Vector2 = camera.unproject_position(sample)
		_move_pointer(player, pointer + pick_offset, pointer - previous)
		previous = pointer
	_click(player, previous + pick_offset, false)
	_check(lock.is_released(), "The free cursor opens the entire zipper from the inspection view")
	_move_pointer(player, Vector2.ZERO, Vector2.ZERO)
	_check(_inspection_cursor == &"pointer", "Releasing the zipper restores hover feedback")
	await _frames(3)
	var grip: Area3D = opening.lid_grip
	var closed: Transform3D = grip.global_transform
	var lid_pointer: Vector2 = camera.unproject_position(grip.global_position)
	_move_pointer(player, lid_pointer, Vector2.ZERO)
	_check(_inspection_cursor == &"lid", "Hovering an unlocked lid shows the open hand")
	_click(player, lid_pointer, true)
	_check(_inspection_cursor == &"lid_held", "Holding a lid shows the closed hand")
	var interaction: RayCast3D = player.get_node("%Interaction")
	_check(interaction.call("is_dragging"), "Clicking off-centre on the lid grabs it")
	var ray: RayCast3D = interaction.get("lock_ray") as RayCast3D
	var held_point: Vector3 = grip.to_local(ray.get_collision_point())
	var animation: AnimationPlayer = opening.lid_animation
	animation.seek(animation.get_animation(&"Open").length * 0.45, true)
	var lifted_point: Vector3 = grip.to_global(held_point)
	animation.seek(0.0, true)
	var lifted_cursor: Vector2 = camera.unproject_position(lifted_point)
	_move_pointer(player, lifted_cursor, lifted_cursor - camera.unproject_position(closed.origin))
	_click(player, lifted_cursor, false)
	_check(not grip.global_transform.is_equal_approx(closed) and camera.transform.is_equal_approx(view)
		and grip.to_global(held_point).distance_to(lifted_point) < 0.012,
		"The lid follows the cursor while the camera stays fixed")


## Records the cursor state emitted by the real interaction ray.
func _record_inspection_cursor(cursor: StringName) -> void:
	_inspection_cursor = cursor


func _click(player: CharacterBody3D, at: Vector2, pressed: bool) -> void:
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.position = at
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	player.call("_unhandled_input", event)


func _move_pointer(player: CharacterBody3D, at: Vector2, relative: Vector2) -> void:
	var event: InputEventMouseMotion = InputEventMouseMotion.new()
	event.position = at
	event.relative = relative
	player.call("_unhandled_input", event)
