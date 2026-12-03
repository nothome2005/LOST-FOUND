extends SceneTree

## Checks the sandbox against the real economy and the exported calculator data.
func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	const SCENE_PATH: String = "res://_DevTest/economy_lab/test_economy_lab.tscn"
	if not ResourceLoader.exists(SCENE_PATH):
		_fail("Economy Lab scene is missing.")
		return
	var lab: Control = (load(SCENE_PATH) as PackedScene).instantiate() as Control
	root.add_child(lab)
	var economy: DirectiveEconomy = lab.get_node("%Economy") as DirectiveEconomy
	var live: DirectiveEconomy = root.get_node("Directives") as DirectiveEconomy
	var before: int = live.balance
	var snapshot: Dictionary = lab.call("get_snapshot")
	var items: Array = snapshot["equipment"]
	var vacuum: Dictionary = items.filter(func(item: Dictionary) -> bool: return item["id"] == "vacuum")[0]
	if vacuum["requires"] != ["turtle", "conveyor"]:
		_fail("The browser export lost an equipment prerequisite.")
		return
	var catalog: EquipmentCatalog = DirectiveEconomy.EQUIPMENT_CATALOG
	var cutters: EquipmentProduct = catalog.find_product(&"seal_cutters")
	var starting_balance: int = economy.balance
	var archive: SpinBox = lab.get_node("%BagCount") as SpinBox
	archive.value = 3
	(lab.get_node("%Archive") as Button).pressed.emit()
	var equipment: OptionButton = lab.get_node("%Equipment") as OptionButton
	equipment.select(catalog.products.find(cutters))
	(lab.get_node("%Buy") as Button).pressed.emit()
	var expected: int = starting_balance + 3 * int(snapshot["archiveCredit"]) - cutters.price
	if economy.archived_luggage != 3 or economy.balance != expected or not economy.owns_equipment(cutters.id):
		_fail("The scene did not archive and charge for the purchase through the real economy.")
		return
	(lab.get_node("%Circular") as Button).pressed.emit()
	if economy.balance != expected + int(snapshot["starterCircular"]["total"]) or live.balance != before:
		_fail("Starter circular rewards are wrong or the sandbox changed the live account.")
		return
	if lab.call("get_snapshot") != snapshot:
		_fail("Sandbox transactions changed the exported starting data.")
		return
	lab.queue_free()
	await process_frame
	print("PASS: Economy Lab scene, engine transactions, isolated account, exported prerequisites.")
	quit()


func _fail(message: String) -> void:
	printerr(message)
	quit(1)
