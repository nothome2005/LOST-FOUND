extends SceneTree

## Covers atomic purchases through the real shift economy.
func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var directives: Node = root.get_node("Directives")
	if not directives.has_method("purchase_equipment"):
		_fail("The shift economy has no equipment purchase entry point.")
		return
	var source: PackedScene = load("res://scenes/ui/terminal_pc_ui.tscn") as PackedScene
	var terminal: CanvasLayer = source.instantiate() as CanvasLayer
	root.add_child(terminal)
	var catalog: TabContainer = terminal.get("shop_catalog") as TabContainer
	var notice: Label = terminal.get("shop_locked_notice") as Label
	directives.set("balance", 1800)
	directives.emit_signal("balance_changed", 1800)
	if catalog.visible or not notice.visible or directives.call("purchase_equipment", &"vacuum") or directives.get("balance") != 1800:
		_fail("The equipment catalog and orders must wait for the shift's arrival.")
		return
	directives.call("set_equipment_available", true)
	if not catalog.visible or notice.visible:
		_fail("The terminal did not open its catalog when equipment became available.")
		return
	directives.set("balance", 130)
	if directives.call("purchase_equipment", &"vacuum") or directives.get("balance") != 130:
		_fail("An unaffordable purchase changed the balance.")
		return
	if not directives.call("purchase_equipment", &"seal_cutters") or directives.get("balance") != 10:
		_fail("Seal cutters must charge exactly 120 CR.")
		return
	if directives.call("purchase_equipment", &"seal_cutters") or not directives.call("owns_equipment", &"seal_cutters"):
		_fail("Owned equipment was purchased twice or ownership was lost.")
		return
	var card: Node = terminal.find_child("UvLight", true, false)
	var buy: Button = card.get_node("Fields/Buy") as Button
	if not buy.disabled:
		_fail("The terminal enabled a purchase without enough credits.")
		return
	directives.set("balance", 160)
	directives.emit_signal("balance_changed", 160)
	if buy.disabled:
		_fail("Receiving enough credits did not enable the order.")
		return
	buy.pressed.emit()
	if not buy.disabled or directives.get("balance") != 0 or not directives.call("owns_equipment", &"uv_light"):
		_fail("The terminal purchase did not update the card and deduct 160 CR.")
		return
	for id: StringName in [&"wristwatch", &"toy_duck", &"moon_lamp"]:
		directives.call("confiscate_item", id, String(id))
	if not directives.has_method("issue_arrival_directive"):
		_fail("Later arrivals have no directive after the starter circular is complete.")
		return
	directives.call("issue_arrival_directive")
	var active: Array = directives.get("active_directives")
	if active.size() != 1 or not directives.call("is_item_prohibited", &"travel_camera"):
		_fail("The next flight did not issue its camera circular.")
		return
	directives.call("issue_arrival_directive")
	if active.size() != 1:
		_fail("A second inbound bag duplicated the active circular.")
		return
	directives.set("balance", 4000)
	directives.emit_signal("balance_changed", 4000)
	var cap2_buy: Button = terminal.find_child("TurtleCapacity2", true, false).get_node("Fields/Buy") as Button
	var cap3_buy: Button = terminal.find_child("TurtleCapacity3", true, false).get_node("Fields/Buy") as Button
	var turtle_buy: Button = terminal.find_child("Turtle", true, false).get_node("Fields/Buy") as Button
	var laser_buy: Button = terminal.find_child("LaserCutter", true, false).get_node("Fields/Buy") as Button
	if not cap2_buy.disabled or not "REQUIRES" in cap2_buy.text or not laser_buy.disabled or not "REQUIRES" in laser_buy.text:
		_fail("Dependent upgrades must stay disabled with a REQUIRES label until their base machine is ordered.")
		return
	# Verify mastery gate on Opener (seal_cutters already owned, but 0/3 seals cut!)
	var opener_buy: Button = terminal.find_child("Opener", true, false).get_node("Fields/Buy") as Button
	if not opener_buy.disabled or not "EXPERIENCE" in opener_buy.text:
		_fail("Opener must stay mastery-locked until 3 security seals are cut (text='%s')." % opener_buy.text)
		return
	directives.call("record_tool_experience", &"seals_cut", 3)
	if opener_buy.disabled:
		_fail("Opener did not unlock after earning 3/3 seal-cutting experience.")
		return
	turtle_buy.pressed.emit()
	if cap2_buy.disabled or not cap3_buy.disabled:
		_fail("Ordering Baggage Turtle must unlock Capacity II while keeping Capacity III gated on Capacity II.")
		return
	cap2_buy.pressed.emit()
	if cap3_buy.disabled:
		_fail("Ordering Capacity II must unlock Capacity III.")
		return
	print("PASS: equipment purchases")
	terminal.queue_free()
	await process_frame
	quit()


func _fail(message: String) -> void:
	printerr(message)
	quit(1)
