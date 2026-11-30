class_name TerminalPCUI
extends CanvasLayer

## Full-screen CRT workstation OS interface for circulars, equipment requisition,
## and live shift telemetry.

signal closed

const ContrabandDirectiveData = preload("res://scripts/resources/contraband_directive_data.gd")
const ContrabandEntry = preload("res://scripts/resources/contraband_entry.gd")
const DirectiveTargetRow = preload("res://scripts/ui/directive_target_row.gd")
const TerminalLogRow = preload("res://scripts/ui/terminal_log_row.gd")

@export var target_row_scene: PackedScene
@export var log_row_scene: PackedScene

@onready var balance_label: Label = %BalanceLabel
@onready var date_label: Label = %DateLabel
@onready var archived_header_label: Label = %ArchivedHeaderLabel
@onready var directives_header_label: Label = %DirectivesHeaderLabel
@onready var circular_count_label: Label = %CircularCountLabel
@onready var circular_code_badge: Label = %CircularCodeBadge
@onready var directive_status_badge: Label = %DirectiveStatusBadge
@onready var directive_bonus_label: Label = %DirectiveBonusLabel
@onready var targets_progress_label: Label = %TargetsProgressLabel
@onready var owned_modules_label: Label = %OwnedModulesLabel
@onready var mail_list: ItemList = %MailList
@onready var mail_sender_label: Label = %MailSenderLabel
@onready var mail_subject_label: Label = %MailSubjectLabel
@onready var mail_body_label: RichTextLabel = %MailBodyLabel
@onready var mail_targets_vbox: VBoxContainer = %MailTargetsVBox
@onready var tab_container: TabContainer = %TabContainer
@onready var close_button: Button = %CloseButton
@onready var log_container: VBoxContainer = %LogContainer
@onready var log_empty_label: Label = %LogEmptyLabel
@onready var shop_catalog: TabContainer = %Catalog
@onready var shop_locked_notice: Label = %ShopLockedNotice
@onready var telemetry_balance_value: Label = %TelemetryBalanceValue
@onready var telemetry_archived_value: Label = %TelemetryArchivedValue
@onready var telemetry_confiscated_value: Label = %TelemetryConfiscatedValue
@onready var telemetry_net_value: Label = %TelemetryNetValue
@onready var system_status_grid: GridContainer = %SystemStatusGrid
@onready var key_click_audio: AudioStreamPlayer = %KeyClickAudio
@onready var _economy: DirectiveEconomy = get_node_or_null("/root/Directives") as DirectiveEconomy

var _loaded_directives: Array[ContrabandDirectiveData] = []


func _ready() -> void:
	visible = false
	close_button.pressed.connect(close)
	mail_list.item_selected.connect(_on_mail_selected)
	tab_container.tab_changed.connect(_on_tab_changed)
	shop_catalog.tab_changed.connect(_on_tab_changed)

	if _economy != null:
		_economy.equipment_availability_changed.connect(_refresh_shop)
		_economy.equipment_purchased.connect(_on_equipment_purchased)
		_economy.balance_changed.connect(_update_balance)
		_economy.item_confiscated.connect(_on_item_confiscated)
		_economy.directive_completed.connect(_on_directive_completed)
		_economy.directive_received.connect(_on_directive_received)
		_economy.luggage_archived.connect(_on_luggage_archived)
		_update_balance(_economy.balance)

	_refresh_shop()
	_refresh_header_kpis()
	_refresh_telemetry()
	date_label.text = "AEROPORT-OS v4.8  ·  TERMINAL 04  ·  " + Time.get_date_string_from_system()


func _refresh_shop() -> void:
	if _economy == null:
		return
	shop_catalog.visible = _economy.equipment_available
	shop_locked_notice.visible = not _economy.equipment_available
	var total_products: int = DirectiveEconomy.EQUIPMENT_CATALOG.products.size()
	var owned_count: int = 0
	for prod: EquipmentProduct in DirectiveEconomy.EQUIPMENT_CATALOG.products:
		if _economy.owns_equipment(prod.id):
			owned_count += 1
	owned_modules_label.text = "MODULES INSTALLED: %d / %d" % [owned_count, total_products]


func _refresh_header_kpis() -> void:
	if _economy == null:
		return
	archived_header_label.text = "ARCHIVED: %d" % _economy.archived_luggage
	var active_count: int = _economy.active_directives.size()
	directives_header_label.text = "ACTIVE: %d" % active_count
	directives_header_label.modulate = Color(0.98, 0.78, 0.36) if active_count > 0 else Color(0.42, 0.94, 0.56)


func open() -> void:
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().call_group(&"hud", &"set_terminal_open", true)
	get_tree().call_group(&"player", &"set_terminal_open", true)
	if _economy != null:
		_update_balance(_economy.balance)
	_refresh_shop()
	_refresh_header_kpis()
	_populate_mails()
	_update_log()
	_refresh_telemetry()
	_play_click()


func close() -> void:
	if not visible:
		return
	visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	get_tree().call_group(&"hud", &"set_terminal_open", false)
	get_tree().call_group(&"player", &"set_terminal_open", false)
	closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
		close()
		get_viewport().set_input_as_handled()


func _update_balance(new_balance: int) -> void:
	balance_label.text = "BALANCE: %d CR" % new_balance
	if telemetry_balance_value != null:
		telemetry_balance_value.text = "%d CR" % new_balance


func _populate_mails() -> void:
	var prev_selected: ContrabandDirectiveData = null
	var sel: PackedInt32Array = mail_list.get_selected_items()
	if not sel.is_empty() and sel[0] >= 0 and sel[0] < _loaded_directives.size():
		prev_selected = _loaded_directives[sel[0]]

	mail_list.clear()
	_loaded_directives.clear()
	if _economy == null:
		return

	for dir: ContrabandDirectiveData in _economy.active_directives:
		_loaded_directives.append(dir)
		var idx: int = mail_list.add_item("▶ %s · %s" % [dir.code_name, dir.subject])
		mail_list.set_item_custom_fg_color(idx, Color(0.98, 0.84, 0.44))

	for dir: ContrabandDirectiveData in _economy.completed_directives:
		_loaded_directives.append(dir)
		var idx: int = mail_list.add_item("✓ %s · %s" % [dir.code_name, dir.subject])
		mail_list.set_item_custom_fg_color(idx, Color(0.44, 0.84, 0.56))

	circular_count_label.text = "%d ACTIVE · %d DONE" % [_economy.active_directives.size(), _economy.completed_directives.size()]

	if not _loaded_directives.is_empty():
		var select_idx: int = _loaded_directives.find(prev_selected)
		if select_idx < 0:
			select_idx = 0
		mail_list.select(select_idx)
		_show_directive(_loaded_directives[select_idx])


func _on_mail_selected(index: int) -> void:
	if index >= 0 and index < _loaded_directives.size():
		_show_directive(_loaded_directives[index])
		_play_click()


func _show_directive(dir: ContrabandDirectiveData) -> void:
	circular_code_badge.text = dir.code_name
	directive_bonus_label.text = "COMPLETION BONUS: +%d CR" % dir.completion_bonus
	if dir.is_completed:
		directive_status_badge.text = "✓ COMPLETED"
		directive_status_badge.modulate = Color(0.38, 0.95, 0.54)
	else:
		directive_status_badge.text = "● ACTIVE DIRECTIVE"
		directive_status_badge.modulate = Color(0.98, 0.48, 0.36)

	mail_sender_label.text = "FROM: %s  ·  %s" % [dir.sender, dir.date_str]
	mail_subject_label.text = "SUBJECT: %s" % dir.subject
	mail_body_label.text = dir.memo_text

	for child: Node in mail_targets_vbox.get_children():
		child.queue_free()

	var fulfilled_count: int = 0
	for entry: ContrabandEntry in dir.entries:
		if entry.is_fulfilled:
			fulfilled_count += 1
		if target_row_scene != null:
			var row: DirectiveTargetRow = target_row_scene.instantiate() as DirectiveTargetRow
			mail_targets_vbox.add_child(row)
			row.setup(entry)

	targets_progress_label.text = "%d / %d FULFILLED" % [fulfilled_count, dir.entries.size()]


func _update_log() -> void:
	if log_container == null:
		return
	for c: Node in log_container.get_children():
		c.queue_free()

	var has_entries: bool = _economy != null and not _economy.confiscation_log.is_empty()
	log_empty_label.visible = not has_entries
	if not has_entries:
		return

	# Show most recent shift entries at the top for immediate readability
	for i: int in range(_economy.confiscation_log.size() - 1, -1, -1):
		var record: Dictionary = _economy.confiscation_log[i]
		if log_row_scene != null:
			var row: TerminalLogRow = log_row_scene.instantiate() as TerminalLogRow
			log_container.add_child(row)
			row.setup(record)


func _refresh_telemetry() -> void:
	if _economy == null:
		return
	telemetry_balance_value.text = "%d CR" % _economy.balance
	telemetry_archived_value.text = "%d BAGS" % _economy.archived_luggage
	telemetry_confiscated_value.text = "%d ITEMS" % _economy.confiscation_log.size()

	var net_delta: int = 0
	for record: Dictionary in _economy.confiscation_log:
		net_delta += int(record.get("reward", 0))
	telemetry_net_value.text = ("+%d CR" % net_delta) if net_delta >= 0 else ("%d CR" % net_delta)
	telemetry_net_value.modulate = Color(0.45, 0.95, 0.56) if net_delta >= 0 else Color(0.98, 0.44, 0.36)

	for pill: Node in system_status_grid.get_children():
		var equip_id: StringName = pill.get_meta(&"equip_id", &"") as StringName
		var prefix: String = String(pill.get_meta(&"label_prefix", "MODULE"))
		var lbl: Label = pill.get_node_or_null("Label") as Label
		if lbl == null:
			continue
		var owned: bool = _economy.owns_equipment(equip_id)
		var active: bool = _economy.is_equipment_active(equip_id)
		var dismantled: bool = equip_id == &"turtle" and owned and _economy.owns_equipment(&"vacuum")
		if dismantled:
			lbl.text = "%s · DISMANTLED" % prefix
			lbl.modulate = Color(0.58, 0.64, 0.6)
		elif active:
			lbl.text = "%s · ONLINE" % prefix
			lbl.modulate = Color(0.38, 0.96, 0.54)
		elif owned:
			lbl.text = "%s · STANDBY" % prefix
			lbl.modulate = Color(0.95, 0.78, 0.36)
		else:
			lbl.text = "%s · OFFLINE" % prefix
			lbl.modulate = Color(0.42, 0.56, 0.48)


func _play_click() -> void:
	if key_click_audio != null and is_inside_tree() and DisplayServer.get_name() != "headless":
		key_click_audio.play()


func _on_tab_changed(_tab: int) -> void:
	if visible:
		_play_click()


func _on_equipment_purchased(_id: StringName) -> void:
	_refresh_shop()
	_refresh_telemetry()
	if visible:
		_play_click()


func _on_luggage_archived(_total: int) -> void:
	_refresh_header_kpis()
	if visible:
		_refresh_telemetry()


func _on_item_confiscated(_id: StringName, _reward: int, _name: String, _prog: String) -> void:
	_refresh_header_kpis()
	if visible:
		_populate_mails()
		_update_log()
		_refresh_telemetry()


func _on_directive_completed(_dir: ContrabandDirectiveData, _bonus: int) -> void:
	_refresh_header_kpis()
	if visible:
		_populate_mails()
		_update_log()
		_refresh_telemetry()


func _on_directive_received(_directive: ContrabandDirectiveData) -> void:
	_refresh_header_kpis()
	if visible:
		_populate_mails()
		_refresh_telemetry()
