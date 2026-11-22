extends SceneTree

## Renders verification screenshots of the empty DisplayShelf and item placement in the hangar.

const MAIN_SCENE_PATH: String = "res://scenes/world/main.tscn"
const FIND_ITEM_SCENE_PATH: String = "res://scenes/items/find_item.tscn"
const DisplayShelf = preload("res://scenes/world/display_shelf.gd")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var packed: PackedScene = load(MAIN_SCENE_PATH)
	var world: Node3D = packed.instantiate()
	root.add_child(world)
	current_scene = world
	
	var player: CharacterBody3D = world.get_node("Player")
	var camera: Camera3D = player.get_node("%Camera3D")
	var shelf: DisplayShelf = world.get_node("Hangar/Equipment/DisplayShelf") as DisplayShelf
	
	# Position player facing DisplayShelf in the hangar
	player.position = Vector3(1.8, 0.05, -3.85)
	player.velocity = Vector3.ZERO
	camera.look_at(Vector3(3.36, 1.1, -3.85))
	
	# Wait for rendering to settle
	await create_timer(1.0).timeout
	await RenderingServer.frame_post_draw
	
	# Capture empty shelf screenshot
	var img_empty: Image = root.get_texture().get_image()
	img_empty.save_png("res://_DevTest/screenshots/display_shelf_empty.png")
	print("Captured display_shelf_empty.png")
	
	# Now place 3 items from lost luggage on the shelf
	var item_scene: PackedScene = load(FIND_ITEM_SCENE_PATH)
	var test_ids: Array[StringName] = [&"travel_camera", &"alarm_clock", &"moon_lamp"]
	for item_id in test_ids:
		var it: FindItem = item_scene.instantiate() as FindItem
		it.item_data = FindItemRegistry.get_item_data(item_id)
		world.add_child(it)
		var trans: Transform3D = shelf.get_placement_for(it, shelf.global_position)
		shelf.place_item(it, trans)
	
	await create_timer(0.5).timeout
	await RenderingServer.frame_post_draw
	
	# Capture populated shelf screenshot
	var img_placed: Image = root.get_texture().get_image()
	img_placed.save_png("res://_DevTest/screenshots/display_shelf_with_items.png")
	print("Captured display_shelf_with_items.png")
	
	print("DisplayShelf visual review capture complete.")
	quit(0)
