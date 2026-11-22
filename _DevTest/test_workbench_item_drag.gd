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
	print("--- Running Workbench Item Drag & Repacking Test ---")
	var packed: PackedScene = load("res://scenes/world/main.tscn")
	var world: Node3D = packed.instantiate()
	root.add_child(world)
	current_scene = world
	await _frames(25)
	
	var player: CharacterBody3D = world.get_node("Player")
	var camera: Camera3D = player.get_node("%Camera3D")
	var interaction: RayCast3D = player.get_node("%Interaction")
	var bag: RigidBody3D = world.get_node("Baggage/StarterCase")
	var hangar: Node3D = world.get_node("Hangar")
	var bench: StaticBody3D = hangar.get_node("%Workbench")
	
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
	_check(bag != null, "Suitcase successfully docked on workbench")
	
	var comp: BaggageCompartment = bag.call("get_compartment") as BaggageCompartment
	_check(comp != null, "Docked suitcase has BaggageCompartment")
	_check(not comp.contents_data.is_generated, "Contents ungenerated before opening")
	
	# Enter inspection mode
	camera.look_at(bag.global_position + Vector3.UP * 0.12)
	var inspect: InputEventKey = InputEventKey.new()
	inspect.physical_keycode = KEY_F
	inspect.pressed = true
	player.call("_unhandled_input", inspect)
	await _frames(25)
	_check(player.call("is_inspecting"), "Player entered workbench inspection view")
	
	# Unlock and open the suitcase
	seed(2026)
	var opening: BaggageOpening = bag.get("opening") as BaggageOpening
	for lock: BaggageLock in opening.locks:
		lock._finish_release()
	opening._set_lid_progress(1.0) # Fully open lid
	await _frames(10)
	
	_check(comp.contents_data.is_generated, "Suitcase populated contents on first opening")
	var item_count: int = comp.live_items.size()
	_check(item_count >= 1, "Suitcase has live items inside on the table (got %d)" % item_count)
	
	# Pick the first item
	var item_ids: Array = comp.live_items.keys()
	var test_id: StringName = item_ids[0]
	var test_item: FindItem = comp.live_items[test_id] as FindItem
	_check(is_instance_valid(test_item), "Target FindItem is valid")
	
	# Aim cursor at the item and grab it with LMB
	var item_screen_pos: Vector2 = camera.unproject_position(test_item.global_position + Vector3.UP * 0.02)
	_click(player, item_screen_pos, true)
	await _frames(3)
	
	_check(interaction.call("is_dragging"), "Mouse LMB successfully grabbed the item inside the suitcase")
	
	# Drag the item out onto the real staging tray next to the suitcase.
	var tray: CollisionShape3D = bench.get_node("StagingTray")
	var table_outside_pos: Vector3 = tray.global_position
	table_outside_pos.y = bag.global_position.y + 0.04
	var outside_screen_pos: Vector2 = camera.unproject_position(table_outside_pos)
	_move_pointer(player, outside_screen_pos, outside_screen_pos - item_screen_pos)
	await _frames(5)
	
	# Release mouse LMB (drop outside)
	_click(player, outside_screen_pos, false)
	await _frames(5)
	
	_check(not interaction.call("is_dragging"), "Released drag on table")
	_check(comp.contents_data.find_record(test_id).is_removed,
		"Item is now recorded as REMOVED (taken out) in contents data")
	_check(not comp.live_items.has(test_id), "Item removed from compartment live items list")
	_check(not bag.is_ancestor_of(test_item), "Item reparented outside suitcase")
	_check(test_item.get_parent() == bench, "Item lands in the workbench staging tray")
	
	# Move the staged item into the removable bin using the same inspection pointer.
	var new_item_screen_pos: Vector2 = camera.unproject_position(test_item.to_global(test_item.get_carry_pivot_offset()))
	_click(player, new_item_screen_pos, true)
	await _frames(3)
	_check(interaction.call("is_dragging"), "Grabbed the removed item from workbench table")
	var bin: RigidBody3D = bench.get("intake_bin")
	var bin_aim: Vector3 = bin.global_position
	bin_aim.y = bag.global_position.y + 0.04
	var bin_screen_pos: Vector2 = camera.unproject_position(bin_aim)
	_move_pointer(player, bin_screen_pos, bin_screen_pos - new_item_screen_pos)
	_click(player, bin_screen_pos, false)
	await _frames(5)
	_check(test_item.get_parent() == bin.get_node("%Contents"), "Inspection drag places the find inside the bin")

	# Repack directly from the bin and keep the original item record.
	new_item_screen_pos = camera.unproject_position(test_item.to_global(test_item.get_carry_pivot_offset()))
	_click(player, new_item_screen_pos, true)
	await _frames(3)
	_check(interaction.call("is_dragging"), "The find can be lifted from the bin in inspection")
	
	# Drag back into suitcase center
	var bag_inside_pos: Vector3 = bag.global_position + comp.compartment_offset
	var inside_screen_pos: Vector2 = camera.unproject_position(bag_inside_pos)
	_move_pointer(player, inside_screen_pos, inside_screen_pos - new_item_screen_pos)
	await _frames(5)
	
	# Release inside suitcase
	_click(player, inside_screen_pos, false)
	await _frames(5)
	
	_check(not comp.contents_data.find_record(test_id).is_removed,
		"Item marked as PUT BACK inside suitcase")
	_check(comp.live_items.has(test_id), "Item registered back in compartment live items")
	_check(comp.is_point_inside(test_item.global_position), "Item is physically positioned inside compartment")
	
	world.queue_free()
	await _frames(2)
	print("--- Workbench Item Drag Tests Complete: %s (Failures: %d) ---" % [
		"PASS" if failures == 0 else "FAIL", failures
	])
	quit.call_deferred(0 if failures == 0 else 1)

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
