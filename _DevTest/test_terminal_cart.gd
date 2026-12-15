extends SceneTree

func _init() -> void:
	call_deferred(&"_run")


func _run() -> void:
	var cart_scene: PackedScene = load("res://scenes/world/terminal_baggage_cart.tscn") as PackedScene
	assert(cart_scene != null, "terminal_baggage_cart.tscn must load")

	# 1. Verify modular expansion & Dimensions
	var cart: TerminalBaggageCart = cart_scene.instantiate() as TerminalBaggageCart
	assert(cart != null, "TerminalBaggageCart must instantiate")
	var floor_body := StaticBody3D.new()
	var floor_col := CollisionShape3D.new()
	var floor_shape := BoxShape3D.new()
	floor_shape.size = Vector3(30.0, 0.5, 30.0)
	floor_col.shape = floor_shape
	floor_col.position = Vector3(0.0, -0.25, 0.0)
	floor_body.add_child(floor_col)
	root.add_child(floor_body)
	root.add_child(cart)
	await physics_frame
	await process_frame

	assert(cart.get_bay_count() == 1, "Base cart must start with 1 bay")
	var deck_col: CollisionShape3D = cart.get_node("%DeckCollision") as CollisionShape3D
	var zone_col: CollisionShape3D = cart.get_node("%CargoZoneShape") as CollisionShape3D
	var z1: float = (deck_col.shape as BoxShape3D).size.z
	var zz1: float = (zone_col.shape as BoxShape3D).size.z

	cart.set_bay_count(2)
	var z2: float = (deck_col.shape as BoxShape3D).size.z
	var zz2: float = (zone_col.shape as BoxShape3D).size.z
	assert(is_equal_approx(z2 - z1, TerminalBaggageCart.BAY_LENGTH), "2-bay deck must grow by 1 BAY_LENGTH")
	assert(is_equal_approx(zz2 - zz1, TerminalBaggageCart.BAY_LENGTH), "2-bay cargo zone must grow by 1 BAY_LENGTH")

	cart.set_bay_count(3)
	var z3: float = (deck_col.shape as BoxShape3D).size.z
	assert(is_equal_approx(z3 - z1, TerminalBaggageCart.BAY_LENGTH * 2.0), "3-bay deck must grow by 2 BAY_LENGTH")

	# 2. Verify Directives catalog integration updates cart bay count automatically
	var economy: DirectiveEconomy = root.get_node_or_null("/root/Directives") as DirectiveEconomy
	assert(economy != null, "Directives autoload must exist")
	cart.set_bay_count(1)
	economy.balance = 1000
	assert(economy.purchase_equipment(&"cart_bay_2"), "Should be able to purchase cart_bay_2")
	assert(cart.get_bay_count() == 2, "Purchasing cart_bay_2 must upgrade cart to 2 bays")
	assert(economy.purchase_equipment(&"cart_bay_3"), "Should be able to purchase cart_bay_3 after cart_bay_2")
	assert(cart.get_bay_count() == 3, "Purchasing cart_bay_3 must upgrade cart to 3 bays")

	# 3. Verify free-form cargo stabilization & tall tower exclusion
	var spinner_scene: PackedScene = load("res://scenes/items/spinner_suitcase.tscn") as PackedScene
	var low_bag: BaggageBase = spinner_scene.instantiate() as BaggageBase
	var high_bag: BaggageBase = spinner_scene.instantiate() as BaggageBase
	root.add_child(low_bag)
	root.add_child(high_bag)
	low_bag.global_position = Vector3(0.0, 0.25, 0.0)
	high_bag.global_position = Vector3(0.0, 1.05, 0.0)
	for _i: int in range(6):
		await physics_frame

	var player_scene: PackedScene = load("res://scenes/player/player.tscn") as PackedScene
	var player: CharacterBody3D = player_scene.instantiate() as CharacterBody3D
	root.add_child(player)
	player.global_position = Vector3(0.0, 0.05, 2.0)
	await physics_frame

	assert(cart.start_push(player), "start_push must succeed")
	assert(cart.is_pushed(), "Cart must report pushed")
	assert(cart.get_pinned_count() == 1, "Only the low bag inside CargoZone must be stabilized; high tower bag stays free (got %d)" % cart.get_pinned_count())
	assert(low_bag.freeze and low_bag.freeze_mode == RigidBody3D.FREEZE_MODE_KINEMATIC, "Low bag must be kinematic-frozen while pushing")
	assert(not high_bag.freeze, "High tower bag above containment_top_y must stay dynamic")
	assert(is_equal_approx(cart.get_push_speed_scale(), 1.0), "Loaded cart must keep full player push speed scale (1.0)")

	cart.stop_push()
	assert(not cart.is_pushed(), "stop_push must release cart")
	assert(cart.get_pinned_count() == 0, "stop_push must release pinned cargo")
	assert(not low_bag.freeze, "Low bag must unfreeze when cart is released")
	assert(low_bag.get_parent() == root, "Low bag must return to original parent")

	# 4. Verify main.tscn contains TerminalBaggageCart outside yard gate
	var main_scene: PackedScene = load("res://scenes/world/main.tscn") as PackedScene
	var main_inst: Node = main_scene.instantiate()
	assert(main_inst != null, "main.tscn must instantiate")
	var world_cart: TerminalBaggageCart = main_inst.get_node_or_null("TerminalBaggageCart") as TerminalBaggageCart
	assert(world_cart != null, "main.tscn must contain TerminalBaggageCart")
	assert(world_cart.position.x > 18.0, "TerminalBaggageCart must be positioned outside the yard gate (x > 18)")
	main_inst.free()

	# 5. Visual preview of 1, 2, 3 modular bays + TechTree Catalog tab
	cart.queue_free()
	low_bag.queue_free()
	high_bag.queue_free()
	player.queue_free()
	await process_frame

	var preview_env := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.82, 0.80, 0.76)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.75, 0.72, 0.68)
	env.ambient_light_energy = 1.2
	preview_env.environment = env
	root.add_child(preview_env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42.0, -35.0, 0.0)
	sun.light_energy = 1.4
	root.add_child(sun)

	for i: int in range(3):
		var c: TerminalBaggageCart = cart_scene.instantiate() as TerminalBaggageCart
		c.default_bay_count = i + 1
		root.add_child(c)
		c.set_bay_count(i + 1)
		c.position = Vector3((float(i) - 1.0) * 1.45, 0.0, 0.0)
		c.rotation_degrees = Vector3(0.0, -32.0, 0.0)

	var cam := Camera3D.new()
	root.add_child(cam)
	cam.position = Vector3(0.15, 2.25, 4.35)
	cam.look_at(Vector3(0.0, 0.45, 0.0), Vector3.UP)
	await process_frame
	await process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var img: Image = root.get_texture().get_image()
		img.save_png("res://_DevTest/screenshots/terminal_cart_bays.png")

	# Test TechTreeOverlay catalog tab presence (after entrance animation settles)
	economy.owned_equipment.clear()
	economy.balance = 300
	var tree_scene: PackedScene = load("res://scenes/ui/tech_tree_overlay.tscn") as PackedScene
	var overlay: TechTreeOverlay = tree_scene.instantiate() as TechTreeOverlay
	root.add_child(overlay)
	await process_frame
	overlay.open()
	overlay._switch_tab(&"catalog", false)
	await create_timer(0.5).timeout
	assert(overlay.find_child("CartBay2Node", true, false) != null, "Catalog must contain CartBay2Node")
	assert(overlay.find_child("CartBay3Node", true, false) != null, "Catalog must contain CartBay3Node")
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		var ui_img: Image = root.get_texture().get_image()
		ui_img.save_png("res://_DevTest/screenshots/terminal_cart_catalog.png")

	print("TEST_TERMINAL_CART_PASSED")
	quit(0)
