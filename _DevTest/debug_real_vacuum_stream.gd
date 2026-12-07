extends SceneTree

const MAIN_SCENE_PATH: String = "res://scenes/world/main.tscn"


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var packed: PackedScene = load(MAIN_SCENE_PATH)
	var world: Node3D = packed.instantiate()
	root.add_child(world)
	current_scene = world

	# Trigger aircraft arrival and buy ALL upgrades just like the user's screenshot
	var landing: Node = world.get_node("LandingSequence")
	var op: Node = world.get_node("SortingOperation")
	var aircraft: An225Mriya = op.get(&"aircraft") as An225Mriya
	aircraft.reveal()
	aircraft.is_ramp_open = true
	aircraft.cargo_accessible = true
	landing.emit_signal(&"sequence_finished")
	op.call(&"_on_aircraft_unloaded")

	var economy: DirectiveEconomy = world.get_node("/root/Directives") as DirectiveEconomy
	economy.set_equipment_available(true)
	economy.balance = 50000
	for id: StringName in [&"turtle", &"conveyor", &"fast_motor", &"scanner", &"flipper", &"vacuum", &"opener", &"confiscator", &"chute", &"laser_cutter", &"hydraulic_cutters"]:
		economy.purchase_equipment(id)

	var player: CharacterBody3D = world.get_node("Player")
	var cam: Camera3D = player.get_node("%Camera3D")
	world.get_node("%HUD").visible = false
	# Exact camera angle from user's screenshot looking closely at VacuumOutlet!
	player.global_position = Vector3(-0.3, 0.0, 1.55)
	cam.global_position = Vector3(-0.3, 1.35, 1.55)
	cam.look_at(Vector3(-2.5, 1.05, 1.40), Vector3.UP)

	var conveyor: SortingConveyor = world.get_node("SortingOperation/Conveyor") as SortingConveyor

	# Wait until the first real bag from GroundVacuum enters SortingConveyor
	var waited: float = 0.0
	while conveyor._positions.is_empty() and waited < 10.0:
		await physics_frame
		waited += 1.0 / 60.0

	print("First real vacuum bag entered conveyor at t=%.2fs! Capturing 8 frames..." % waited)
	for i: int in range(8):
		await RenderingServer.frame_post_draw
		var pos_info: String = ""
		for s in conveyor._positions:
			if is_instance_valid(s.luggage):
				pos_info += "[%s d=%.2f sup=%s sc=%.2f] " % [s.luggage.name, s.distance, s.shadow_suppressed, s.luggage.scale.x]
		print("Frame %d: %s" % [i, pos_info])
		root.get_texture().get_image().save_png("res://_DevTest/screenshots/real_vac_%02d.png" % i)
		await create_timer(0.05).timeout

	quit(0)
