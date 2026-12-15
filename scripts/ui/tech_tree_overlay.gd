class_name TechTreeOverlay
extends ColorRect

## Paper dossier equipment progression tree toggled via Tab during gameplay.

signal closed

const TAB_ORDER: Dictionary[StringName, int] = {&"tree": 0, &"catalog": 1, &"bestiary": 2, &"achievements": 3}
const TREE_EDGES: Array[Dictionary] = [
	{"from": &"turtle", "to": &"turtle_capacity_2", "idx": 0}, {"from": &"turtle_capacity_2", "to": &"turtle_capacity_3", "idx": 0},
	{"from": &"turtle", "to": &"turtle_speed_2", "idx": 0}, {"from": &"turtle_speed_2", "to": &"turtle_speed_3", "idx": 0},
	{"from": &"turtle", "to": &"vacuum", "idx": 0}, {"from": &"conveyor", "to": &"scanner", "idx": 0},
	{"from": &"scanner", "to": &"flipper", "idx": 0}, {"from": &"conveyor", "to": &"fast_motor", "idx": 0},
	{"from": &"conveyor", "to": &"vacuum", "idx": 1}, {"from": &"opener", "to": &"laser_cutter", "idx": 0},
	{"from": &"opener", "to": &"hydraulic_cutters", "idx": 0},
]
const CATALOG_EDGES: Array[Dictionary] = [
	{"from": &"tape_player", "to": &"cassette_set", "idx": 0},
	{"from": &"cart_bay_2", "to": &"cart_bay_3", "idx": 0},
]

@onready var _center: CenterContainer = %Center
@onready var _desk_stage: Control = %DeskStage
@onready var _inspector: DossierInspector = %InspectorStack
@onready var _receipt_stack: Control = %ReceiptStack
@onready var _tab_tree_btn: Button = %TabTreeButton
@onready var _tab_catalog_btn: Button = %TabCatalogButton
@onready var _tab_bestiary_btn: Button = %TabBestiaryButton
@onready var _tab_achievements_btn: Button = %TabAchievementsButton
@onready var _close_btn: Button = %CloseButton
@onready var _panel_tree: Control = %PanelTree
@onready var _panel_catalog: Control = %PanelCatalog
@onready var _archive_tabs: DossierArchiveTabs = %PanelBestiary
@onready var _panel_achievements: ScrollContainer = %PanelAchievements
@onready var _tree_connectors: TechTreeConnectors = %TreeConnectors
@onready var _catalog_connectors: TechTreeConnectors = %CatalogConnectors
@onready var _balance_stamp_label: Label = %BalanceStampLabel
@onready var _economy: DirectiveEconomy = get_node_or_null("/root/Directives") as DirectiveEconomy

@export_group("Tab Styles")
@export var tab_selected_style: StyleBox
@export var tab_unselected_style: StyleBox

var _tab_buttons: Dictionary[StringName, Button] = {}
var _tab_panels: Dictionary[StringName, Control] = {}
var _nodes_by_id: Dictionary[StringName, TechTreeNode] = {}
var _tab_selection: Dictionary[StringName, StringName] = {&"tree": &"turtle", &"catalog": &"uv_light"}
var _selected_id: StringName = &"turtle"
var _folder_tween: Tween
var _tab_tween: Tween
var _cards_tween: Tween
var _balance_tween: Tween
var _animated_cards: Array[Control] = []
var _displayed_balance: int = -1
var _active_tab: StringName = &"tree"
var _tutorial_selection: StringName = &""
var _is_closing: bool = false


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
		return _inspector.get_reqs_box()
	var buy_btn: Button = _inspector.get_buy_button()
	if id == _selected_id and not buy_btn.disabled:
		var product: EquipmentProduct = DirectiveEconomy.EQUIPMENT_CATALOG.find_product(id)
		if product != null and _economy.balance >= product.price and not _economy.owns_equipment(id):
			return buy_btn
	return card


func is_tutorial_order_target(target: Control) -> bool:
	return target == _inspector.get_buy_button()


func is_tutorial_requirement_target(target: Control) -> bool:
	return target == _inspector.get_reqs_box()


func _ready() -> void:
	visible = false
	_tab_buttons = {&"tree": _tab_tree_btn, &"catalog": _tab_catalog_btn, &"bestiary": _tab_bestiary_btn, &"achievements": _tab_achievements_btn}
	_tab_panels = {&"tree": _panel_tree, &"catalog": _panel_catalog, &"bestiary": _archive_tabs, &"achievements": _panel_achievements}

	for node: Node in find_children("*", "TechTreeNode", true, false):
		var card: TechTreeNode = node as TechTreeNode
		if card != null and card.product_id != &"":
			_nodes_by_id[card.product_id] = card
			card.node_selected.connect(_on_node_selected)
			card.purchase_requested.connect(_on_purchase_requested)

	for tab_key: StringName in _tab_buttons:
		_tab_buttons[tab_key].pressed.connect(func() -> void: _switch_tab(tab_key, true))
	_close_btn.pressed.connect(close)
	UiFeedback.attach_button(_close_btn, 1.03, 0.97, 0.10, true)
	_inspector.buy_pressed.connect(func() -> void: _attempt_purchase(_selected_id))
	_archive_tabs.bestiary_selected.connect(_on_archive_selected)
	_archive_tabs.achievement_selected.connect(_on_archive_selected)

	if _economy != null:
		_economy.balance_changed.connect(_on_economy_updated)
		_economy.equipment_availability_changed.connect(_on_economy_updated)
		_economy.equipment_purchased.connect(_on_economy_updated)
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
	modulate.a = 0.0
	visible = true
	_refresh_all()
	_queue_redraw_connectors()
	_play_entrance.call_deferred()


func close() -> void:
	if not visible or _is_closing:
		return
	_is_closing = true
	UiFeedback.kill_tween(_folder_tween)
	_desk_stage.pivot_offset = _desk_stage.size * 0.5
	_folder_tween = create_tween().set_parallel(true)
	_folder_tween.tween_property(_desk_stage, "scale", Vector2(0.94, 0.94), 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_folder_tween.tween_property(_center, "position:y", 18.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_folder_tween.tween_property(_desk_stage, "modulate:a", 0.0, 0.15)
	_folder_tween.tween_property(self, "modulate:a", 0.0, 0.15)
	_folder_tween.finished.connect(_finish_close, CONNECT_ONE_SHOT)


func _finish_close() -> void:
	_is_closing = false
	visible = false
	modulate.a = 1.0
	_reset_animated_cards()
	_center.position.y = 0.0
	_desk_stage.scale = Vector2.ONE
	_desk_stage.modulate.a = 1.0
	_inspector.reset_visuals()
	closed.emit()


func _play_entrance() -> void:
	if not visible or _is_closing:
		return
	UiFeedback.kill_tween(_folder_tween)
	_desk_stage.pivot_offset = _desk_stage.size * 0.5
	_desk_stage.scale = Vector2(0.92, 0.92)
	_center.position.y = 26.0
	_desk_stage.modulate.a = 0.0
	var insp_target_x: float = _inspector.position.x
	_inspector.modulate.a = 0.0
	_inspector.position.x = insp_target_x + 18.0

	_folder_tween = create_tween().set_parallel(true)
	_folder_tween.tween_property(_desk_stage, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_folder_tween.tween_property(_center, "position:y", 0.0, 0.26).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_folder_tween.tween_property(_desk_stage, "modulate:a", 1.0, 0.20)
	_folder_tween.tween_property(_inspector, "position:x", insp_target_x, 0.24).set_delay(0.06).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_folder_tween.tween_property(_inspector, "modulate:a", 1.0, 0.20).set_delay(0.06)
	_folder_tween.tween_property(self, "modulate:a", 1.0, 0.16)
	_folder_tween.finished.connect(_queue_redraw_connectors, CONNECT_ONE_SHOT)
	_animate_tab_cards(_active_tab, 0.06)
	_inspector.animate_refresh()


func _switch_tab(tab_key: StringName, animate: bool) -> void:
	if animate and _active_tab == tab_key:
		return
	var slide_dir: float = 1.0 if int(TAB_ORDER.get(tab_key, 0)) >= int(TAB_ORDER.get(_active_tab, 0)) else -1.0
	if _tab_selection.has(_active_tab):
		_tab_selection[_active_tab] = _selected_id
	_active_tab = tab_key
	if _tab_selection.has(tab_key):
		_selected_id = _tab_selection[tab_key]
	for k: StringName in _tab_panels:
		_tab_panels[k].visible = (k == tab_key)
		var st: StyleBox = tab_selected_style if k == tab_key else tab_unselected_style
		if st != null:
			_tab_buttons[k].add_theme_stylebox_override(&"normal", st)
			_tab_buttons[k].add_theme_stylebox_override(&"pressed", st)
	_queue_redraw_connectors()
	_refresh_selection_and_inspector()
	if not animate:
		return

	UiFeedback.kill_tween(_tab_tween)
	var panel: Control = _tab_panels[tab_key]
	panel.position.x = 24.0 * slide_dir
	panel.modulate.a = 0.0
	_tab_tween = create_tween().set_parallel(true)
	_tab_tween.tween_property(panel, "position:x", 0.0, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tab_tween.tween_property(panel, "modulate:a", 1.0, 0.18)
	_tab_tween.finished.connect(_queue_redraw_connectors, CONNECT_ONE_SHOT)
	_animate_tab_cards(tab_key, 0.02)
	_inspector.animate_refresh()


func _on_node_selected(id: StringName) -> void:
	_tutorial_selection = id
	var changed: bool = _selected_id != id
	_selected_id = id
	_refresh_selection_and_inspector()
	if changed:
		_inspector.animate_refresh()


func _on_archive_selected(_id: StringName, changed: bool) -> void:
	_refresh_selection_and_inspector()
	if changed:
		_inspector.animate_refresh()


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
		var msg: String = "Vacuum installed · Turtle dismantled" if id == &"vacuum" else "%s installed · −%d CR" % [prod.display_name, prod.price]
		_inspector.show_toast(msg, true)
		_pop(_receipt_stack, 1.08, 0.24)
		_pop(_inspector.get_buy_button(), 1.1, 0.22)
		_pop(_nodes_by_id.get(id) as Control, 1.11, 0.28)
	else:
		_inspector.show_toast("Order declined · %s" % prod.display_name, false)


func _on_economy_updated(_arg: Variant = null) -> void:
	_refresh_all()


func _refresh_all() -> void:
	if _economy != null:
		_update_balance_display(_economy.balance)
	for card: TechTreeNode in _nodes_by_id.values():
		card.refresh_state()
	_archive_tabs.refresh(_economy)
	_refresh_selection_and_inspector()
	_queue_redraw_connectors()


func _refresh_selection_and_inspector() -> void:
	if _active_tab == &"bestiary":
		_archive_tabs.sync_selection(&"bestiary")
		var bid: StringName = _archive_tabs.selected_bestiary_id
		_inspector.show_bestiary(bid, _archive_tabs.get_bestiary_icon(bid), _economy)
		return
	if _active_tab == &"achievements":
		_archive_tabs.sync_selection(&"achievements")
		_inspector.show_achievement(_archive_tabs.selected_achievement_id, _economy)
		return
	for id: StringName in _nodes_by_id:
		_nodes_by_id[id].set_selected(id == _selected_id)
	_inspector.show_equipment(_nodes_by_id.get(_selected_id) as TechTreeNode, _nodes_by_id, _economy)


func _update_balance_display(target_balance: int) -> void:
	if _displayed_balance < 0 or not visible:
		_displayed_balance = target_balance
		_balance_stamp_label.text = "%d CR" % target_balance
		return
	if _displayed_balance == target_balance:
		return
	var start_val: int = _displayed_balance
	_displayed_balance = target_balance
	UiFeedback.kill_tween(_balance_tween)
	_balance_stamp_label.pivot_offset = _balance_stamp_label.size * 0.5
	_balance_stamp_label.scale = Vector2(1.1, 1.1)
	_balance_tween = create_tween().set_parallel(true)
	_balance_tween.tween_method(func(v: float) -> void: _balance_stamp_label.text = "%d CR" % int(round(v)), float(start_val), float(target_balance), 0.32).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_balance_tween.tween_property(_balance_stamp_label, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _reset_animated_cards() -> void:
	UiFeedback.kill_tween(_cards_tween)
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
		cards = _archive_tabs.get_visible_cards(tab_key)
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


func _pop(ctrl: Control, from_scale: float, dur: float) -> void:
	if ctrl == null:
		return
	ctrl.pivot_offset = ctrl.size * 0.5
	ctrl.scale = Vector2(from_scale, from_scale)
	create_tween().tween_property(ctrl, "scale", Vector2.ONE, dur).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
