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

	await create_timer(0.4).timeout
	var bag: RigidBody3D = (load(SUITCASE_SCENE_PATH) as PackedScene).instantiate() as RigidBody3D
	world.add_child(bag)
	conveyor.place_item(bag, nozzle)
	conveyor.set_physics_process(false)
	await create_timer(0.2).timeout

	conveyor.set_physics_process(true)
	await create_timer(0.08).timeout
	conveyor.set_physics_process(false)
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://_DevTest/screenshots/culprit_0_before.png")

	# Check EVERY visible GeometryInstance3D with cast_shadow != OFF in the ENTIRE world
	# whose world AABB intersects the segment from BayLightFront to VacuumOutlet!
	var p0: Vector3 = bay_front.global_position
	var p1: Vector3 = Vector3(-2.5, 1.18, 1.65)
	var culprits: Array[Node] = []
	for node: Node in world.find_children("*", "GeometryInstance3D", true, false):
		var gi: GeometryInstance3D = node as GeometryInstance3D
		if not gi.is_visible_in_tree() or gi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			continue
		var aabb: AABB = gi.get_aabb()
		if aabb.size == Vector3.ZERO:
			continue
		var world_aabb: AABB = gi.global_transform * aabb
		if world_aabb.intersects_segment(p0, p1):
			print("SEGMENT HIT: ", gi.get_path(), " world_aabb=", world_aabb)
			culprits.append(gi)
		else:
			# Also check expanded AABB (within 0.45m of segment) for PCSS light_size=0.6!
			var expanded: AABB = world_aabb.grow(0.45)
			if expanded.intersects_segment(p0, p1):
				print("NEAR SEGMENT (PCSS): ", gi.get_path(), " center=", world_aabb.get_center(), " size=", world_aabb.size)

	# Hide bag and capture
	bag.visible = false
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://_DevTest/screenshots/culprit_1_bag_hidden.png")
	bag.visible = true

	# Hide ALL other luggage in scene and capture
	for l: Node in world.get_tree().get_nodes_in_group(&"luggage"):
		if l != bag and l is Node3D:
			(l as Node3D).visible = false
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://_DevTest/screenshots/culprit_2_other_luggage_hidden.png")

	quit(0)
