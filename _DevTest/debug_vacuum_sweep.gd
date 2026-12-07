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

	var bag: RigidBody3D = (load(SUITCASE_SCENE_PATH) as PackedScene).instantiate() as RigidBody3D
	world.add_child(bag)
	conveyor.place_item(bag, nozzle)
	conveyor.set_physics_process(false)

	var step_idx: int = 0
	for dist: float in [0.15, 0.45, 0.75, 1.00, 1.15]:
		var slot = conveyor._positions[0]
		slot.distance = dist - 0.001
		conveyor._physics_process(0.0002)
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://_DevTest/screenshots/vac_sweep_%d_d%.2f.png" % [step_idx, dist])
		print("Captured d=%.2f shadow_suppressed=%s scale=%s pos=%s" % [dist, slot.shadow_suppressed, bag.scale, bag.global_position])
		step_idx += 1

	quit(0)
