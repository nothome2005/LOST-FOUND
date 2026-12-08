extends SceneTree

func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.size = Vector2i(1280, 800)
	var main_scene: PackedScene = load("res://scenes/world/main.tscn")
	var world: Node3D = main_scene.instantiate() as Node3D
	root.add_child(world)
	current_scene = world

	for i: int in range(15):
		await process_frame

	var hud: CanvasLayer = world.get_node("%HUD")
	var player: CharacterBody3D = world.get_node("%Player")
	var economy: DirectiveEconomy = root.get_node("/root/Directives") as DirectiveEconomy

	# Capture walking HUD showing the new [TAB TECH] app badge
	_save_shot("res://_DevTest/screenshots/tech_tree_hud_badge.png")

	# 1. Simulate pressing Tab to open the tech tree overlay
	var tab_event := InputEventKey.new()
	tab_event.physical_keycode = KEY_TAB
	tab_event.pressed = true
	root.push_input(tab_event)

	for i: int in range(30):
		await process_frame

	assert(bool(hud.call(&"is_tech_tree_open")), "Tab should open TechTreeOverlay!")
	assert(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "Mouse should be visible when TechTreeOverlay is open!")
	assert(bool(player.get("_terminal_open")), "Player movement should lock when TechTreeOverlay is open!")
	var overlay: TechTreeOverlay = hud.get_node("%TechTreeOverlay") as TechTreeOverlay

	# Capture default tree view in real 1280x800 hangar
	var turtle_card: TechTreeNode = overlay.find_child("TurtleNode", true, false) as TechTreeNode
	assert(turtle_card != null, "TurtleNode missing!")
	assert(turtle_card.get_node("%HitButton").size.is_equal_approx(turtle_card.size), "HitButton must span full card rect without inset!")
	_save_shot("res://_DevTest/screenshots/tech_tree_godot_tree.png")

	# 2. Switch to Catalog tab and capture
	var overlay_nodes: Array = overlay.find_children("*", "TechTreeNode", true, false)
	assert(overlay_nodes.size() == 23, "Expected 23 TechTreeNode instances across both tabs!")
	overlay.get_node("%TabCatalogButton").emit_signal(&"pressed")
	for i: int in range(12):
		await process_frame
	_save_shot("res://_DevTest/screenshots/tech_tree_godot_catalog.png")

	# 3. Switch back to Tree, unlock economy, buy Turtle + Conveyor + Vacuum, then select Magnetic Confiscator Arm
	overlay.get_node("%TabTreeButton").emit_signal(&"pressed")
	economy.set_equipment_available(true)
	economy.balance = 20000
	economy.balance_changed.emit(economy.balance)
	economy.record_tool_experience(&"seals_cut", 3)
	economy.purchase_equipment(&"seal_cutters")
	economy.purchase_equipment(&"turtle")
	economy.purchase_equipment(&"conveyor")
	economy.purchase_equipment(&"vacuum")
	economy.purchase_equipment(&"opener")
	overlay.call(&"_on_node_selected", &"confiscator")
	for i: int in range(14):
		await process_frame
	_save_shot("res://_DevTest/screenshots/tech_tree_godot_unlocked.png")

	# 4. Press Tab again to close and wait for exit Tween to finish
	var tab_close := InputEventKey.new()
	tab_close.physical_keycode = KEY_TAB
	tab_close.pressed = true
	root.push_input(tab_close)
	for i: int in range(25):
		await process_frame

	assert(not bool(hud.call(&"is_tech_tree_open")), "Second Tab press should close TechTreeOverlay!")
	assert(not bool(player.get("_terminal_open")), "Player movement should unlock after closing TechTreeOverlay!")

	print("TECH_TREE_VERIFICATION_PASSED")
	world.queue_free()
	await process_frame
	quit.call_deferred(0)


func _save_shot(res_path: String) -> void:
	var img: Image = root.get_texture().get_image()
	if img != null:
		img.save_png(ProjectSettings.globalize_path(res_path))
		print("Saved screenshot: " + res_path)
