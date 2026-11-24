extends SceneTree

## Comprehensive test suite for upgrades and equipment in the debug sandbox.

const SANDBOX_SCENE: String = "res://_DevTest/_debug_sandbox.tscn"

var _failures: int = 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	await _test_default_all_upgrades()
	await _test_preset_logistics()
	await _test_preset_tools()
	await _test_preset_none()
	await _test_live_toggle_and_presets()
	await _test_debug_menu_integration()

	print("UPGRADES SANDBOX TEST ", "PASS" if _failures == 0 else "FAIL", " (", _failures, " failures)")
	quit(1 if _failures > 0 else 0)


func _test_default_all_upgrades() -> void:
	var sandbox: Node3D = load(SANDBOX_SCENE).instantiate()
	root.add_child(sandbox)
	current_scene = sandbox
	await _frames(3)

	var directives: DirectiveEconomy = root.get_node_or_null("Directives") as DirectiveEconomy
	_check(directives != null, "Directives autoload missing")
	if directives != null:
		_check(directives.equipment_available, "force_equipment_active did not set equipment_available to true")
		_check(directives.is_equipment_active(&"turtle"), "turtle should be active")
		_check(directives.is_equipment_active(&"vacuum"), "vacuum should be active")
		_check(directives.is_equipment_active(&"scanner"), "scanner should be active")
		_check(directives.is_equipment_active(&"flipper"), "flipper should be active")
		_check(directives.is_equipment_active(&"uv_light"), "uv_light should be active")
		_check(directives.is_equipment_active(&"opener"), "opener should be active")
		_check(directives.is_equipment_active(&"laser_cutter"), "laser_cutter should be active")
		_check(directives.is_equipment_active(&"coffee_maker"), "coffee_maker should be active")

	var status_text: String = (sandbox.get_node("DebugUI/Margin/DebugStatus") as Label).text
	_check(status_text.contains("Upgrades: 22/22"), "status overlay does not show 22/22: " + status_text)
	_check(status_text.contains("ACTIVE"), "status overlay does not show ACTIVE: " + status_text)

	var main: Node3D = sandbox.get_node("Main")
	var sorting_op: Node = main.get_node("SortingOperation")
	var turtle: BaggageTurtle = sorting_op.get_node("%BaggageTurtle") as BaggageTurtle
	_check(turtle.visible, "turtle should be visible when installed")
	_check(turtle.capacity() == 4, "turtle should have max capacity 4 with tier III")

	var scanner: AutomationStation = sorting_op.get_node("%Analyzer") as AutomationStation
	_check(scanner.installed and scanner.visible, "conveyor scanner should be installed and visible")

	var opener: AutomationStation = sorting_op.get_node("%BenchOpener") as AutomationStation
	_check(opener.installed and opener.visible, "bench opener should be installed and visible")

	_report("default all upgrades")
	await _drop(sandbox)


func _test_preset_logistics() -> void:
	var sandbox: Node3D = load(SANDBOX_SCENE).instantiate()
	var upgrades: Node = sandbox.get_node("Modules/Upgrades")
	upgrades.set("preset", 2) # LOGISTICS
	root.add_child(sandbox)
	current_scene = sandbox
	await _frames(3)

	var directives: DirectiveEconomy = root.get_node_or_null("Directives") as DirectiveEconomy
	if directives != null:
		_check(directives.is_equipment_active(&"turtle"), "turtle should be active in logistics preset")
		_check(directives.is_equipment_active(&"vacuum"), "vacuum should be active in logistics preset")
		_check(not directives.is_equipment_active(&"scanner"), "scanner should not be active in logistics preset")
		_check(not directives.is_equipment_active(&"uv_light"), "uv_light should not be active in logistics preset")
		_check(not directives.is_equipment_active(&"opener"), "opener should not be active in logistics preset")

	_report("logistics preset")
	await _drop(sandbox)


func _test_preset_tools() -> void:
	var sandbox: Node3D = load(SANDBOX_SCENE).instantiate()
	var upgrades: Node = sandbox.get_node("Modules/Upgrades")
	upgrades.set("preset", 4) # INSPECTION_TOOLS
	root.add_child(sandbox)
	current_scene = sandbox
	await _frames(3)

	var directives: DirectiveEconomy = root.get_node_or_null("Directives") as DirectiveEconomy
	if directives != null:
		_check(not directives.is_equipment_active(&"turtle"), "turtle should not be active in tools preset")
		_check(directives.is_equipment_active(&"uv_light"), "uv_light should be active in tools preset")
		_check(directives.is_equipment_active(&"seal_cutters"), "seal_cutters should be active in tools preset")
		_check(directives.is_equipment_active(&"master_key"), "master_key should be active in tools preset")
		_check(directives.is_equipment_active(&"decoder"), "decoder should be active in tools preset")

	_report("tools preset")
	await _drop(sandbox)


func _test_preset_none() -> void:
	var sandbox: Node3D = load(SANDBOX_SCENE).instantiate()
	var upgrades: Node = sandbox.get_node("Modules/Upgrades")
	upgrades.set("preset", 7) # NONE
	root.add_child(sandbox)
	current_scene = sandbox
	await _frames(3)

	var directives: DirectiveEconomy = root.get_node_or_null("Directives") as DirectiveEconomy
	if directives != null:
		_check(not directives.is_equipment_active(&"turtle"), "turtle should not be active in none preset")
		_check(not directives.is_equipment_active(&"vacuum"), "vacuum should not be active in none preset")
		_check(not directives.is_equipment_active(&"uv_light"), "uv_light should not be active in none preset")

	var status_text: String = (sandbox.get_node("DebugUI/Margin/DebugStatus") as Label).text
	_check(status_text.contains("Upgrades: 0/22"), "status overlay does not show 0/22: " + status_text)

	_report("none preset")
	await _drop(sandbox)


func _test_live_toggle_and_presets() -> void:
	var sandbox: Node3D = load(SANDBOX_SCENE).instantiate()
	root.add_child(sandbox)
	current_scene = sandbox
	await _frames(3)

	var upgrades: Node = sandbox.get_node("Modules/Upgrades")
	var directives: DirectiveEconomy = root.get_node_or_null("Directives") as DirectiveEconomy

	# Toggle off turtle
	upgrades.call("set_equipment_enabled", &"turtle", false)
	await _frames(2)
	_check(not directives.is_equipment_active(&"turtle"), "turtle was not disabled by live toggle")

	# Toggle on turtle
	upgrades.call("set_equipment_enabled", &"turtle", true)
	await _frames(2)
	_check(directives.is_equipment_active(&"turtle"), "turtle was not enabled by live toggle")

	# Apply workbench preset
	upgrades.call("apply_preset", 5) # WORKBENCH
	await _frames(2)
	_check(directives.is_equipment_active(&"opener"), "opener should be active in workbench preset")
	_check(directives.is_equipment_active(&"laser_cutter"), "laser_cutter should be active in workbench preset")
	_check(not directives.is_equipment_active(&"turtle"), "turtle should be disabled in workbench preset")

	_report("live toggle and presets")
	await _drop(sandbox)


func _test_debug_menu_integration() -> void:
	var sandbox: Node3D = load(SANDBOX_SCENE).instantiate()
	root.add_child(sandbox)
	current_scene = sandbox
	await _frames(3)

	var menu: Control = sandbox.get_node("DebugUI/DebugMenu") as Control
	var panel: PanelContainer = menu.get_node("%MenuPanel") as PanelContainer
	_check(not panel.visible, "debug menu should start closed")

	menu.call("open_menu")
	_check(panel.visible, "debug menu should be visible after open_menu")

	# Test adding money
	var directives: DirectiveEconomy = root.get_node_or_null("Directives") as DirectiveEconomy
	var old_balance: int = directives.balance
	menu.call("_on_add_money_pressed", 1000)
	_check(directives.balance == old_balance + 1000, "debug menu add money failed")

	menu.call("close_menu")
	_check(not panel.visible, "debug menu should be hidden after close_menu")

	_report("debug menu integration")
	await _drop(sandbox)


func _drop(sandbox: Node3D) -> void:
	root.remove_child(sandbox)
	sandbox.queue_free()
	await _frames(2)


func _frames(count: int) -> void:
	for _index: int in range(count):
		await process_frame


func _check(condition: bool, label: String) -> void:
	if condition:
		return
	_failures += 1
	push_error("FAIL: " + label)


func _report(step: String) -> void:
	print("CHECKED: ", step, " (", _failures, " failures)")
