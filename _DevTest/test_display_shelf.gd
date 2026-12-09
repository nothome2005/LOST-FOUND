extends SceneTree

## Comprehensive test suite for DisplayShelf and player placement/pickup functionality.

const HANGAR_SCENE_PATH: String = "res://scenes/world/hangar.tscn"
const SHELF_SCENE_PATH: String = "res://scenes/world/display_shelf.tscn"
const FIND_ITEM_SCENE_PATH: String = "res://scenes/items/find_item.tscn"
const PLAYER_SCENE_PATH: String = "res://scenes/player/player.tscn"
const DisplayShelf = preload("res://scenes/world/display_shelf.gd")

var _failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	if not condition:
		_failures += 1
		printerr("FAIL: ", message)
	else:
		print("PASS: ", message)


func _run() -> void:
	print("--- Starting DisplayShelf Tests ---")
	await _test_shelf_standalone()
	await _test_hangar_shelf_clean()
	await _test_player_interaction_flow()
	print("--- DisplayShelf Tests Finished with %d failures ---" % _failures)
	quit(_failures)


func _test_shelf_standalone() -> void:
	print("Testing standalone DisplayShelf...")
	var packed: PackedScene = load(SHELF_SCENE_PATH)
	_check(packed != null, "display_shelf.tscn loaded successfully")
	if packed == null:
		return
	
	var shelf: DisplayShelf = packed.instantiate() as DisplayShelf
	_check(shelf != null, "display_shelf instantiated as DisplayShelf")
	root.add_child(shelf)
	
	_check(shelf.is_in_group("display_shelf"), "shelf is in group 'display_shelf'")
	_check(shelf.has_free_slot(), "shelf initially has free slots")
	_check(shelf.get_free_slots_count() == 9, "shelf initially has 9 free slots (got %d)" % shelf.get_free_slots_count())
	_check(shelf.get_placed_items().size() == 0, "shelf initially has 0 placed items")
	
	# Instantiate a FindItem properly with item_data
	var item_scene: PackedScene = load(FIND_ITEM_SCENE_PATH)
	var item: FindItem = item_scene.instantiate() as FindItem
	var cam_data = FindItemRegistry.get_item_data(&"travel_camera")
	item.item_data = cam_data
	root.add_child(item)
	
	_check(shelf.can_accept_item(item), "shelf can accept FindItem")
	
	# Test get_placement_for
	var test_hit: Vector3 = shelf.global_position + Vector3(0.0, 1.067, 0.0) # Middle shelf
	var place_trans: Transform3D = shelf.get_placement_for(item, test_hit)
	_check(place_trans != Transform3D.IDENTITY, "placement transform returned")
	
	# Place the item
	var placed_ok: bool = shelf.place_item(item, place_trans)
	_check(placed_ok, "place_item succeeded")
	_check(shelf.get_free_slots_count() == 8, "free slots count decreased to 8 (got %d)" % shelf.get_free_slots_count())
	_check(shelf.get_placed_items().size() == 1, "placed items count is 1")
	_check(item.get_parent() == shelf.get_node("%PlacedItems"), "item reparented to PlacedItems container")
	_check(item.freeze, "placed item is frozen")
	_check(item.collision_layer == 2, "placed item collision_layer is 2")
	
	# Test picking up the item
	var dummy_anchor: Marker3D = Marker3D.new()
	root.add_child(dummy_anchor)
	item.pick_up(dummy_anchor)
	_check(shelf.get_free_slots_count() == 9, "picking up item restored free slots to 9 (got %d)" % shelf.get_free_slots_count())
	_check(shelf.get_placed_items().size() == 0, "placed items count back to 0")
	
	# Test filling all 9 slots
	var items: Array[FindItem] = []
	for i in range(9):
		var it: FindItem = item_scene.instantiate() as FindItem
		it.item_data = cam_data
		root.add_child(it)
		items.append(it)
		var trans: Transform3D = shelf.get_placement_for(it, shelf.global_position)
		var ok: bool = shelf.place_item(it, trans)
		_check(ok, "placed item %d" % i)
	
	_check(shelf.get_free_slots_count() == 0, "free slots count is 0 after 9 items")
	_check(not shelf.has_free_slot(), "has_free_slot is false when full")
	
	# 10th item should be rejected
	var extra_item: FindItem = item_scene.instantiate() as FindItem
	extra_item.item_data = cam_data
	root.add_child(extra_item)
	_check(not shelf.can_accept_item(extra_item), "10th item rejected when shelf is full")
	
	# Cleanup standalone test nodes
	dummy_anchor.queue_free()
	for it in items:
		it.queue_free()
	extra_item.queue_free()
	item.queue_free()
	shelf.queue_free()


func _test_hangar_shelf_clean() -> void:
	print("Testing hangar.tscn shelf configuration...")
	var packed: PackedScene = load(HANGAR_SCENE_PATH)
	_check(packed != null, "hangar.tscn loaded successfully")
	if packed == null:
		return
	
	var hangar: Node3D = packed.instantiate() as Node3D
	root.add_child(hangar)
	
	var shelf: DisplayShelf = hangar.get_node_or_null("Equipment/DisplayShelf") as DisplayShelf
	_check(shelf != null, "Equipment/DisplayShelf exists and is a DisplayShelf")
	if shelf != null:
		_check(shelf.get_placed_items().size() == 0, "hangar shelf has 0 pre-placed items")
		_check(shelf.get_free_slots_count() == 9, "hangar shelf has 9 available slots")
		_check(shelf.get_node_or_null("Camera") == null, "pre-placed Camera was removed")
		_check(shelf.get_node_or_null("AlarmClock") == null, "pre-placed AlarmClock was removed")
		_check(shelf.get_node_or_null("CeramicCat") == null, "pre-placed CeramicCat was removed")
		_check(shelf.get_node_or_null("ToyTrain") == null, "pre-placed ToyTrain was removed")
		_check(shelf.get_node_or_null("FoldedScarf") == null, "pre-placed FoldedScarf was removed")
		_check(shelf.get_node_or_null("TerminalSouvenir") == null, "pre-placed TerminalSouvenir was removed")
		_check(shelf.get_node_or_null("MoonLamp") == null, "pre-placed MoonLamp was removed")
	
	hangar.queue_free()


func _test_player_interaction_flow() -> void:
	print("Testing player placement and pickup interaction flow...")
	var hangar_packed: PackedScene = load(HANGAR_SCENE_PATH)
	var hangar: Node3D = hangar_packed.instantiate() as Node3D
	root.add_child(hangar)
	
	var player_packed: PackedScene = load(PLAYER_SCENE_PATH)
	var player: CharacterBody3D = player_packed.instantiate() as CharacterBody3D
	root.add_child(player)
	
	var interaction = player.get_node("%Interaction")
	var shelf: DisplayShelf = hangar.get_node("Equipment/DisplayShelf") as DisplayShelf
	
	# Spawn a find item and place it in player's hands
	var item_scene: PackedScene = load(FIND_ITEM_SCENE_PATH)
	var item: FindItem = item_scene.instantiate() as FindItem
	var clock_data = FindItemRegistry.get_item_data(&"alarm_clock")
	item.item_data = clock_data
	hangar.add_child(item)
	var feedback: Sprite3D = player.get_node_or_null("%ManualFindFeedback") as Sprite3D
	var animation: AnimationPlayer = feedback.get_node("AnimationPlayer") if feedback != null else null
	shelf.place_item(item)
	_check(feedback != null and not feedback.visible, "Non-player shelf placement leaves feedback idle")
	
	interaction.pick_up_direct(item)
	_check(interaction.held_item == item, "player is carrying FindItem")
	_check(feedback != null and feedback.visible and animation.current_animation == &"pickup", "Taking a find by hand plays the pickup strokes")
	
	# Aim from the open side of the cabinet, wherever it is mounted.
	player.global_position = shelf.to_global(Vector3(0, 0.03, -1.45))
	var camera: Camera3D = player.get_node("%Camera3D")
	camera.look_at(shelf.to_global(Vector3(0, 1.067, 0)))
	
	# Force physics and raycast updates
	await _wait_physics_frame()
	interaction.force_raycast_update()
	interaction._physics_process(0.016)
	
	var col = interaction.get_collider()
	_check(col == shelf, "player raycast collides with DisplayShelf")
	_check(interaction._can_place, "interaction allows placing on shelf (_can_place is true)")
	
	# Test placing on the shelf via interact()
	interaction.interact()
	_check(interaction.held_item == null, "item placed, player no longer holding it")
	_check(shelf.get_free_slots_count() == 8, "shelf has 8 free slots after player placement")
	_check(shelf.get_placed_items().has(item), "item is registered on shelf")
	_check(feedback != null and feedback.visible and animation.current_animation == &"exhibit", "Successful manual exhibition plays the shelf glint")
	
	# Now player looks at the placed item and picks it up
	camera.look_at(item.to_global(item.get_carry_pivot_offset()))
	await _wait_physics_frame()
	interaction.force_raycast_update()
	interaction._physics_process(0.016)
	
	var aimed = interaction.get_aimed_find_item()
	_check(aimed == item, "interaction aims at the placed item on the shelf")
	
	# Press interact to pick it back up
	interaction.interact()
	_check(interaction.held_item == item, "player picked item back up from shelf")
	_check(shelf.get_free_slots_count() == 9, "shelf slots restored to 9 after player pickup")
	await create_timer(0.65).timeout
	_check(feedback != null and not feedback.visible and not animation.is_playing(), "The shared effect is hidden and idle after playback")
	
	hangar.queue_free()
	player.queue_free()


func _wait_physics_frame() -> void:
	for i in range(3):
		await physics_frame
