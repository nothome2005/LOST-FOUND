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

	# Print EVERY GeometryInstance3D in bag (including visible=false, shadow_only, etc.)
	for child: Node in bag.find_children("*", "GeometryInstance3D", true, false):
		var gi: GeometryInstance3D = child as GeometryInstance3D
		print("BAG GI: ", bag.get_path_to(gi), " vis=", gi.visible, " vis_tree=", gi.is_visible_in_tree(), " cast=", gi.cast_shadow, " scale=", gi.global_basis.get_scale(), " pos=", gi.global_position, " aabb=", gi.get_aabb())

	# Put bag at d=1.15
	var slot = conveyor._positions[0]
	slot.distance = 1.149
	conveyor._physics_process(0.0002)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img_on: Image = root.get_texture().get_image()
	# Sample average brightness of X-RAY yellow panel & conveyor rail (around pixel 960, 350 and 600, 450)
	# Test turning OFF cast_shadow on ONE child at a time to find the EXACT mesh!
	conveyor._set_luggage_cast_shadow(bag, false)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var img_off: Image = root.get_texture().get_image()

	var base_diff: float = _diff(img_on, img_off)
	print("Total shadow diff (ALL ON vs ALL OFF): %.4f" % base_diff)

	for child: Node in bag.find_children("*", "GeometryInstance3D", true, false):
		var gi: GeometryInstance3D = child as GeometryInstance3D
		if not gi.is_visible_in_tree():
			continue
		gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		var img_one: Image = root.get_texture().get_image()
		var d: float = _diff(img_one, img_off)
		if d > 0.0005:
			print("CASTER: ", bag.get_path_to(gi), " diff=%.5f" % d)
		gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	quit(0)


func _diff(a: Image, b: Image) -> float:
	var w: int = a.get_width()
	var h: int = a.get_height()
	var total: float = 0.0
	var count: int = 0
	for y: int in range(150, h - 150, 8):
		for x: int in range(450, w - 150, 8):
			var ca: Color = a.get_pixel(x, y)
			var cb: Color = b.get_pixel(x, y)
			total += absf(ca.r - cb.r) + absf(ca.g - cb.g) + absf(ca.b - cb.b)
			count += 1
	return total / float(maxi(1, count))
