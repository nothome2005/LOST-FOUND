extends SceneTree

const MAIN_SCENE_PATH: String = "res://scenes/world/main.tscn"
const FIND_ITEM_SCENE_PATH: String = "res://scenes/items/find_item.tscn"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var packed: PackedScene = load(MAIN_SCENE_PATH)
	var world: Node3D = packed.instantiate()
	root.add_child(world)
	current_scene = world

	var player: CharacterBody3D = world.get_node("Player")
	var interaction: RayCast3D = player.get_node("%Interaction")
	var workbench: Node3D = world.get_tree().get_first_node_in_group(&"workbench") as Node3D
	var item_scene: PackedScene = load(FIND_ITEM_SCENE_PATH)

	# 1. Non-soda item must NOT play fizz even when held
	var camera_item: FindItem = item_scene.instantiate() as FindItem
	camera_item.item_data = FindItemRegistry.get_item_data(&"travel_camera")
	world.add_child(camera_item)
	interaction.pick_up_direct(camera_item)
	await process_frame
	await process_frame
	var cam_fizz: AudioStreamPlayer3D = camera_item.get_node("%FizzAudio") as AudioStreamPlayer3D
	if cam_fizz.playing:
		printerr("FAIL: Non-liquid item must not play soda fizz")
		quit(1)
		return
	interaction.carry_component.release_held_item()
	camera_item.queue_free()

	# 2. Soda bottle idle in world (away from workbench) must NOT play fizz
	var cola: FindItem = item_scene.instantiate() as FindItem
	cola.item_data = FindItemRegistry.get_item_data(&"cola_bottle")
	world.add_child(cola)
	cola.global_position = Vector3(10, 1, 10)
	await process_frame
	await process_frame
	var cola_fizz: AudioStreamPlayer3D = cola.get_node("%FizzAudio") as AudioStreamPlayer3D
	if cola_fizz.playing:
		printerr("FAIL: Soda away from player/workbench must not play fizz")
		quit(1)
		return

	# 3. Soda held in hands MUST play fizz
	interaction.pick_up_direct(cola)
	await process_frame
	await process_frame
	print("Held cola_fizz.playing=", cola_fizz.playing)
	if not cola_fizz.playing:
		printerr("FAIL: Soda held in hands must play fizz")
		quit(1)
		return

	# 4. Soda placed on workbench staging area when NOT inspecting must stop fizz
	interaction.carry_component.release_held_item()
	cola.place(Transform3D(Basis.IDENTITY, workbench.global_position + Vector3(0.0, 0.95, 0.45)))
	await process_frame
	await process_frame
	print("Workbench (not inspecting) cola_fizz.playing=", cola_fizz.playing)
	if cola_fizz.playing:
		printerr("FAIL: Soda on workbench must not play fizz when not inspecting")
		quit(1)
		return

	# 5. Dock a real suitcase on workbench, enter inspection mode, and verify fizz plays
	var suitcase_scene: PackedScene = load("res://scenes/items/spinner_suitcase.tscn")
	var suitcase: RigidBody3D = suitcase_scene.instantiate() as RigidBody3D
	world.add_child(suitcase)
	var docked_ok: bool = bool(workbench.call("place_item", suitcase))
	player.set(&"_in_inspection_view", true)
	player.set(&"_inspection_item", suitcase)
	await process_frame
	await process_frame
	print("docked_ok=", docked_ok, " is_inspecting=", player.call("is_inspecting"), " dist=", cola.global_position.distance_to(workbench.global_position), " cola_fizz.playing=", cola_fizz.playing)
	if not cola_fizz.playing:
		printerr("FAIL: Soda on workbench must play fizz during workbench inspection")
		quit(1)
		return

	# 6. Exiting inspection stops fizz again
	player.call("_end_inspection", false)
	await process_frame
	await process_frame
	print("Workbench (after exit) cola_fizz.playing=", cola_fizz.playing)
	if cola_fizz.playing:
		printerr("FAIL: Soda fizz must stop when exiting inspection")
		quit(1)
		return

	print("VERIFY SODA FIZZ PASSED")
	quit(0)
