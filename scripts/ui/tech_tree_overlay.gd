class_name TechTreeOverlay
extends ColorRect

## Paper dossier equipment progression tree toggled via Tab during gameplay.

signal closed

const ENTRY_CARD_SCENE: PackedScene = preload("res://scenes/ui/dossier_entry_card.tscn")
const BESTIARY_ICON_SHADER: Shader = preload("res://resources/ui/bestiary_item_icon.gdshader")
const BESTIARY_ICON_PATTERN: String = "res://assets/textures/ui/bestiary/%s.png"
const FindItemRegistry = preload("res://scripts/resources/find_item_registry.gd")
const FindItemData = preload("res://scripts/resources/find_item_data.gd")

const COLOR_INK := Color(0.12, 0.095, 0.07, 1.0)
const COLOR_OK := Color(0.11, 0.41, 0.22, 1.0)
const COLOR_ERR := Color(0.65, 0.18, 0.15, 1.0)
const TAB_ORDER: Dictionary[StringName, int] = {&"tree": 0, &"catalog": 1, &"bestiary": 2, &"achievements": 3}
const TREE_EDGES: Array[Dictionary] = [
	{"from": &"turtle", "to": &"turtle_capacity_2", "idx": 0}, {"from": &"turtle_capacity_2", "to": &"turtle_capacity_3", "idx": 0},
	{"from": &"turtle", "to": &"turtle_speed_2", "idx": 0}, {"from": &"turtle_speed_2", "to": &"turtle_speed_3", "idx": 0},
	{"from": &"turtle", "to": &"vacuum", "idx": 0}, {"from": &"conveyor", "to": &"scanner", "idx": 0},
	{"from": &"scanner", "to": &"flipper", "idx": 0}, {"from": &"conveyor", "to": &"fast_motor", "idx": 0},
	{"from": &"conveyor", "to": &"vacuum", "idx": 1}, {"from": &"opener", "to": &"laser_cutter", "idx": 0},
	{"from": &"opener", "to": &"hydraulic_cutters", "idx": 0},
]
const CATALOG_EDGES: Array[Dictionary] = [{"from": &"tape_player", "to": &"cassette_set", "idx": 0}]

@onready var _desk_stage: Control = %DeskStage
@onready var _inspector_stack: Control = %InspectorStack
@onready var _receipt_stack: Control = %ReceiptStack
@onready var _tab_tree_btn: Button = %TabTreeButton
@onready var _tab_catalog_btn: Button = %TabCatalogButton
@onready var _tab_bestiary_btn: Button = %TabBestiaryButton
@onready var _tab_achievements_btn: Button = %TabAchievementsButton
@onready var _close_btn: Button = %CloseButton
@onready var _board_heading: Label = %BoardHeading
@onready var _legend_wrap: Control = %LegendWrap
@onready var _panel_tree: Control = %PanelTree
@onready var _panel_catalog: Control = %PanelCatalog
@onready var _panel_bestiary: ScrollContainer = %PanelBestiary
@onready var _panel_achievements: ScrollContainer = %PanelAchievements
@onready var _bestiary_std_header: Label = %BestiaryStandardHeader
@onready var _bestiary_std_grid: GridContainer = %BestiaryStandardGrid
@onready var _bestiary_sec_header: Label = %BestiarySecretHeader
@onready var _bestiary_sec_grid: GridContainer = %BestiarySecretGrid
@onready var _achievements_summary: Label = %AchievementsSummary
@onready var _achievements_grid: GridContainer = %AchievementsGrid
@onready var _tree_connectors: TechTreeConnectors = %TreeConnectors
@onready var _catalog_connectors: TechTreeConnectors = %CatalogConnectors
@onready var _balance_stamp_label: Label = %BalanceStampLabel
@onready var _balance_sub_label: Label = %BalanceSubLabel
@onready var _insp_category: Label = %InspCategory
@onready var _insp_title: Label = %InspTitle
@onready var _insp_desc: Label = %InspDesc
@onready var _order_head: Label = %OrderHead
@onready var _spec_keys: Array[Label] = [%SpecKey0, %SpecKey1, %SpecKey2]
@onready var _insp_id: Label = %InspId
@onready var _insp_price: Label = %InspPrice
@onready var _insp_status: Label = %InspStatus
@onready var _reqs_head: Label = %ReqsHead
@onready var _reqs_box: Control = %ReqsBox
@onready var _req_rows: Array[HBoxContainer] = [%ReqRow0, %ReqRow1, %ReqRow2]
@onready var _req_icons: Array[TextureRect] = [%ReqIcon0, %ReqIcon1, %ReqIcon2]
@onready var _req_labels: Array[Label] = [%ReqLabel0, %ReqLabel1, %ReqLabel2]
@onready var _insp_icon: TextureRect = %InspIcon
@onready var _stamp_btn_wrap: Control = %StampBtnWrap
@onready var _buy_btn: Button = %BuyButton
@onready var _toast_log: Label = %ToastLog
@onready var _economy: DirectiveEconomy = get_node_or_null("/root/Directives") as DirectiveEconomy

@export_group("Tab Styles")
@export var tab_selected_style: StyleBox
@export var tab_unselected_style: StyleBox

var _tab_buttons: Dictionary[StringName, Button] = {}
var _tab_panels: Dictionary[StringName, Control] = {}
var _nodes_by_id: Dictionary[StringName, TechTreeNode] = {}
var _bestiary_cards: Dictionary[StringName, DossierEntryCard] = {}
var _bestiary_icons: Dictionary[StringName, Texture2D] = {}
var _bestiary_insp_material: ShaderMaterial
var _achievement_cards: Dictionary[StringName, DossierEntryCard] = {}
var _selected_id: StringName = &"turtle"
var _selected_bestiary_id: StringName = &"alarm_clock"
var _selected_achievement_id: StringName = &"first_bag"
var _folder_tween: Tween
var _tab_tween: Tween
var _cards_tween: Tween
var _insp_tween: Tween
var _balance_tween: Tween
var _toast_tween: Tween
var _animated_cards: Array[Control] = []
var _displayed_balance: int = -1
var _active_tab: StringName = &"tree"
var _tutorial_selection: StringName = &""
var _is_closing: bool = false
var _desk_rest_pos: Vector2 = Vector2.ZERO
var _desk_rest_cached: bool = false


func get_catalog_tab() -> Control:
	return _tab_catalog_btn


func get_active_tab() -> StringName:
	return _active_tab


func get_tutorial_browse_product(suggest_tool: bool = true) -> StringName:
	var selected: TechTreeNode = _nodes_by_id.get(_tutorial_selection) as TechTreeNode
	if selected != null and selected.is_visible_in_tree():
		return _tutorial_selection
	if not suggest_tool or _active_tab != &"catalog":
		return &""
	var cheapest: EquipmentProduct
	for id: StringName in InspectionTools.TOOL_ORDER:
		if _economy.owns_equipment(id):
			continue
		var product: EquipmentProduct = DirectiveEconomy.EQUIPMENT_CATALOG.find_product(id)
		if product != null and (cheapest == null or product.price < cheapest.price):
			cheapest = product
	return cheapest.id if cheapest != null else &""


func get_tutorial_close_target() -> Control:
	return _close_btn


func get_tutorial_product_target(id: StringName) -> Control:
	var card: TechTreeNode = _nodes_by_id.get(id) as TechTreeNode
	if card == null:
		return get_catalog_tab()
	if not card.is_visible_in_tree():
		return _tab_catalog_btn if _panel_catalog.is_ancestor_of(card) else _tab_tree_btn
	if id == _selected_id and card.get_state_key() == &"locked":
		return _reqs_box
	if id == _selected_id and not _buy_btn.disabled:
		var product: EquipmentProduct = DirectiveEconomy.EQUIPMENT_CATALOG.find_product(id)
		if product != null and _economy.balance >= product.price and not _economy.owns_equipment(id):
			return _buy_btn
	return card


func is_tutorial_order_target(target: Control) -> bool:
	return target == _buy_btn


func is_tutorial_requirement_target(target: Control) -> bool:
	return target == _reqs_box


func _ready() -> void:
	visible = false
	_tab_buttons = {&"tree": _tab_tree_btn, &"catalog": _tab_catalog_btn, &"bestiary": _tab_bestiary_btn, &"achievements": _tab_achievements_btn}
	_tab_panels = {&"tree": _panel_tree, &"catalog": _panel_catalog, &"bestiary": _panel_bestiary, &"achievements": _panel_achievements}

	for node: Node in find_children("*", "TechTreeNode", true, false):
		var card: TechTreeNode = node as TechTreeNode
		if card != null and card.product_id != &"":
			_nodes_by_id[card.product_id] = card
			card.node_selected.connect(_on_node_selected)
			card.purchase_requested.connect(_on_purchase_requested)

	for tab_key: StringName in _tab_buttons:
		var btn: Button = _tab_buttons[tab_key]
		btn.pressed.connect(func() -> void: _switch_tab(tab_key, true))
		UiFeedback.attach_button(btn, 1.03, 0.97, 0.10, true)
	_close_btn.pressed.connect(close)
	_buy_btn.pressed.connect(func() -> void: _attempt_purchase(_selected_id))
	UiFeedback.attach_button(_close_btn, 1.03, 0.97, 0.10, true)
	UiFeedback.attach_button(_buy_btn, 1.03, 0.97, 0.10, true)

	_tab_bestiary_btn.text = "[03] BESTIARY (%d)" % (FindItemRegistry.ALL_ITEM_IDS.size() + FindItemRegistry.SECRET_ITEM_IDS.size())
	_build_bestiary_and_achievement_cards()

	if _economy != null:
		_economy.balance_changed.connect(_on_economy_updated)
		_economy.equipment_availability_changed.connect(_on_economy_updated)
		_economy.equipment_purchased.connect(_on_equipment_purchased)
		_economy.bestiary_updated.connect(_on_economy_updated)
		_economy.tool_experience_changed.connect(func(_k: StringName, _c: int) -> void: _refresh_all())
		_economy.achievement_unlocked.connect(func(_id: StringName, _t: String) -> void: _refresh_all())

	_switch_tab(&"tree", false)
	_refresh_all()


func open() -> void:
	if visible and not _is_closing:
		return
	_is_closing = false
	_tutorial_selection = &""
	visible = true
	_refresh_all()
	_queue_redraw_connectors()
	_play_entrance.call_deferred()


func close() -> void:
	if not visible or _is_closing:
		return
	_is_closing = true
	_kill_tween(_folder_tween)
	var base_pos: Vector2 = _desk_rest_pos if _desk_rest_cached else _desk_stage.position
	_desk_stage.pivot_offset = _desk_stage.size * 0.5
	_folder_tween = create_tween().set_parallel(true)
	_folder_tween.tween_property(_desk_stage, "scale", Vector2(0.94, 0.94), 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_folder_tween.tween_property(_desk_stage, "position:y", base_pos.y + 18.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_folder_tween.tween_property(_desk_stage, "modulate:a", 0.0, 0.15)
	_tween_backdrop(_folder_tween, 0.0, 0.0, 0.15)
	_folder_tween.finished.connect(_finish_close, CONNECT_ONE_SHOT)


func _finish_close() -> void:
	_is_closing = false
	visible = false
	_reset_animated_cards()
	if _desk_rest_cached:
		_desk_stage.position = _desk_rest_pos
	_desk_stage.scale = Vector2.ONE
	_desk_stage.modulate.a = 1.0
	_inspector_stack.modulate.a = 1.0
	_insp_icon.rotation_degrees = 0.0
	closed.emit()


func _play_entrance() -> void:
	if not visible or _is_closing:
		return
	_kill_tween(_folder_tween)
	if not _desk_rest_cached:
		_desk_rest_pos = _desk_stage.position
		_desk_rest_cached = true
	_desk_stage.pivot_offset = _desk_stage.size * 0.5
	_desk_stage.scale = Vector2(0.92, 0.92)
	_desk_stage.position = _desk_rest_pos + Vector2(0.0, 26.0)
	_desk_stage.modulate.a = 0.0
	var insp_target_x: float = _inspector_stack.position.x
	_inspector_stack.modulate.a = 0.0
	_inspector_stack.position.x = insp_target_x + 18.0

	_folder_tween = create_tween().set_parallel(true)
	_folder_tween.tween_property(_desk_stage, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_folder_tween.tween_property(_desk_stage, "position:y", _desk_rest_pos.y, 0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_folder_tween.tween_property(_desk_stage, "modulate:a", 1.0, 0.20)
	_folder_tween.tween_property(_inspector_stack, "position:x", insp_target_x, 0.24).set_delay(0.06).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_folder_tween.tween_property(_inspector_stack, "modulate:a", 1.0, 0.20).set_delay(0.06)
	var mat: ShaderMaterial = material as ShaderMaterial
	if mat != null:
		mat.set_shader_parameter(&"blur_amount", 0.0)
		mat.set_shader_parameter(&"vignette_opacity", 0.0)
		_tween_backdrop(_folder_tween, 2.3, 0.72, 0.24)
	_folder_tween.finished.connect(_queue_redraw_connectors, CONNECT_ONE_SHOT)
	_animate_tab_cards(_active_tab, 0.06)
	_animate_inspector_refresh()


func _switch_tab(tab_key: StringName, animate: bool) -> void:
	if animate and _active_tab == tab_key:
		return
	var slide_dir: float = 1.0 if int(TAB_ORDER.get(tab_key, 0)) >= int(TAB_ORDER.get(_active_tab, 0)) else -1.0
	_active_tab = tab_key
	for k: StringName in _tab_panels:
		_tab_panels[k].visible = (k == tab_key)
		_apply_tab_style(_tab_buttons[k], k == tab_key)
	_legend_wrap.visible = tab_key in [&"tree", &"catalog"]

	var headings: Dictionary[StringName, String] = {
		&"tree": "[01] AUTOMATION TREE (15)",
		&"catalog": "[02] TOOLS & AMENITIES (8)",
		&"bestiary": "[03] ITEM BESTIARY (%d)" % (FindItemRegistry.ALL_ITEM_IDS.size() + FindItemRegistry.SECRET_ITEM_IDS.size()),
		&"achievements": "[04] ACHIEVEMENTS (12)",
	}
	_board_heading.text = headings.get(tab_key, "")
	_queue_redraw_connectors()
	_refresh_selection_and_inspector()
	if not animate:
		return

	_kill_tween(_tab_tween)
	var panel: Control = _tab_panels[tab_key]
	var btn: Button = _tab_buttons[tab_key]
	panel.position.x = 24.0 * slide_dir
	panel.modulate.a = 0.0
	_board_heading.modulate.a = 0.15
	btn.pivot_offset = btn.size * 0.5
	btn.scale = Vector2(1.06, 1.06)
	_tab_tween = create_tween().set_parallel(true)
	_tab_tween.tween_property(panel, "position:x", 0.0, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tab_tween.tween_property(panel, "modulate:a", 1.0, 0.18)
	_tab_tween.tween_property(_board_heading, "modulate:a", 1.0, 0.18)
	_tab_tween.tween_property(btn, "scale", Vector2.ONE, 0.20).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if _legend_wrap.visible:
		_legend_wrap.modulate.a = 0.0
		_tab_tween.tween_property(_legend_wrap, "modulate:a", 1.0, 0.20).set_delay(0.05)
	_tab_tween.finished.connect(_queue_redraw_connectors, CONNECT_ONE_SHOT)
	_animate_tab_cards(tab_key, 0.02)
	_animate_inspector_refresh()


func _apply_tab_style(btn: Button, selected: bool) -> void:
	var st: StyleBox = tab_selected_style if selected else tab_unselected_style
	if st != null:
		for prop: StringName in [&"normal", &"hover", &"pressed"]:
			btn.add_theme_stylebox_override(prop, st)


func _on_node_selected(id: StringName) -> void:
	_tutorial_selection = id
	var changed: bool = _selected_id != id
	_selected_id = id
	_refresh_selection_and_inspector()
	if changed:
		_animate_inspector_refresh()


func _on_purchase_requested(id: StringName) -> void:
	_selected_id = id
	_attempt_purchase(id)


func _attempt_purchase(id: StringName) -> void:
	if _economy == null:
		return
	var prod: EquipmentProduct = DirectiveEconomy.EQUIPMENT_CATALOG.find_product(id)
	if prod == null:
		return
	if _economy.purchase_equipment(id):
		var msg: String = "> GROUND VACUUM: Baggage Turtle dismantled for turbine." if id == &"vacuum" else "> Installed: %s (-%d CR)." % [prod.display_name, prod.price]
		_show_toast_log(msg, true)
		_pop(_receipt_stack, 1.08, 0.24)
		_pop(_buy_btn, 1.1, 0.22)
		_pop(_nodes_by_id.get(id) as Control, 1.11, 0.28)
	else:
		_show_toast_log("> Order declined (%s)." % prod.display_name, false)


func _show_toast_log(message: String, is_success: bool) -> void:
	if _toast_log == null:
		return
	_toast_log.text = message
	_kill_tween(_toast_tween)
	_toast_log.pivot_offset = _toast_log.size * 0.5
	_toast_log.modulate = Color(0.11, 0.45, 0.22, 0.0) if is_success else Color(0.72, 0.2, 0.16, 0.0)
	_toast_log.scale = Vector2(0.97, 0.97)
	_toast_tween = create_tween().set_parallel(true)
	_toast_tween.tween_property(_toast_log, "modulate:a", 1.0, 0.14)
	_toast_tween.tween_property(_toast_log, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_toast_tween.tween_property(_toast_log, "modulate", Color.WHITE, 0.65).set_delay(0.25)


func _reset_animated_cards() -> void:
	_kill_tween(_cards_tween)
	for card: Control in _animated_cards:
		if is_instance_valid(card):
			card.modulate.a = 1.0
			card.scale = Vector2.ONE
	_animated_cards.clear()


func _animate_tab_cards(tab_key: StringName, base_delay: float = 0.0) -> void:
	_reset_animated_cards()
	var cards: Array[Control] = []
	if tab_key in [&"tree", &"catalog"]:
		for node: Node in _tab_panels[tab_key].find_children("*", "TechTreeNode", true, false):
			if node is Control and (node as Control).visible:
				cards.append(node as Control)
		cards.sort_custom(func(a: Control, b: Control) -> bool:
			return a.position.y < b.position.y if is_equal_approx(a.position.x, b.position.x) else a.position.x < b.position.x)
	else:
		var grids: Array[Node] = [_bestiary_std_grid, _bestiary_sec_grid] if tab_key == &"bestiary" else [_achievements_grid]
		for grid: Node in grids:
			for child: Node in grid.get_children():
				if child is Control and (child as Control).visible:
					cards.append(child as Control)
	if cards.is_empty():
		return
	var step_delay: float = 0.018 if tab_key in [&"tree", &"catalog"] else 0.012
	_cards_tween = create_tween().set_parallel(true)
	for i: int in range(mini(cards.size(), 14)):
		var card: Control = cards[i]
		_animated_cards.append(card)
		card.pivot_offset = card.size * 0.5
		card.scale = Vector2(0.91, 0.91)
		card.modulate.a = 0.0
		var d: float = base_delay + float(i) * step_delay
		_cards_tween.tween_property(card, "scale", Vector2.ONE, 0.22).set_delay(d).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_cards_tween.tween_property(card, "modulate:a", 1.0, 0.16).set_delay(d)


func _animate_inspector_refresh() -> void:
	_kill_tween(_insp_tween)
	_insp_tween = create_tween().set_parallel(true)
	if _insp_icon.visible:
		_insp_icon.pivot_offset = _insp_icon.size * 0.5
		_insp_icon.scale = Vector2(0.80, 0.80)
		_insp_icon.rotation_degrees = -5.0
		_insp_icon.modulate.a = 0.2
		_insp_tween.tween_property(_insp_icon, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_insp_tween.tween_property(_insp_icon, "rotation_degrees", 0.0, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_insp_tween.tween_property(_insp_icon, "modulate:a", 1.0, 0.16)
	var text_nodes: Array[Control] = [_insp_category, _insp_title, _insp_desc]
	for i: int in range(text_nodes.size()):
		text_nodes[i].modulate.a = 0.25
		_insp_tween.tween_property(text_nodes[i], "modulate:a", 1.0, 0.14 + float(i) * 0.02).set_delay(float(i) * 0.02)
	var row_idx: int = 0
	for row: HBoxContainer in _req_rows:
		if row.visible:
			row.modulate.a = 0.0
			_insp_tween.tween_property(row, "modulate:a", 1.0, 0.16).set_delay(0.05 + float(row_idx) * 0.035)
			row_idx += 1
	if _stamp_btn_wrap.visible:
		_stamp_btn_wrap.pivot_offset = _stamp_btn_wrap.size * 0.5
		_stamp_btn_wrap.scale = Vector2(0.95, 0.95)
		_insp_tween.tween_property(_stamp_btn_wrap, "scale", Vector2.ONE, 0.18).set_delay(0.04).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _on_economy_updated(_arg: Variant = null) -> void:
	_refresh_all()


func _on_equipment_purchased(_id: StringName) -> void:
	_refresh_all()


func _refresh_all() -> void:
	if _economy != null:
		_update_balance_display(_economy.balance)
	for card: TechTreeNode in _nodes_by_id.values():
		card.refresh_state()
	_refresh_bestiary_cards()
	_refresh_achievement_cards()
	_refresh_selection_and_inspector()
	_queue_redraw_connectors()


func _update_balance_display(target_balance: int) -> void:
	if _displayed_balance < 0 or not visible:
		_displayed_balance = target_balance
		_set_balance_text(target_balance)
		return
	if _displayed_balance == target_balance:
		return
	var start_val: int = _displayed_balance
	_displayed_balance = target_balance
	_kill_tween(_balance_tween)
	_balance_stamp_label.pivot_offset = _balance_stamp_label.size * 0.5
	_balance_stamp_label.scale = Vector2(1.1, 1.1)
	_balance_tween = create_tween().set_parallel(true)
	_balance_tween.tween_method(func(v: float) -> void: _set_balance_text(int(round(v))), float(start_val), float(target_balance), 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_balance_tween.tween_property(_balance_stamp_label, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _set_balance_text(val: int) -> void:
	_balance_stamp_label.text = "CREDITS: %d CR" % val
	_balance_sub_label.text = "%d CR" % val


func _refresh_selection_and_inspector() -> void:
	if _active_tab == &"bestiary":
		_refresh_bestiary_inspector()
		return
	if _active_tab == &"achievements":
		_refresh_achievement_inspector()
		return

	_set_inspector_chrome("REQUISITION SPECS", ["Module ID:", "Cost:", "Status:"], "PREREQUISITES", true)
	_insp_icon.visible = true
	_insp_icon.material = null
	for id: StringName in _nodes_by_id:
		_nodes_by_id[id].set_selected(id == _selected_id)

	var card: TechTreeNode = _nodes_by_id.get(_selected_id) as TechTreeNode
	if card == null or card.get_product() == null:
		return
	var prod: EquipmentProduct = card.get_product()
	var state_key: StringName = card.get_state_key()
	_set_inspector_fields(prod.category.to_upper(), prod.display_name, prod.description, '&"%s"' % String(prod.id), "%d CR" % prod.price, _status_text(state_key))
	_insp_icon.texture = card.icon_texture

	var req_entries: Array[Dictionary] = _build_requirement_entries(prod)
	if req_entries.is_empty():
		req_entries = [{"text": "Base module (no prerequisites)", "color": COLOR_INK, "icon": null}]
	_set_req_rows(req_entries)

	var balance: int = _economy.balance if _economy != null else 0
	_buy_btn.disabled = not (_economy != null and state_key == &"ready" and balance >= prod.price)
	match state_key:
		&"owned": _buy_btn.text = "INSTALLED"
		&"dismantled": _buy_btn.text = "DISMANTLED (VACUUM)"
		&"locked": _buy_btn.text = "PREREQUISITE REQUIRED"
		_: _buy_btn.text = "NEED %d MORE CR" % (prod.price - balance) if balance < prod.price else "INSTALL · %d CR" % prod.price


func _build_requirement_entries(prod: EquipmentProduct) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	var prereqs: Array[StringName] = []
	if prod.required_equipment != &"":
		prereqs.append(prod.required_equipment)
	if prod.id == &"vacuum":
		prereqs.append(&"conveyor")
	for req_id: StringName in prereqs:
		entries.append(_make_equip_req(req_id, ""))
	if prod.required_tool != &"":
		entries.append(_make_equip_req(prod.required_tool, "Tool: "))
	if prod.required_stat_key != &"" and prod.required_stat_count > 0:
		var cur: int = _economy.get_tool_experience(prod.required_stat_key) if _economy != null else 0
		var met: bool = cur >= prod.required_stat_count
		var label: String = prod.required_stat_label if not prod.required_stat_label.is_empty() else String(prod.required_stat_key)
		entries.append({"text": "%s  %s (%d/%d)" % ["[✓]" if met else "[ ]", label, mini(cur, prod.required_stat_count), prod.required_stat_count], "met": met, "color": COLOR_OK if met else COLOR_ERR, "icon": null})
	return entries


func _make_equip_req(req_id: StringName, prefix: String) -> Dictionary:
	var req_prod: EquipmentProduct = DirectiveEconomy.EQUIPMENT_CATALOG.find_product(req_id)
	var met: bool = _economy != null and _economy.owns_equipment(req_id)
	var req_card: TechTreeNode = _nodes_by_id.get(req_id) as TechTreeNode
	return {
		"text": "%s  %s%s" % ["[✓]" if met else "[ ]", prefix, req_prod.display_name if req_prod != null else String(req_id)],
		"met": met,
		"color": COLOR_OK if met else COLOR_ERR,
		"icon": req_card.icon_texture if req_card != null else null,
	}


func _status_text(state_key: StringName) -> String:
	return {&"owned": "INSTALLED", &"ready": "AVAILABLE", &"dismantled": "DISMANTLED"}.get(state_key, "LOCKED")


func _queue_redraw_connectors() -> void:
	if _tree_connectors != null:
		_tree_connectors.configure(TREE_EDGES, _nodes_by_id)
	if _catalog_connectors != null:
		_catalog_connectors.configure(CATALOG_EDGES, _nodes_by_id)
	call_deferred(&"_redraw_connectors_deferred")


func _redraw_connectors_deferred() -> void:
	if _tree_connectors != null:
		_tree_connectors.queue_redraw()
	if _catalog_connectors != null:
		_catalog_connectors.queue_redraw()


func _build_bestiary_and_achievement_cards() -> void:
	for pair: Array in [[FindItemRegistry.ALL_ITEM_IDS, _bestiary_std_grid], [FindItemRegistry.SECRET_ITEM_IDS, _bestiary_sec_grid]]:
		for item_id: StringName in pair[0]:
			var card: DossierEntryCard = ENTRY_CARD_SCENE.instantiate() as DossierEntryCard
			(pair[1] as GridContainer).add_child(card)
			card.entry_selected.connect(_on_bestiary_selected)
			_bestiary_cards[item_id] = card
	for def: Dictionary in DirectiveEconomy.ACHIEVEMENT_CATALOG.entries:
		var aid: StringName = def["id"]
		var card: DossierEntryCard = ENTRY_CARD_SCENE.instantiate() as DossierEntryCard
		_achievements_grid.add_child(card)
		card.entry_selected.connect(_on_achievement_selected)
		_achievement_cards[aid] = card


func _on_bestiary_selected(item_id: StringName) -> void:
	var changed: bool = _selected_bestiary_id != item_id
	_selected_bestiary_id = item_id
	_refresh_bestiary_inspector()
	if changed:
		_animate_inspector_refresh()


func _on_achievement_selected(aid: StringName) -> void:
	var changed: bool = _selected_achievement_id != aid
	_selected_achievement_id = aid
	_refresh_achievement_inspector()
	if changed:
		_animate_inspector_refresh()


func _get_bestiary_icon(item_id: StringName) -> Texture2D:
	if not _bestiary_icons.has(item_id):
		var path: String = BESTIARY_ICON_PATTERN % String(item_id)
		_bestiary_icons[item_id] = load(path) as Texture2D if ResourceLoader.exists(path) else null
	return _bestiary_icons[item_id]


func _refresh_bestiary_cards() -> void:
	_refresh_bestiary_group(FindItemRegistry.ALL_ITEM_IDS, _bestiary_std_header, "STANDARD PASSENGER EFFECTS", "???", "---", "Uncataloged Effect", "[ UNDISCOVERED ]")
	_refresh_bestiary_group(FindItemRegistry.SECRET_ITEM_IDS, _bestiary_sec_header, "CLASSIFIED ANOMALIES", "CLASSIFIED", "???", "Classified Anomaly", "[ CLASSIFIED ]")


func _refresh_bestiary_group(ids: Array[StringName], header: Label, title: String, h_name: String, h_val: String, h_cat: String, h_tag: String) -> void:
	var found: int = 0
	for item_id: StringName in ids:
		var discovered: bool = _economy != null and _economy.is_item_discovered(item_id)
		if discovered:
			found += 1
		var data: FindItemData = FindItemRegistry.get_item_data(item_id)
		var card: DossierEntryCard = _bestiary_cards.get(item_id) as DossierEntryCard
		if card != null:
			card.configure(item_id, data.display_name if discovered else h_name, "%d CR" % data.base_value if discovered else h_val, data.category if discovered else h_cat, "[ CATALOGED ]" if discovered else h_tag, discovered, _get_bestiary_icon(item_id))
	header.text = "%s (%d / %d)" % [title, found, ids.size()]


func _refresh_achievement_cards() -> void:
	var entries: Array[Dictionary] = _economy.get_achievement_entries() if _economy != null else []
	var unlocked_count: int = 0
	for entry: Dictionary in entries:
		var aid: StringName = entry["id"]
		var unlocked: bool = bool(entry["unlocked"])
		if unlocked:
			unlocked_count += 1
		var card: DossierEntryCard = _achievement_cards.get(aid) as DossierEntryCard
		if card != null:
			card.configure(aid, String(entry["title"]), "%d/%d" % [int(entry["progress"]), int(entry["target"])], String(entry["cond"]), "[ UNLOCKED ]" if unlocked else "[ IN PROGRESS ]", unlocked)
	_achievements_summary.text = "SERVICE COMMENDATIONS: %d / %d UNLOCKED" % [unlocked_count, entries.size()]


func _refresh_bestiary_inspector() -> void:
	for item_id: StringName in _bestiary_cards:
		_bestiary_cards[item_id].set_selected(item_id == _selected_bestiary_id)
	var data: FindItemData = FindItemRegistry.get_item_data(_selected_bestiary_id)
	var discovered: bool = _economy != null and _economy.is_item_discovered(_selected_bestiary_id)
	var is_secret: bool = FindItemRegistry.SECRET_ITEM_IDS.has(_selected_bestiary_id)

	_set_inspector_chrome("ARCHIVE RECORD", ["Item ID:", "Base Value:", "Rarity:"], "HANDLING NOTES", false)
	var icon_tex: Texture2D = _get_bestiary_icon(_selected_bestiary_id)
	_insp_icon.visible = (icon_tex != null)
	_insp_icon.texture = icon_tex
	if _bestiary_insp_material == null:
		_bestiary_insp_material = ShaderMaterial.new()
		_bestiary_insp_material.shader = BESTIARY_ICON_SHADER
		_bestiary_insp_material.set_shader_parameter(&"outline_width", 3.2)
	_bestiary_insp_material.set_shader_parameter(&"is_discovered", discovered)
	_insp_icon.material = _bestiary_insp_material

	_set_inspector_fields(
		"CLASSIFIED ANOMALY" if is_secret else data.category.to_upper(),
		data.display_name if discovered else ("Classified Item" if is_secret else "Undiscovered Item"),
		data.description if (discovered and data.description != "") else "Inspect luggage in the hangar to discover and catalog this item.",
		String(data.id) if discovered else "???",
		"%d CR" % data.base_value if discovered else "---",
		{1: "TYPICAL", 2: "UNCOMMON", 3: "RARE"}.get(data.rarity, "ITEM") if discovered else "UNKNOWN"
	)
	var rows: Array[Dictionary] = [{"text": "Material: %s" % data.material_type.capitalize() if discovered else "Status: Not yet cataloged", "color": COLOR_INK, "icon": null}]
	if discovered and data.protected_shipment:
		rows.append({"text": "[!] Protected shipment (operator review)", "color": COLOR_ERR, "icon": null})
	_set_req_rows(rows)


func _refresh_achievement_inspector() -> void:
	for aid: StringName in _achievement_cards:
		_achievement_cards[aid].set_selected(aid == _selected_achievement_id)
	var entries: Array[Dictionary] = _economy.get_achievement_entries() if _economy != null else []
	var selected: Dictionary = entries[0] if not entries.is_empty() else {}
	for entry: Dictionary in entries:
		if entry["id"] == _selected_achievement_id:
			selected = entry
			break
	var unlocked: bool = bool(selected.get("unlocked", false))
	_set_inspector_chrome("COMMENDATION RECORD", ["Award ID:", "Progress:", "Status:"], "REQUIREMENT", false)
	_insp_icon.visible = false
	_insp_icon.material = null
	_set_inspector_fields("SERVICE COMMENDATION", String(selected.get("title", "Achievement")), String(selected.get("desc", "")), String(selected.get("id", "")), "%d / %d" % [int(selected.get("progress", 0)), int(selected.get("target", 1))], "UNLOCKED" if unlocked else "LOCKED")
	_set_req_rows([{"text": "%s  %s" % ["[✓]" if unlocked else "[ ]", String(selected.get("cond", ""))], "color": COLOR_OK if unlocked else COLOR_INK, "icon": null}])


func _set_inspector_chrome(order_head: String, keys: Array[String], reqs_head: String, show_buy: bool) -> void:
	_order_head.text = order_head
	for i: int in range(_spec_keys.size()):
		_spec_keys[i].text = keys[i]
	_reqs_head.text = reqs_head
	_stamp_btn_wrap.visible = show_buy


func _set_inspector_fields(cat: String, title: String, desc: String, id_txt: String, price_txt: String, status_txt: String) -> void:
	_insp_category.text = cat
	_insp_title.text = title
	_insp_desc.text = desc
	_insp_id.text = id_txt
	_insp_price.text = price_txt
	_insp_status.text = status_txt


func _set_req_rows(entries: Array[Dictionary]) -> void:
	for i: int in range(_req_rows.size()):
		var has_entry: bool = i < entries.size()
		_req_rows[i].visible = has_entry
		if not has_entry:
			continue
		var entry: Dictionary = entries[i]
		var tex: Texture2D = entry.get("icon") as Texture2D
		_req_icons[i].visible = tex != null
		_req_icons[i].texture = tex
		_req_icons[i].modulate = Color.WHITE if bool(entry.get("met", true)) else Color(0.75, 0.45, 0.42, 0.85)
		_req_labels[i].visible = true
		_req_labels[i].text = String(entry["text"])
		_req_labels[i].add_theme_color_override(&"font_color", entry.get("color", COLOR_INK))


func _tween_backdrop(tw: Tween, blur: float, vig: float, dur: float) -> void:
	var mat: ShaderMaterial = material as ShaderMaterial
	if mat != null:
		tw.tween_property(mat, "shader_parameter/blur_amount", blur, dur)
		tw.tween_property(mat, "shader_parameter/vignette_opacity", vig, dur)


func _pop(ctrl: Control, from_scale: float, dur: float) -> void:
	if ctrl == null:
		return
	ctrl.pivot_offset = ctrl.size * 0.5
	ctrl.scale = Vector2(from_scale, from_scale)
	create_tween().tween_property(ctrl, "scale", Vector2.ONE, dur).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _kill_tween(tw: Tween) -> void:
	if tw != null and tw.is_valid():
		tw.kill()
