extends Control

## Interactive in-game overlay menu for testing upgrades, equipment, economy, and game states live.
## Toggle with F1, F2, tilde (~), or by clicking the top-right button.

@onready var _panel: PanelContainer = %MenuPanel
@onready var _open_btn: Button = %OpenButton
@onready var _active_status_label: Label = %ActiveStatusLabel
@onready var _equip_active_btn: Button = %EquipActiveBtn

var _upgrades_module: Node
var _main: Node
var _checkboxes: Dictionary = {} # id -> CheckBox
var _was_mouse_captured: bool = true


func _ready() -> void:
	_panel.visible = false
	_find_dependencies()
	_setup_checkbox_references()
	_refresh_ui()


func _find_dependencies() -> void:
	var sandbox: Node = get_node_or_null("../..")
	if sandbox != null:
		_upgrades_module = sandbox.get_node_or_null("Modules/Upgrades")
		_main = sandbox.get_node_or_null("Main")


func _setup_checkbox_references() -> void:
	# Scan container for all CheckBoxes that have an 'upgrade_id' meta or match an ID name
	var container: Node = %ItemsContainer
	if container == null:
		return
	_collect_checkboxes(container)


func _collect_checkboxes(node: Node) -> void:
	for child: Node in node.get_children():
		if child is CheckBox:
			var cb: CheckBox = child as CheckBox
			var id_str: String = ""
			if cb.has_meta(&"upgrade_id"):
				id_str = str(cb.get_meta(&"upgrade_id"))
			else:
				id_str = cb.name.to_snake_case()
			var id: StringName = StringName(id_str)
			_checkboxes[id] = cb
			cb.toggled.connect(func(pressed: bool) -> void: _on_upgrade_toggled(id, pressed))
		elif child.get_child_count() > 0:
			_collect_checkboxes(child)


func _unhandled_key_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var key_event: InputEventKey = event as InputEventKey
	if key_event.keycode == KEY_F1 or key_event.keycode == KEY_F2 or key_event.keycode == KEY_QUOTELEFT:
		toggle_menu()
		get_viewport().set_input_as_handled()
	elif key_event.keycode == KEY_ESCAPE and _panel.visible:
		close_menu()
		get_viewport().set_input_as_handled()


func toggle_menu() -> void:
	if _panel.visible:
		close_menu()
	else:
		open_menu()


func open_menu() -> void:
	_find_dependencies()
	_panel.visible = true
	_was_mouse_captured = (Input.mouse_mode == Input.MOUSE_MODE_CAPTURED)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_refresh_ui()


func close_menu() -> void:
	_panel.visible = false
	if _was_mouse_captured:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _on_upgrade_toggled(id: StringName, enabled: bool) -> void:
	if _upgrades_module != null and _upgrades_module.has_method("set_equipment_enabled"):
		_upgrades_module.call("set_equipment_enabled", id, enabled)
	_refresh_ui()


func _refresh_ui() -> void:
	var economy: DirectiveEconomy = _get_directives()

	# Update all checkboxes
	for id: StringName in _checkboxes:
		var cb: CheckBox = _checkboxes[id]
		var is_owned: bool = false
		if economy != null:
			is_owned = economy.owns_equipment(id)
		elif _upgrades_module != null and _upgrades_module.has_method("is_equipment_enabled"):
			is_owned = bool(_upgrades_module.call("is_equipment_enabled", id))
		cb.set_pressed_no_signal(is_owned)

	# Update status label
	if _active_status_label != null:
		var count: int = 0
		var total: int = _checkboxes.size()
		if economy != null:
			for id: StringName in _checkboxes:
				if economy.is_equipment_active(id):
					count += 1
		var active_str: String = "ACTIVE" if (economy != null and economy.equipment_available) else "DORMANT (Waiting for Ramp/Shift)"
		var cr: int = economy.balance if economy != null else 0
		_active_status_label.text = "Status: %d/%d Active  |  State: %s  |  Balance: %d CR" % [count, total, active_str, cr]

	# Update Equip Active button text
	if _equip_active_btn != null:
		var is_active: bool = (economy != null and economy.equipment_available)
		_equip_active_btn.text = "Equip Active: [ON]" if is_active else "Equip Active: [OFF]"


func _on_preset_pressed(preset_index: int) -> void:
	if _upgrades_module != null and _upgrades_module.has_method("apply_preset"):
		_upgrades_module.call("apply_preset", preset_index)
	_refresh_ui()


func _on_add_money_pressed(amount: int) -> void:
	var economy: DirectiveEconomy = _get_directives()
	if economy != null:
		economy.balance += amount
		economy.balance_changed.emit(economy.balance)
		economy.notification_posted.emit("DEBUG BALANCE", "+%d CR" % amount, true)
	_refresh_ui()


func _on_toggle_equip_active_pressed() -> void:
	var economy: DirectiveEconomy = _get_directives()
	if economy != null:
		economy.set_equipment_available(not economy.equipment_available)
	_refresh_ui()


func _on_toggle_door_pressed() -> void:
	if _main == null:
		return
	var door: HangarDoor = _main.get_node_or_null("Hangar/Architecture/Walls/RightFront") as HangarDoor
	if door != null:
		door.toggle_door()


func _on_open_ramp_pressed() -> void:
	if _main == null:
		return
	var aircraft: An225Mriya = _main.get_node_or_null("Aircraft") as An225Mriya
	if aircraft != null:
		aircraft.reveal()
		aircraft.open_ramp()


func _on_feed_bag_pressed() -> void:
	if _main == null:
		return
	var sorting_op: Node = _main.get_node_or_null("SortingOperation")
	if sorting_op != null and sorting_op.has_method("_on_shipment_timeout"):
		sorting_op.call("_on_shipment_timeout")


func _get_directives() -> DirectiveEconomy:
	if is_inside_tree():
		return get_node_or_null("/root/Directives") as DirectiveEconomy
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree != null and tree.root != null:
		return tree.root.get_node_or_null("Directives") as DirectiveEconomy
	return null
