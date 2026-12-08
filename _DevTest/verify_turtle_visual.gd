extends SceneTree

## Visual verification for the redesigned BaggageTurtle model, parabolic flight, and tight stacking.

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var root_node: Node3D = Node3D.new()
	root.add_child(root_node)
	current_scene = root_node

	var env: WorldEnvironment = WorldEnvironment.new()
	var environment: Environment = Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.76, 0.80, 0.84)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.85, 0.88, 0.92)
	environment.ambient_light_energy = 0.8
	env.environment = environment
	root_node.add_child(env)

	var sun: DirectionalLight3D = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42.0, 35.0, 0.0)
	sun.light_energy = 1.4
	sun.shadow_enabled = true
	root_node.add_child(sun)

	var floor_mesh: MeshInstance3D = MeshInstance3D.new()
	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(10.0, 10.0)
	floor_mesh.mesh = plane
	var floor_mat: StandardMaterial3D = StandardMaterial3D.new()
	floor_mat.albedo_color = Color(0.45, 0.44, 0.42)
	floor_mesh.material_override = floor_mat
	root_node.add_child(floor_mesh)

	var turtle_scene: PackedScene = load("res://scenes/automation/baggage_turtle.tscn") as PackedScene
	var turtle: BaggageTurtle = turtle_scene.instantiate() as BaggageTurtle
	root_node.add_child(turtle)
	turtle.set_installed(true)
	turtle.global_position = Vector3.ZERO

	var cam: Camera3D = Camera3D.new()
	root_node.add_child(cam)
	cam.position = Vector3(1.15, 0.85, -1.35)
	cam.look_at(Vector3(0.0, 0.30, 0.0))
	cam.current = true

	var directives: Node = root.get_node_or_null("Directives")
	if directives != null:
		var owned: Dictionary = directives.get("owned_equipment")
		owned[&"turtle_capacity_3"] = true

	await process_frame
	await process_frame
	await _save_shot("res://_DevTest/screenshots/turtle_v2_front.png")

	# Now test funny parabolic flight & tight stacking with 4 different real bags
	cam.position = Vector3(2.2, 1.35, -2.1)
	cam.look_at(Vector3(0.4, 0.55, 0.2))

	var bag_paths: Array[String] = [
		"res://scenes/items/metal_case.tscn",
		"res://scenes/items/travel_duffel.tscn",
		"res://scenes/items/spinner_suitcase.tscn",
		"res://scenes/items/duck_bag.tscn",
	]
	var bag_colors: Array[Color] = [
		Color(0.32, 0.22, 0.16),
		Color(0.78, 0.25, 0.22),
		Color(0.85, 0.50, 0.30),
		Color(0.45, 0.32, 0.72),
	]
	for i: int in range(bag_paths.size()):
		var scene: PackedScene = load(bag_paths[i]) as PackedScene
		var bag: BaggageBase = scene.instantiate() as BaggageBase
		bag.bag_color = bag_colors[i]
		root_node.add_child(bag)
		bag.global_position = Vector3(2.4 + float(i) * 0.25, 0.2, 1.8)
		turtle.load_bag(bag, float(i) * 0.11)

	await create_timer(0.38).timeout
	await _save_shot("res://_DevTest/screenshots/turtle_v2_midair.png")

	await create_timer(0.95).timeout
	cam.position = Vector3(1.45, 0.95, -1.65)
	cam.look_at(Vector3(0.0, 0.65, 0.0))
	await process_frame
	await _save_shot("res://_DevTest/screenshots/turtle_v2_stacked.png")

	print("VERIFY_TURTLE_VISUAL: OK")
	quit(0)


func _save_shot(path: String) -> void:
	await process_frame
	var img: Image = root.get_texture().get_image()
	img.save_png(path)
