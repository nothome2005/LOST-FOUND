extends SceneTree

const MAIN_SCENE_PATH: String = "res://scenes/world/main.tscn"
const SUITCASE_SCENE_PATH: String = "res://scenes/items/spinner_suitcase.tscn"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var packed: PackedScene = load(MAIN_SCENE_PATH)
	var world: Node3D = packed.instantiate()
	root.add_child(world)
	current_scene = world

	var economy: DirectiveEconomy = world.get_node("/root/Directives") as DirectiveEconomy
	economy.set_equipment_available(true)
	economy.balance = 50000
	for id: StringName in [&"turtle", &"conveyor", &"fast_motor", &"scanner", &"flipper", &"vacuum", &"opener", &"confiscator", &"chute", &"laser_cutter", &"hydraulic_cutters"]:
		economy.purchase_equipment(id)
	world.get_node("SortingOperation/VacuumOutlet").visible = true

	var player: CharacterBody3D = world.get_node("Player")
	var cam: Camera3D = player.get_node("%Camera3D")
	world.get_node("%HUD").visible = false
	player.global_position = Vector3(-0.2, 0.0, 2.2)
	cam.global_position = Vector3(-0.2, 1.35, 2.2)
	cam.look_at(Vector3(-2.5, 1.05, 1.45), Vector3.UP)

	var conveyor: SortingConveyor = world.get_node("SortingOperation/Conveyor") as SortingConveyor
	var nozzle: Marker3D = world.get_node("SortingOperation/VacuumOutlet/VacuumNozzle") as Marker3D
	var bay_front: SpotLight3D = world.get_node("Hangar/Lighting/BayLightFront") as SpotLight3D

	var bag: RigidBody3D = (load(SUITCASE_SCENE_PATH) as PackedScene).instantiate() as RigidBody3D
	world.add_child(bag)
	conveyor.place_item(bag, nozzle)
	await create_timer(0.15).timeout
	conveyor.set_physics_process(false)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://_DevTest/screenshots/vac_test_A_with_bag.png")

	print("Bag global_pos=", bag.global_position, " scale=", bag.scale)
	# Print every object between BayLightFront (0, 3.95, 2.3) and VacuumOutlet (-2.5, 1.18, 1.5)
	var space: PhysicsDirectSpaceState3D = world.get_world_3d().direct_space_state
	var q: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(bay_front.global_position, Vector3(-2.5, 1.18, 1.55))
	var hit: Dictionary = space.intersect_ray(q)
	print("Ray from BayLightFront to VacuumOutlet hit: ", hit)

	# Print all bags in the scene and their positions!
	for b: Node in world.get_tree().get_nodes_in_group(&"luggage"):
		if b is Node3D and b.visible:
			var p: Vector3 = (b as Node3D).global_position
			if p.y > 0.6 and p.distance_to(Vector3(-2.5, 1.18, 1.55)) < 4.0:
				print("NEARBY BAG: ", b.name, " pos=", p, " scale=", (b as Node3D).scale)

	# Test hiding ONLY `bag`
	bag.visible = false
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://_DevTest/screenshots/vac_test_B_bag_hidden.png")

	# Test showing `bag` again, and setting BayLightFront light_size = 0.0
	bag.visible = true
	bay_front.light_size = 0.0
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://_DevTest/screenshots/vac_test_C_lightsize0.png")

	# Test setting shadow_bias and light_size on BayLightFront
	bay_front.light_size = 0.15
	bay_front.shadow_blur = 1.0
	bay_front.shadow_normal_bias = 1.5
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://_DevTest/screenshots/vac_test_D_tuned.png")

	quit(0)
