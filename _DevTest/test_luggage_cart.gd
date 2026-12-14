extends SceneTree

func _init() -> void:
	call_deferred(&"_run")


func _run() -> void:
	var cart_scene: PackedScene = load("res://scenes/world/luggage_cart.tscn") as PackedScene
	assert(cart_scene != null, "luggage_cart.tscn must load")
	var cart: LuggageCart = cart_scene.instantiate() as LuggageCart
	assert(cart != null, "LuggageCart must instantiate")
	root.add_child(cart)
	await process_frame

	assert(cart.get_capacity() == 4, "Cart should have 4 slots")
	assert(cart.get_bag_count() == 0, "Cart should start empty")

	var spinner_scene: PackedScene = load("res://scenes/items/spinner_suitcase.tscn") as PackedScene
	var duck_scene: PackedScene = load("res://scenes/items/duck_bag.tscn") as PackedScene
	var bags: Array[RigidBody3D] = []
	for i: int in range(5):
		var b: RigidBody3D = (spinner_scene if i % 2 == 0 else duck_scene).instantiate() as RigidBody3D
		root.add_child(b)
		bags.append(b)
	await process_frame

	for i: int in range(4):
		assert(cart.can_accept_bag(bags[i]), "Should accept bag %d" % i)
		assert(cart.load_bag(bags[i]), "load_bag should succeed for bag %d" % i)
	assert(cart.get_bag_count() == 4, "Cart should have 4 bags")
	assert(cart.is_full(), "Cart should report full")
	assert(not cart.can_accept_bag(bags[4]), "5th bag must be rejected when full")

	var anchor := Marker3D.new()
	root.add_child(anchor)
	(bags[1] as BaggageBase).pick_up(anchor)
	await process_frame
	assert(cart.get_bag_count() == 3, "Picking up a bag from cart should free slot")
	assert(cart.can_accept_bag(bags[4]), "Cart should accept 5th bag after freeing slot")

	var player_scene: PackedScene = load("res://scenes/player/player.tscn") as PackedScene
	var player: CharacterBody3D = player_scene.instantiate() as CharacterBody3D
	root.add_child(player)
	await process_frame

	assert(cart.start_push(player), "start_push should succeed")
	assert(cart.is_pushed(), "cart should be pushed")
	cart.stop_push()
	assert(not cart.is_pushed(), "cart should stop being pushed")

	# Also verify main.tscn instantiates cleanly with LuggageCart inside
	var main_scene: PackedScene = load("res://scenes/world/main.tscn") as PackedScene
	assert(main_scene != null, "main.tscn must load")
	var main_inst: Node = main_scene.instantiate()
	assert(main_inst != null, "main.tscn must instantiate")
	var main_cart: Node = main_inst.get_node_or_null("LuggageCart")
	assert(main_cart != null and main_cart is LuggageCart, "main.tscn must contain LuggageCart")
	main_inst.free()

	print("TEST_LUGGAGE_CART_PASSED")
	quit(0)
