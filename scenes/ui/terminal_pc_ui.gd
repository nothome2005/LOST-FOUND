class_name TerminalPCUI
extends CanvasLayer

signal closed

const ContrabandDirectiveData = preload("res://scripts/resources/contraband_directive_data.gd")
const ContrabandEntry = preload("res://scripts/resources/contraband_entry.gd")

@onready var balance_label: Label = %BalanceLabel
@onready var date_label: Label = %DateLabel
@onready var mail_list: ItemList = %MailList
@onready var mail_sender_label: Label = %MailSenderLabel
@onready var mail_subject_label: Label = %MailSubjectLabel
@onready var mail_body_label: RichTextLabel = %MailBodyLabel
@onready var mail_targets_vbox: VBoxContainer = %MailTargetsVBox
@onready var tab_container: TabContainer = %TabContainer
@onready var close_button: Button = %CloseButton
@onready var log_container: VBoxContainer = %LogContainer
@onready var shop_catalog: TabContainer = %Catalog
@onready var shop_locked_notice: Label = %ShopLockedNotice
@onready var _economy: DirectiveEconomy = get_node("/root/Directives") as DirectiveEconomy

var _loaded_directives: Array[ContrabandDirectiveData] = []

func _ready() -> void:
	visible = false
	close_button.pressed.connect(close)
	mail_list.item_selected.connect(_on_mail_selected)
	_economy.equipment_availability_changed.connect(_refresh_shop)
	_refresh_shop()

	var d_mgr = get_node_or_null("/root/Directives")
	if d_mgr != null:
		d_mgr.balance_changed.connect(_update_balance)
		d_mgr.item_confiscated.connect(_on_item_confiscated)
		d_mgr.directive_completed.connect(_on_directive_completed)
		d_mgr.directive_received.connect(_on_directive_received)
		_update_balance(d_mgr.balance)

	date_label.text = "SORTING SYSTEM v4.8  ·  " + Time.get_date_string_from_system()


func _refresh_shop() -> void:
	shop_catalog.visible = _economy.equipment_available
	shop_locked_notice.visible = not _economy.equipment_available

func open() -> void:
	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var d_mgr = get_node_or_null("/root/Directives")
	if d_mgr != null:
		_update_balance(d_mgr.balance)
	_populate_mails()
	_update_log()

func close() -> void:
	visible = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	closed.emit()

func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause"):
		close()
		get_viewport().set_input_as_handled()

func _update_balance(new_balance: int) -> void:
	balance_label.text = "BALANCE: %d CR" % new_balance

func _populate_mails() -> void:
	mail_list.clear()
	_loaded_directives.clear()

	var d_mgr = get_node_or_null("/root/Directives")
	if d_mgr == null:
		return

	# Active directives
	for dir in d_mgr.active_directives:
		_loaded_directives.append(dir)
		var title: String = "[ACTIVE] %s: %s" % [dir.code_name, dir.subject]
		mail_list.add_item(title)

	# Completed directives
	for dir in d_mgr.completed_directives:
		_loaded_directives.append(dir)
		var title: String = "[COMPLETED] %s: %s" % [dir.code_name, dir.subject]
		mail_list.add_item(title)

	if not _loaded_directives.is_empty():
		mail_list.select(0)
		_show_directive(_loaded_directives[0])

func _on_mail_selected(index: int) -> void:
	if index >= 0 and index < _loaded_directives.size():
		_show_directive(_loaded_directives[index])

func _show_directive(dir: ContrabandDirectiveData) -> void:
	mail_sender_label.text = "FROM: %s" % dir.sender
	mail_subject_label.text = "SUBJECT: %s (%s)" % [dir.subject, dir.code_name]
	mail_body_label.text = dir.memo_text

	# Clear old target widgets
	for child in mail_targets_vbox.get_children():
		child.queue_free()

	# Populate notice list
	for entry: ContrabandEntry in dir.entries:
		var panel: PanelContainer = PanelContainer.new()
		var hbox: HBoxContainer = HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 16)
		panel.add_child(hbox)

		var name_lbl: Label = Label.new()
		name_lbl.text = "• " + entry.display_name.to_upper()
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hbox.add_child(name_lbl)

		var progress_lbl: Label = Label.new()
		progress_lbl.text = "Confiscated: " + entry.get_progress_string()
		hbox.add_child(progress_lbl)

		var reward_lbl: Label = Label.new()
		reward_lbl.text = "+%d CR" % entry.reward_per_unit
		reward_lbl.modulate = Color(0.2, 0.8, 0.3)
		hbox.add_child(reward_lbl)

		var status_lbl: Label = Label.new()
		if entry.is_fulfilled:
			status_lbl.text = "[CONFISCATED]"
			status_lbl.modulate = Color(0.2, 0.9, 0.3)
		else:
			status_lbl.text = "[WANTED]"
			status_lbl.modulate = Color(0.9, 0.3, 0.2)
		hbox.add_child(status_lbl)

		mail_targets_vbox.add_child(panel)

func _update_log() -> void:
	if log_container == null:
		return
	for c in log_container.get_children():
		c.queue_free()

	var d_mgr = get_node_or_null("/root/Directives")
	if d_mgr == null or d_mgr.confiscation_log.is_empty():
		var empty_lbl: Label = Label.new()
		empty_lbl.text = "No shift logs. Inspect baggage and confiscate wanted items."
		log_container.add_child(empty_lbl)
		return

	for record in d_mgr.confiscation_log:
		var lbl: Label = Label.new()
		lbl.text = "[%s] Item confiscated: %s | Payout: +%d CR" % [
			record.get("time", "--:--"),
			record.get("name", "Unknown"),
			record.get("reward", 0)
		]
		log_container.add_child(lbl)

func _on_item_confiscated(_id: StringName, _reward: int, _name: String, _prog: String) -> void:
	if visible:
		_populate_mails()
		_update_log()

func _on_directive_completed(_dir: ContrabandDirectiveData, _bonus: int) -> void:
	if visible:
		_populate_mails()
		_update_log()


func _on_directive_received(_directive: ContrabandDirectiveData) -> void:
	if visible:
		_populate_mails()
