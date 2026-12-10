extends SceneTree

func _initialize() -> void:
	_run.call_deferred()


func _dump_tree(node: Node, indent: String = "") -> void:
	var extra: String = ""
	if node is AnimationPlayer:
		extra = " anims=" + str((node as AnimationPlayer).get_animation_list())
	elif node is MeshInstance3D:
		extra = " mesh"
	print(indent + node.name + " (" + node.get_class() + ")" + extra)
	for child: Node in node.get_children():
		_dump_tree(child, indent + "  ")


func _run() -> void:
	var glb: PackedScene = load("res://assets/3d/equipment/sorting_tube/sorting_tube.glb")
	if glb != null:
		var inst: Node = glb.instantiate()
		print("=== sorting_tube.glb hierarchy ===")
		_dump_tree(inst)
		inst.queue_free()

	root.size = Vector2i(1280, 720)
	var scene: PackedScene = load("res://scenes/world/main.tscn")
	var world: Node3D = scene.instantiate()
	root.add_child(world)
	current_scene = world

	for i in range(15):
		await process_frame

	var bench: StaticBody3D = world.get_node("Hangar/%Workbench")
	var green_tube: SortingTube = bench.get_node("GreenSortingTube")
	var red_tube: SortingTube = bench.get_node("RedSortingTube")
	var player: CharacterBody3D = world.get_node("Player")
	var camera: Camera3D = player.get_node("%Camera3D")
	player.set_physics_process(false)

	# Focus camera cleanly onto both sorting tubes & organizer tray (matching user concept angle)
	var focus_center: Vector3 = (green_tube.global_position + red_tube.global_position) * 0.5 + Vector3(0, 0.18, -0.05)
	var cam_pos: Vector3 = focus_center + Vector3(-0.42, 0.48, 0.0)
	camera.global_position = cam_pos
	camera.look_at(focus_center, Vector3.UP)

	for i in range(10):
		await process_frame

	# 1. Both closed (idle state)
	var img_closed: Image = root.get_texture().get_image()
	if img_closed != null:
		img_closed.save_png(ProjectSettings.globalize_path("res://_DevTest/screenshots/sorting_tubes_closed.png"))
		print("Saved: _DevTest/screenshots/sorting_tubes_closed.png")

	# 2. Item high above tubes (should NOT trigger early!)
	var item_scene: PackedScene = load("res://scenes/items/find_item.tscn")
	var item: FindItem = item_scene.instantiate()
	item.item_data = FindItemRegistry.get_item_data(&"toy_duck")
	world.add_child(item)
	item.freeze = true
	item.global_position = green_tube.global_position + Vector3(0.0, 0.42, 0.024)
	for i in range(15):
		await process_frame
	assert(not green_tube.is_iris_open() and not red_tube.is_iris_open(), "Irises must stay closed when item is high above!")

	# 3. Bring item close to GreenSortingTube aperture (y = +0.23 above origin -> ~4cm above bezel)
	item.global_position = green_tube.global_position + Vector3(-0.02, 0.23, 0.024)
	for i in range(25):
		await process_frame

	var img_green_open: Image = root.get_texture().get_image()
	if img_green_open != null:
		img_green_open.save_png(ProjectSettings.globalize_path("res://_DevTest/screenshots/sorting_tubes_green_open.png"))
		print("Saved: _DevTest/screenshots/sorting_tubes_green_open.png")
	assert(green_tube.is_iris_open() and not red_tube.is_iris_open(), "Only green iris should open!")

	# 4. Slide item right onto the midline between tubes: MUST never open both!
	var mid_pos: Vector3 = (green_tube.get_aperture_center() + red_tube.get_aperture_center()) * 0.5 + Vector3(0, 0.04, 0)
	item.global_position = mid_pos
	for i in range(20):
		await process_frame
	assert(not (green_tube.is_iris_open() and red_tube.is_iris_open()), "Two irises must NEVER be open simultaneously!")

	# 5. Move item over RedSortingTube aperture: green closes, red opens!
	item.global_position = red_tube.global_position + Vector3(0.02, 0.23, 0.024)
	for i in range(25):
		await process_frame

	var img_red_open: Image = root.get_texture().get_image()
	if img_red_open != null:
		img_red_open.save_png(ProjectSettings.globalize_path("res://_DevTest/screenshots/sorting_tubes_red_open.png"))
		print("Saved: _DevTest/screenshots/sorting_tubes_red_open.png")

	# 5b. Steep top-down closeup looking straight down the open hollow Red shaft
	camera.global_position = red_tube.get_aperture_center() + Vector3(-0.08, 0.42, 0.04)
	camera.look_at(red_tube.get_aperture_center() + Vector3(0, -0.35, 0), Vector3.UP)
	for i in range(8):
		await process_frame
	var img_top_down: Image = root.get_texture().get_image()
	if img_top_down != null:
		img_top_down.save_png(ProjectSettings.globalize_path("res://_DevTest/screenshots/sorting_tubes_hollow_topdown.png"))
		print("Saved: _DevTest/screenshots/sorting_tubes_hollow_topdown.png")

	# 5c. Low under-bench view showing both pipes descending all the way into the hangar floor
	var bench_mid: Vector3 = (green_tube.global_position + red_tube.global_position) * 0.5
	camera.global_position = bench_mid + Vector3(-0.85, -0.35, 0.15)
	camera.look_at(bench_mid + Vector3(0, -0.38, 0), Vector3.UP)
	for i in range(8):
		await process_frame
	var img_under: Image = root.get_texture().get_image()
	if img_under != null:
		img_under.save_png(ProjectSettings.globalize_path("res://_DevTest/screenshots/sorting_tubes_under_bench.png"))
		print("Saved: _DevTest/screenshots/sorting_tubes_under_bench.png")

	# Verify state assertions
	assert(not green_tube.is_iris_open(), "Green tube iris should close after item moves away!")
	assert(red_tube.is_iris_open(), "Red tube iris should open when item is held near it!")

	# 4. Move item away, test aim hover + suction
	item.global_position = Vector3(0, 5, 0)
	for i in range(20):
		await process_frame
	assert(not red_tube.is_iris_open(), "Red tube iris should close when item moves far away!")

	green_tube.set_aim_hovered(true)
	assert(green_tube.is_iris_open(), "Green tube iris should open on aim hover!")
	green_tube.set_aim_hovered(false)
	assert(not green_tube.is_iris_open(), "Green tube iris should close when aim hover ends!")

	var sorted_events: Array = []
	red_tube.item_sorted.connect(func(id: StringName, ok: bool) -> void: sorted_events.append([id, ok]))
	item.global_position = red_tube.global_position + Vector3(0, 0.35, 0.024)
	assert(red_tube.suck_item(item), "suck_item should accept valid FindItem!")
	assert(red_tube.is_iris_open(), "Red tube iris should stay open during suction!")
	for i in range(40):
		await process_frame
	assert(sorted_events.size() == 1, "item_sorted signal should fire once after suction!")
	assert(not red_tube.is_iris_open(), "Red tube iris should close after suction completes!")
	print("All assertions passed: proximity, aim hover, suction, item_sorted=", sorted_events)

	world.queue_free()
	await process_frame
	quit.call_deferred(0)
