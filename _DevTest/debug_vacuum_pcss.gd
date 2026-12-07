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
	player.global_position = Vector3(-0.4, 0.0, 2.0)
	cam.global_position = Vector3(-0.4, 1.32, 2.0)
	cam.look_at(Vector3(-2.5, 1.05, 1.35), Vector3.UP)

	var conveyor: SortingConveyor = world.get_node("SortingOperation/Conveyor") as SortingConveyor
	var nozzle: Marker3D = world.get_node("SortingOperation/VacuumOutlet/VacuumNozzle") as Marker3D
	var bay_front: SpotLight3D = world.get_node("Hangar/Lighting/BayLightFront") as SpotLight3D

	var bag: RigidBody3D = (load(SUITCASE_SCENE_PATH) as PackedScene).instantiate() as RigidBody3D
	world.add_child(bag)
	conveyor.place_item(bag, nozzle)
	conveyor.set_physics_process(false)

	# Move bag to d=0.45 and force cast_shadow=ON so we reproduce the exact bug
	var slot = conveyor._positions[0]
	slot.distance = 0.45
	slot.shadow_suppressed = false
	conveyor._set_luggage_cast_shadow(bag, true)
	bag.scale = Vector3.ONE
	bag.global_position = Vector3(-2.5, 0.77, 0.98)

	# Print all GeometryInstance3D meshes in bag and their world bounds!
	for child: Node in bag.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = child as MeshInstance3D
		if mi.visible and mi.mesh != null:
			var aabb: AABB = mi.global_transform * mi.mesh.get_aabb()
			if aabb.size.length() > 0.5 or aabb.get_center().distance_to(bag.global_position) > 0.5:
				print("LARGE/OFFSET MESH: ", mi.get_path(), " center=", aabb.get_center(), " size=", aabb.size, " cast_shadow=", mi.cast_shadow)

	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://_DevTest/screenshots/vac_pcss_1_size06.png")

	bay_front.light_size = 0.0
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://_DevTest/screenshots/vac_pcss_2_size00.png")

	bay_front.light_size = 0.0
	bay_front.shadow_blur = 0.5
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://_DevTest/screenshots/vac_pcss_3_blur05.png")

	print("PCSS TEST DONE")
	quit(0)
