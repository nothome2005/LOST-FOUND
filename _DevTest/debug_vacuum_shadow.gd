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
	var vac_outlet: Node3D = world.get_node("SortingOperation/VacuumOutlet") as Node3D
	vac_outlet.visible = true

	var player: CharacterBody3D = world.get_node("Player")
	var cam: Camera3D = player.get_node("%Camera3D")
	var hud: CanvasLayer = world.get_node("%HUD")
	hud.visible = false

	# Position camera looking directly at VacuumOutlet (-2.5, 1.1, 1.7) from inside hangar
	player.global_position = Vector3(-0.2, 0.0, 2.2)
	cam.global_position = Vector3(-0.2, 1.35, 2.2)
	cam.look_at(Vector3(-2.5, 1.05, 1.45), Vector3.UP)

	var conveyor: SortingConveyor = world.get_node("SortingOperation/Conveyor") as SortingConveyor
	var nozzle: Marker3D = world.get_node("SortingOperation/VacuumOutlet/VacuumNozzle") as Marker3D
	var sun: DirectionalLight3D = world.get_node("Hangar/Lighting/Sun") as DirectionalLight3D
	var bay_front: SpotLight3D = world.get_node("Hangar/Lighting/BayLightFront") as SpotLight3D

	await create_timer(0.4).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://_DevTest/screenshots/vac_0_empty.png")

	# Spawn bag at VacuumNozzle and freeze conveyor so we capture the exact moment
	var bag: RigidBody3D = (load(SUITCASE_SCENE_PATH) as PackedScene).instantiate() as RigidBody3D
	world.add_child(bag)
	conveyor.place_item(bag, nozzle)
	conveyor.set_physics_process(false)
	await create_timer(0.2).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://_DevTest/screenshots/vac_1_bag_at_nozzle.png")

	# Print all shadow-casting lights in the scene
	for l: Node in world.find_children("*", "Light3D", true, false):
		var light: Light3D = l as Light3D
		if light.visible and light.shadow_enabled:
			print("SHADOW LIGHT: ", light.get_path(), " pos=", light.global_position, " dir=", -light.global_basis.z)

	# Advance bag slightly (distance = 0.25)
	conveyor.set_physics_process(true)
	await create_timer(0.08).timeout
	conveyor.set_physics_process(false)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://_DevTest/screenshots/vac_2_bag_emerging.png")

	# Now test with BayLightFront shadow OFF
	bay_front.shadow_enabled = false
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://_DevTest/screenshots/vac_3_no_bayfront_shadow.png")

	# Now test with BayLightFront shadow ON and Sun shadow OFF
	bay_front.shadow_enabled = true
	sun.shadow_enabled = false
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://_DevTest/screenshots/vac_4_no_sun_shadow.png")

	print("VAC DEBUG DONE")
	quit(0)
