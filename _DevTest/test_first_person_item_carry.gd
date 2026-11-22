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
	print("--- Running First-Person Item Carry & Cursor Tests ---")
	var packed: PackedScene = load("res://scenes/world/main.tscn")
	var world: Node3D = packed.instantiate()
	root.add_child(world)
	current_scene = world
	await _frames(25)
	
	var player: CharacterBody3D = world.get_node("Player")
	var camera: Camera3D = player.get_node("%Camera3D")
	var interaction: RayCast3D = player.get_node("%Interaction")
	var carry_anchor: Marker3D = player.get_node("%CarryAnchor")
	var bag: RigidBody3D = world.get_node("Baggage/StarterCase")
	var hangar: Node3D = world.get_node("Hangar")
	var bench: StaticBody3D = hangar.get_node("%Workbench")
	
	if interaction.has_signal("inspection_cursor_changed"):
		interaction.connect("inspection_cursor_changed", func(c: StringName) -> void:
			_inspection_cursor = c
		)
	
	# Move player to bag, pick it up
	player.position = Vector3(0, 0.05, 2.2)
	player.velocity = Vector3.ZERO
	camera.look_at(bag.global_position + Vector3(0, 0.15, 0))
	await _frames(5)
	interaction.call("interact")
	await _frames(20)
	
	# Place on workbench
	player.position = Vector3(0.2, 0.05, 0.6)
	camera.look_at(Vector3(2.65, 0.91, 0.3))
	await _frames(5)
	interaction.call("interact")
	await _frames(25)
	
	bag = bench.get("item") as RigidBody3D
	_check(bag != null, "Suitcase docked on workbench")
	var comp: BaggageCompartment = bag.call("get_compartment") as BaggageCompartment
	_check(comp != null, "Suitcase has compartment")
	
	# Enter inspection mode
	camera.look_at(bag.global_position + Vector3.UP * 0.12)
	var inspect: InputEventKey = InputEventKey.new()
	inspect.physical_keycode = KEY_F
	inspect.pressed = true
	player.call("_unhandled_input", inspect)
	await _frames(25)
	_check(player.call("is_inspecting"), "Player entered inspection mode")
	
	# Unlock and open lid
	var opening: BaggageOpening = bag.get("opening") as BaggageOpening
	for lock: BaggageLock in opening.locks:
		lock._finish_release()
	opening._set_lid_progress(1.0)
	await _frames(10)
	
	var item_count: int = comp.live_items.size()
	_check(item_count >= 1, "Suitcase has items inside (count: %d)" % item_count)
	
	var test_id: StringName = comp.live_items.keys()[0]
	var test_item: FindItem = comp.live_items[test_id] as FindItem
	_check(is_instance_valid(test_item), "Target FindItem is valid")
	
	# --- 1. Test inspection cursor change on hover ---
	var item_screen_pos: Vector2 = camera.unproject_position(test_item.global_position + Vector3.UP * 0.02)
	_move_pointer(player, item_screen_pos)
	await _frames(3)
	_check(_inspection_cursor == &"lid", "Cursor changes to open hand ('lid') when hovering over item (got: %s)" % _inspection_cursor)
	
	# --- 2. Test inspection cursor change while dragging ---
	_click(player, item_screen_pos, true)
	await _frames(3)
	_check(_inspection_cursor == &"lid_held", "Cursor changes to gripping hand ('lid_held') while dragging item (got: %s)" % _inspection_cursor)
	
	# Release drag back
	_click(player, item_screen_pos, false)
	await _frames(3)
	_check(_inspection_cursor == &"lid", "Cursor restores to hover state after release (got: %s)" % _inspection_cursor)
	
	# --- 3. Test taking item with E in inspection mode ---
	_move_pointer(player, item_screen_pos)
	await _frames(3)
	var interact_key: InputEventAction = InputEventAction.new()
	interact_key.action = &"interact"
	interact_key.pressed = true
	player.call("_unhandled_input", interact_key)
	await _frames(15)
	
	_check(not player.call("is_inspecting"), "Pressing E on item automatically exits inspection mode")
	_check(interaction.held_item == test_item, "Item is now held in player's hands")
	_check(test_item.get_parent() == carry_anchor, "Item is parented to carry_anchor while carried")
	_check(test_item.freeze, "Held item is frozen for physics")
	_check(test_item.collision_layer == 0, "Held item collision layer disabled while carried")
	
	# Verify carry anchor position does not block center crosshair
	_check(carry_anchor.position.x > 0.05, "Carried item is offset to the side (X=%f) so crosshair is clear" % carry_anchor.position.x)
	
	# --- 4. Test placing item on floor ---
	# Turn player to look down at floor away from workbench
	player.position = Vector3(0.5, 0.05, 0.5)
	camera.rotation = Vector3(-1.1, 0.0, 0.0) # Look down at floor
	await _frames(10)
	
	var can_place_check: bool = interaction.get("_can_place")
	_check(can_place_check, "Ray confirms placement on floor surface")
	
	# Press E to place
	interaction.call("interact")
	await _frames(5)
	
	_check(interaction.held_item == null, "Player hands are now free after placing item")
	_check(test_item.get_parent() != carry_anchor, "CRITICAL: Item is reparented AWAY from carry_anchor!")
	_check(test_item.get_parent() == world or test_item.get_parent().is_in_group("world") or test_item.get_parent() == world.get_node("Hangar") or test_item.get_parent() == world.get_node("Baggage"),
		"Item is parented to world scene (parent: %s)" % test_item.get_parent().name)
	_check(test_item.freeze, "Placed item is frozen on floor")
	_check(test_item.collision_layer == 2, "Placed item collision layer restored to 2")
	
	# Verify item stays in place when player turns camera (not pinned to camera!)
	var floor_pos: Vector3 = test_item.global_position
	camera.rotation = Vector3(0.0, 1.5, 0.0) # Turn head sideways
	await _frames(5)
	_check(test_item.global_position.distance_to(floor_pos) < 0.001,
		"CRITICAL: Item remains stationary on floor when camera turns (NOT pinned to screen!)")
	
	# --- 5. Test first-person focus highlight on placed item ---
	camera.look_at(test_item.global_position + Vector3.UP * 0.02)
	await _frames(5)
	var aimed: FindItem = interaction.call("get_aimed_find_item")
	_check(aimed == test_item, "First-person ray detects placed item on floor")
	var focus_target: Node = interaction.get("_last_focus")
	_check(focus_target == test_item, "Focus highlight targets the placed item in first person")
	
	# --- 6. Test picking item back up from floor ---
	interaction.call("interact")
	await _frames(5)
	_check(interaction.held_item == test_item, "Picked item back up from floor")
	
	# --- 7. Test placing item back inside open suitcase from first person ---
	player.position = Vector3(2.0, 0.05, 0.3)
	camera.look_at(bag.global_position + comp.compartment_offset)
	await _frames(10)
	
	var can_place_in_bag: bool = interaction.get("_can_place")
	_check(can_place_in_bag, "Player can place item back into suitcase compartment")
	
	interaction.call("interact")
	await _frames(10)
	
	_check(interaction.held_item == null, "Hands free after placing into bag")
	_check(test_item.get_parent() == comp, "Item reparented to BaggageCompartment")
	_check(comp.live_items.has(test_id), "Item registered back in compartment live items")
	_check(not comp.contents_data.find_record(test_id).is_removed, "Item marked as not removed in contents data")
	_check(comp.is_point_inside(test_item.global_position), "Item physically rests inside compartment cavity")
	
	# --- 8. Test throwing item with throw_item ---
	# Pick it up again
	camera.look_at(test_item.global_position + Vector3.UP * 0.02)
	await _frames(5)
	interaction.call("interact")
	await _frames(5)
	_check(interaction.held_item == test_item, "Picked up item to throw")
	
	camera.rotation = Vector3(0.1, 0.0, 0.0) # Look forward
	interaction.call("throw_item")
	await _frames(5)
	
	_check(interaction.held_item == null, "Hands free after throwing")
	_check(test_item.get_parent() != carry_anchor, "Thrown item reparented away from carry_anchor")
	_check(not test_item.freeze, "Thrown item is unfrozen (physics enabled)")
	_check(test_item.linear_velocity.length() > 1.0, "Thrown item has forward velocity (speed: %f)" % test_item.linear_velocity.length())
	
	world.queue_free()
	await _frames(2)
	print("--- First-Person Item Carry Tests Complete: %s (Failures: %d) ---" % [
		"PASS" if failures == 0 else "FAIL", failures
	])
	quit(0 if failures == 0 else 1)

func _move_pointer(player: CharacterBody3D, at: Vector2) -> void:
	var event: InputEventMouseMotion = InputEventMouseMotion.new()
	event.position = at
	player.call("_unhandled_input", event)

func _click(player: CharacterBody3D, at: Vector2, pressed: bool) -> void:
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.position = at
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	player.call("_unhandled_input", event)
