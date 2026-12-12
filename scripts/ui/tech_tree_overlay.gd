class_name TechTreeOverlay
extends ColorRect

## Paper dossier equipment progression tree toggled via Tab during gameplay.

signal closed

const ENTRY_CARD_SCENE: PackedScene = preload("res://scenes/ui/dossier_entry_card.tscn")
const BESTIARY_ICON_SHADER: Shader = preload("res://resources/ui/bestiary_item_icon.gdshader")
const BESTIARY_ICON_PATTERN: String = "res://assets/textures/ui/bestiary/%s.png"
const FindItemRegistry = preload("res://scripts/resources/find_item_registry.gd")
const FindItemData = preload("res://scripts/resources/find_item_data.gd")

const TREE_EDGES: Array[Dictionary] = [
	{"from": &"turtle", "to": &"turtle_capacity_2", "idx": 0},
	{"from": &"turtle_capacity_2", "to": &"turtle_capacity_3", "idx": 0},
	{"from": &"turtle", "to": &"turtle_speed_2", "idx": 0},
	{"from": &"turtle_speed_2", "to": &"turtle_speed_3", "idx": 0},
	{"from": &"turtle", "to": &"vacuum", "idx": 0},
	{"from": &"conveyor", "to": &"scanner", "idx": 0},
	{"from": &"scanner", "to": &"flipper", "idx": 0},
	{"from": &"conveyor", "to": &"fast_motor", "idx": 0},
	{"from": &"conveyor", "to": &"vacuum", "idx": 1},
	{"from": &"opener", "to": &"laser_cutter", "idx": 0},
	{"from": &"opener", "to": &"hydraulic_cutters", "idx": 0}
]

const CATALOG_EDGES: Array[Dictionary] = [
	{"from": &"tape_player", "to": &"cassette_set", "idx": 0}
]

const TAB_ORDER: Dictionary[StringName, int] = {
	&"tree": 0,
	&"catalog": 1,
	&"bestiary": 2,
	&"achievements": 3,
}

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
@onready var _spec_key_0: Label = %SpecKey0
@onready var _spec_key_1: Label = %SpecKey1
@onready var _spec_key_2: Label = %SpecKey2
@onready var _insp_id: Label = %InspId
@onready var _insp_price: Label = %InspPrice
@onready var _insp_status: Label = %InspStatus
@onready var _reqs_head: Label = %ReqsHead
@onready var _reqs_box: Control = %ReqsBox
@onready var _req_row_0: HBoxContainer = %ReqRow0
@onready var _req_icon_0: TextureRect = %ReqIcon0
@onready var _req_label_0: Label = %ReqLabel0
@onready var _req_row_1: HBoxContainer = %ReqRow1
@onready var _req_icon_1: TextureRect = %ReqIcon1
@onready var _req_label_1: Label = %ReqLabel1
@onready var _req_row_2: HBoxContainer = %ReqRow2
@onready var _req_icon_2: TextureRect = %ReqIcon2
@onready var _req_label_2: Label = %ReqLabel2
@onready var _insp_icon: TextureRect = %InspIcon
@onready var _stamp_btn_wrap: Control = %StampBtnWrap
@onready var _buy_btn: Button = %BuyButton
@onready var _toast_log: Label = %ToastLog
@onready var _economy: DirectiveEconomy = get_node_or_null("/root/Directives") as DirectiveEconomy

@export_group("Tab Styles")
@export var tab_selected_style: StyleBox
@export var tab_unselected_style: StyleBox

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


## Exposes the Catalog tab as the target of the shop tutorial.
func get_catalog_tab() -> Control:
	return _tab_catalog_btn


## The page currently selected in the open Dossier.
func get_active_tab() -> StringName:
	return _active_tab


## Follows the player's selected upgrade or suggests an affordable hand tool.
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


## Finds the close control after a tutorial purchase.
func get_tutorial_close_target() -> Control:
	return _close_btn


## Points at a specific product or the tab containing it.
func get_tutorial_product_target(id: StringName) -> Control:
	var card: TechTreeNode = _nodes_by_id.get(id) as TechTreeNode
	if card == null:
		return get_catalog_tab()
	if card.is_visible_in_tree():
		if id == _selected_id and card.get_state_key() == &"locked":
			return _reqs_box
		if id == _selected_id and not _buy_btn.disabled:
			var product: EquipmentProduct = DirectiveEconomy.EQUIPMENT_CATALOG.find_product(id)
			if product != null and _economy.balance >= product.price and not _economy.owns_equipment(id):
				return _buy_btn
		return card
	return _tab_catalog_btn if _panel_catalog.is_ancestor_of(card) else _tab_tree_btn


## Identifies the current product spotlight for its action caption.
func is_tutorial_order_target(target: Control) -> bool:
	return target == _buy_btn


## Identifies the requirements box when the selected upgrade is locked.
func is_tutorial_requirement_target(target: Control) -> bool:
	return target == _reqs_box


func _ready() -> void:
	visible = false
	for node: Node in find_children("*", "TechTreeNode", true, false):
		var card: TechTreeNode = node as TechTreeNode
		if card != null and card.product_id != &"":
			_nodes_by_id[card.product_id] = card
			card.node_selected.connect(_on_node_selected)
			card.purchase_requested.connect(_on_purchase_requested)

	_tab_tree_btn.pressed.connect(func() -> void: _switch_tab(&"tree", true))
	_tab_catalog_btn.pressed.connect(func() -> void: _switch_tab(&"catalog", true))
	_tab_bestiary_btn.pressed.connect(func() -> void: _switch_tab(&"bestiary", true))
	_tab_achievements_btn.pressed.connect(func() -> void: _switch_tab(&"achievements", true))
	_close_btn.pressed.connect(close)
	_buy_btn.pressed.connect(func() -> void: _attempt_purchase(_selected_id))

	UiFeedback.attach_button(_close_btn, 1.03, 0.97, 0.10, true)
	UiFeedback.attach_button(_tab_tree_btn, 1.03, 0.97, 0.10, true)
	UiFeedback.attach_button(_tab_catalog_btn, 1.03, 0.97, 0.10, true)
	UiFeedback.attach_button(_tab_bestiary_btn, 1.03, 0.97, 0.10, true)
	UiFeedback.attach_button(_tab_achievements_btn, 1.03, 0.97, 0.10, true)
	UiFeedback.attach_button(_buy_btn, 1.03, 0.97, 0.10, true)

	_tab_bestiary_btn.text = "[03] BESTIARY (%d)" % (FindItemRegistry.ALL_ITEM_IDS.size() + FindItemRegistry.SECRET_ITEM_IDS.size())
	_build_bestiary_and_achievement_cards()

	if _economy != null:
		_economy.balance_changed.connect(_on_economy_updated)
		_economy.equipment_availability_changed.connect(_on_economy_updated)
		_economy.equipment_purchased.connect(_on_equipment_purchased)
		_economy.bestiary_updated.connect(_on_economy_updated)
		_economy.tool_experience_changed.connect(func(_k: StringName, _c: int) -> void: _on_economy_updated())
		_economy.achievement_unlocked.connect(func(_id: StringName, _title: String) -> void: _on_economy_updated())

	_switch_tab(&"tree", false)
	_refresh_all()


## Opens the equipment dossier overlay with a tactile folder entrance tween.
func open() -> void:
	if visible and not _is_closing:
		return
	_is_closing = false
	_tutorial_selection = &""
	visible = true
	_refresh_all()
	_queue_redraw_connectors()
	_play_entrance.call_deferred()


## Closes the equipment dossier overlay smoothly and emits closed.
func close() -> void:
	if not visible or _is_closing:
		return
	_is_closing = true
	if _folder_tween != null and _folder_tween.is_valid():
		_folder_tween.kill()
	var base_pos: Vector2 = _desk_rest_pos if _desk_rest_cached else _desk_stage.position
	_desk_stage.pivot_offset = _desk_stage.size * 0.5
	_folder_tween = create_tween().set_parallel(true)
	_folder_tween.tween_property(_desk_stage, "scale", Vector2(0.94, 0.94), 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_folder_tween.tween_property(_desk_stage, "position:y", base_pos.y + 18.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_folder_tween.tween_property(_desk_stage, "modulate:a", 0.0, 0.15)
	var mat: ShaderMaterial = material as ShaderMaterial
	if mat != null:
		_folder_tween.tween_property(mat, "shader_parameter/blur_amount", 0.0, 0.15)
		_folder_tween.tween_property(mat, "shader_parameter/vignette_opacity", 0.0, 0.15)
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
	if _folder_tween != null and _folder_tween.is_valid():
		_folder_tween.kill()
	if not _desk_rest_cached:
		_desk_rest_pos = _desk_stage.position
		_desk_rest_cached = true
	_desk_stage.pivot_offset = _desk_stage.size * 0.5
	_desk_stage.scale = Vector2(0.92, 0.92)
	_desk_stage.position = _desk_rest_pos + Vector2(0.0, 26.0)
	_desk_stage.modulate.a = 0.0

	_inspector_stack.modulate.a = 0.0
	var insp_target_x: float = _inspector_stack.position.x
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
		_folder_tween.tween_property(mat, "shader_parameter/blur_amount", 2.3, 0.24)
		_folder_tween.tween_property(mat, "shader_parameter/vignette_opacity", 0.72, 0.24)
	_folder_tween.finished.connect(_queue_redraw_connectors, CONNECT_ONE_SHOT)
	_animate_tab_cards(_active_tab, 0.06)
	_animate_inspector_refresh()


func _switch_tab(tab_key: StringName, animate: bool) -> void:
	if animate and _active_tab == tab_key:
		return
	var prev_idx: int = int(TAB_ORDER.get(_active_tab, 0))
	var next_idx: int = int(TAB_ORDER.get(tab_key, 0))
	var slide_dir: float = 1.0 if next_idx >= prev_idx else -1.0
	_active_tab = tab_key
	var is_tree: bool = (tab_key == &"tree")
	var is_catalog: bool = (tab_key == &"catalog")
	var is_bestiary: bool = (tab_key == &"bestiary")
	var is_achievements: bool = (tab_key == &"achievements")

	_panel_tree.visible = is_tree
	_panel_catalog.visible = is_catalog
	_panel_bestiary.visible = is_bestiary
	_panel_achievements.visible = is_achievements
	_legend_wrap.visible = is_tree or is_catalog

	match tab_key:
		&"tree":
			_board_heading.text = "[01] AUTOMATION TREE (15)"
		&"catalog":
			_board_heading.text = "[02] TOOLS & AMENITIES (8)"
		&"bestiary":
			_board_heading.text = "[03] ITEM BESTIARY (%d)" % (FindItemRegistry.ALL_ITEM_IDS.size() + FindItemRegistry.SECRET_ITEM_IDS.size())
		&"achievements":
			_board_heading.text = "[04] ACHIEVEMENTS (12)"

	_apply_tab_style(_tab_tree_btn, is_tree)
	_apply_tab_style(_tab_catalog_btn, is_catalog)
	_apply_tab_style(_tab_bestiary_btn, is_bestiary)
	_apply_tab_style(_tab_achievements_btn, is_achievements)
	_queue_redraw_connectors()
	_refresh_selection_and_inspector()

	if animate:
		if _tab_tween != null and _tab_tween.is_valid():
			_tab_tween.kill()
		var target_panel: Control = _panel_tree
		var active_btn: Button = _tab_tree_btn
		if is_catalog:
			target_panel = _panel_catalog
			active_btn = _tab_catalog_btn
		elif is_bestiary:
			target_panel = _panel_bestiary
			active_btn = _tab_bestiary_btn
		elif is_achievements:
			target_panel = _panel_achievements
			active_btn = _tab_achievements_btn
		target_panel.position.x = 24.0 * slide_dir
		target_panel.modulate.a = 0.0
		_board_heading.modulate.a = 0.15
		active_btn.pivot_offset = active_btn.size * 0.5
		active_btn.scale = Vector2(1.06, 1.06)
		_tab_tween = create_tween().set_parallel(true)
		_tab_tween.tween_property(target_panel, "position:x", 0.0, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_tab_tween.tween_property(target_panel, "modulate:a", 1.0, 0.18)
		_tab_tween.tween_property(_board_heading, "modulate:a", 1.0, 0.18)
		_tab_tween.tween_property(active_btn, "scale", Vector2.ONE, 0.20).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		if _legend_wrap.visible:
			_legend_wrap.modulate.a = 0.0
			_tab_tween.tween_property(_legend_wrap, "modulate:a", 1.0, 0.20).set_delay(0.05)
		_tab_tween.finished.connect(_queue_redraw_connectors, CONNECT_ONE_SHOT)
		_animate_tab_cards(tab_key, 0.02)
		_animate_inspector_refresh()


func _apply_tab_style(btn: Button, selected: bool) -> void:
	var st: StyleBox = tab_selected_style if selected else tab_unselected_style
	if st != null:
		btn.add_theme_stylebox_override(&"normal", st)
		btn.add_theme_stylebox_override(&"hover", st)
		btn.add_theme_stylebox_override(&"pressed", st)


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
		if id == &"vacuum":
			_show_toast_log("> GROUND VACUUM: Baggage Turtle dismantled for turbine.", true)
		else:
			_show_toast_log("> Installed: %s (-%d CR)." % [prod.display_name, prod.price], true)
		_animate_purchase_pop(id)
	else:
		_show_toast_log("> Order declined (%s)." % prod.display_name, false)


func _show_toast_log(message: String, is_success: bool) -> void:
	if _toast_log == null:
		return
	_toast_log.text = message
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast_log.pivot_offset = _toast_log.size * 0.5
	_toast_log.modulate = Color(0.11, 0.45, 0.22, 0.0) if is_success else Color(0.72, 0.2, 0.16, 0.0)
	_toast_log.scale = Vector2(0.97, 0.97)
	_toast_tween = create_tween().set_parallel(true)
	_toast_tween.tween_property(_toast_log, "modulate:a", 1.0, 0.14)
	_toast_tween.tween_property(_toast_log, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_toast_tween.tween_property(_toast_log, "modulate", Color.WHITE, 0.65).set_delay(0.25)


func _reset_animated_cards() -> void:
	if _cards_tween != null and _cards_tween.is_valid():
		_cards_tween.kill()
	for card: Control in _animated_cards:
		if is_instance_valid(card):
			card.modulate.a = 1.0
			card.scale = Vector2.ONE
	_animated_cards.clear()


func _animate_tab_cards(tab_key: StringName, base_delay: float = 0.0) -> void:
	_reset_animated_cards()
	var cards: Array[Control] = []
	if tab_key == &"tree" or tab_key == &"catalog":
		var container: Node = _panel_tree if tab_key == &"tree" else _panel_catalog
		for node: Node in container.find_children("*", "TechTreeNode", true, false):
			var ctrl: Control = node as Control
			if ctrl != null and ctrl.visible:
				cards.append(ctrl)
		cards.sort_custom(func(a: Control, b: Control) -> bool:
			if not is_equal_approx(a.position.x, b.position.x):
				return a.position.x < b.position.x
			return a.position.y < b.position.y
		)
	elif tab_key == &"bestiary":
		for child: Node in _bestiary_std_grid.get_children():
			if child is Control and (child as Control).visible:
				cards.append(child as Control)
		for child: Node in _bestiary_sec_grid.get_children():
			if child is Control and (child as Control).visible:
				cards.append(child as Control)
	elif tab_key == &"achievements":
		for child: Node in _achievements_grid.get_children():
			if child is Control and (child as Control).visible:
				cards.append(child as Control)

	if cards.is_empty():
		return
	var max_stagger: int = mini(cards.size(), 14)
	var step_delay: float = 0.018 if (tab_key == &"tree" or tab_key == &"catalog") else 0.012
	_cards_tween = create_tween().set_parallel(true)
	for i: int in range(max_stagger):
		var card: Control = cards[i]
		_animated_cards.append(card)
		card.pivot_offset = card.size * 0.5
		card.scale = Vector2(0.91, 0.91)
		card.modulate.a = 0.0
		var d: float = base_delay + float(i) * step_delay
		_cards_tween.tween_property(card, "scale", Vector2.ONE, 0.22).set_delay(d).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_cards_tween.tween_property(card, "modulate:a", 1.0, 0.16).set_delay(d)


func _animate_inspector_refresh() -> void:
	if _insp_tween != null and _insp_tween.is_valid():
		_insp_tween.kill()
	_insp_tween = create_tween().set_parallel(true)
	if _insp_icon.visible:
		_insp_icon.pivot_offset = _insp_icon.size * 0.5
		_insp_icon.scale = Vector2(0.80, 0.80)
		_insp_icon.rotation_degrees = -5.0
		_insp_icon.modulate.a = 0.2
		_insp_tween.tween_property(_insp_icon, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_insp_tween.tween_property(_insp_icon, "rotation_degrees", 0.0, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_insp_tween.tween_property(_insp_icon, "modulate:a", 1.0, 0.16)
	_insp_category.modulate.a = 0.25
	_insp_title.modulate.a = 0.25
	_insp_desc.modulate.a = 0.25
	_insp_tween.tween_property(_insp_category, "modulate:a", 1.0, 0.14)
	_insp_tween.tween_property(_insp_title, "modulate:a", 1.0, 0.16).set_delay(0.02)
	_insp_tween.tween_property(_insp_desc, "modulate:a", 1.0, 0.18).set_delay(0.04)
	var req_rows: Array[HBoxContainer] = [_req_row_0, _req_row_1, _req_row_2]
	var row_idx: int = 0
	for row: HBoxContainer in req_rows:
		if row != null and row.visible:
			row.modulate.a = 0.0
			_insp_tween.tween_property(row, "modulate:a", 1.0, 0.16).set_delay(0.05 + float(row_idx) * 0.035)
			row_idx += 1
	if _stamp_btn_wrap.visible:
		_stamp_btn_wrap.pivot_offset = _stamp_btn_wrap.size * 0.5
		_stamp_btn_wrap.scale = Vector2(0.95, 0.95)
		_insp_tween.tween_property(_stamp_btn_wrap, "scale", Vector2.ONE, 0.18).set_delay(0.04).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _animate_purchase_pop(purchased_id: StringName = &"") -> void:
	if _receipt_stack != null:
		_receipt_stack.pivot_offset = _receipt_stack.size * 0.5
		_receipt_stack.scale = Vector2(1.08, 1.08)
		var rt: Tween = create_tween()
		rt.tween_property(_receipt_stack, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_buy_btn.pivot_offset = _buy_btn.size * 0.5
	_buy_btn.scale = Vector2(1.1, 1.1)
	var bt: Tween = create_tween()
	bt.tween_property(_buy_btn, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if purchased_id != &"":
		var card: TechTreeNode = _nodes_by_id.get(purchased_id) as TechTreeNode
		if card != null:
			card.pivot_offset = card.size * 0.5
			card.scale = Vector2(1.11, 1.11)
			var ct: Tween = create_tween()
			ct.tween_property(card, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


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
	if _balance_tween != null and _balance_tween.is_valid():
		_balance_tween.kill()
	_balance_stamp_label.pivot_offset = _balance_stamp_label.size * 0.5
	_balance_stamp_label.scale = Vector2(1.1, 1.1)
	_balance_tween = create_tween().set_parallel(true)
	_balance_tween.tween_method(
		func(v: float) -> void: _set_balance_text(int(round(v))),
		float(start_val),
		float(target_balance),
		0.32
	).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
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

	_order_head.text = "REQUISITION SPECS"
	_spec_key_0.text = "Module ID:"
	_spec_key_1.text = "Cost:"
	_spec_key_2.text = "Status:"
	_reqs_head.text = "PREREQUISITES"
	_stamp_btn_wrap.visible = true
	_insp_icon.visible = true
	_insp_icon.material = null

	for id: StringName in _nodes_by_id.keys():
		_nodes_by_id[id].set_selected(id == _selected_id)

	var card: TechTreeNode = _nodes_by_id.get(_selected_id) as TechTreeNode
	if card == null or card.get_product() == null:
		return
	var prod: EquipmentProduct = card.get_product()
	var state_key: StringName = card.get_state_key()

	_insp_category.text = prod.category.to_upper()
	_insp_title.text = prod.display_name
	_insp_desc.text = prod.description
	_insp_id.text = '&"%s"' % String(prod.id)
	_insp_price.text = "%d CR" % prod.price
	_insp_icon.texture = card.icon_texture
	_insp_status.text = _status_text(state_key)

	var req_entries: Array[Dictionary] = _build_requirement_entries(prod)
	var req_rows: Array[HBoxContainer] = [_req_row_0, _req_row_1, _req_row_2]
	var req_icons: Array[TextureRect] = [_req_icon_0, _req_icon_1, _req_icon_2]
	var req_labels: Array[Label] = [_req_label_0, _req_label_1, _req_label_2]
	if req_entries.is_empty():
		_req_row_0.visible = true
		_req_icon_0.visible = false
		_req_label_0.visible = true
		_req_label_0.text = "Base module (no prerequisites)"
		_req_label_0.add_theme_color_override(&"font_color", Color(0.12, 0.095, 0.07, 1.0))
		_req_row_1.visible = false
		_req_row_2.visible = false
	else:
		for i: int in range(req_rows.size()):
			var row: HBoxContainer = req_rows[i]
			var icon_rect: TextureRect = req_icons[i]
			var lbl: Label = req_labels[i]
			if i >= req_entries.size():
				row.visible = false
				continue
			var entry: Dictionary = req_entries[i]
			var met: bool = bool(entry["met"])
			var tex: Texture2D = entry.get("icon") as Texture2D
			row.visible = true
			icon_rect.visible = tex != null
			icon_rect.texture = tex
			icon_rect.modulate = Color.WHITE if met else Color(0.75, 0.45, 0.42, 0.85)
			lbl.visible = true
			lbl.text = String(entry["text"])
			lbl.add_theme_color_override(&"font_color", Color(0.11, 0.41, 0.22, 1.0) if met else Color(0.65, 0.18, 0.15, 1.0))

	var balance: int = _economy.balance if _economy != null else 0
	var can_buy: bool = _economy != null and state_key == &"ready" and balance >= prod.price
	_buy_btn.disabled = not can_buy
	if state_key == &"owned":
		_buy_btn.text = "INSTALLED"
	elif state_key == &"dismantled":
		_buy_btn.text = "DISMANTLED (VACUUM)"
	elif state_key == &"locked":
		_buy_btn.text = "PREREQUISITE REQUIRED"
	elif balance < prod.price:
		_buy_btn.text = "NEED %d MORE CR" % (prod.price - balance)
	else:
		_buy_btn.text = "INSTALL · %d CR" % prod.price


func _build_requirement_entries(prod: EquipmentProduct) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	for req_id: StringName in _get_prerequisites(prod):
		var req_prod: EquipmentProduct = DirectiveEconomy.EQUIPMENT_CATALOG.find_product(req_id)
		var met: bool = _economy != null and _economy.owns_equipment(req_id)
		var req_card: TechTreeNode = _nodes_by_id.get(req_id) as TechTreeNode
		entries.append({
			"text": "%s  %s" % ["[✓]" if met else "[ ]", req_prod.display_name if req_prod != null else String(req_id)],
			"met": met,
			"icon": req_card.icon_texture if req_card != null else null,
		})
	if prod.required_tool != &"":
		var tool_prod: EquipmentProduct = DirectiveEconomy.EQUIPMENT_CATALOG.find_product(prod.required_tool)
		var tool_met: bool = _economy != null and _economy.owns_equipment(prod.required_tool)
		var tool_card: TechTreeNode = _nodes_by_id.get(prod.required_tool) as TechTreeNode
		entries.append({
			"text": "%s  Tool: %s" % ["[✓]" if tool_met else "[ ]", tool_prod.display_name if tool_prod != null else String(prod.required_tool)],
			"met": tool_met,
			"icon": tool_card.icon_texture if tool_card != null else null,
		})
	if prod.required_stat_key != &"" and prod.required_stat_count > 0:
		var cur: int = _economy.get_tool_experience(prod.required_stat_key) if _economy != null else 0
		var stat_met: bool = cur >= prod.required_stat_count
		var label: String = prod.required_stat_label if not prod.required_stat_label.is_empty() else String(prod.required_stat_key)
		entries.append({
			"text": "%s  %s (%d/%d)" % ["[✓]" if stat_met else "[ ]", label, mini(cur, prod.required_stat_count), prod.required_stat_count],
			"met": stat_met,
			"icon": null,
		})
	return entries


func _get_prerequisites(prod: EquipmentProduct) -> Array[StringName]:
	var reqs: Array[StringName] = []
	if prod.required_equipment != &"":
		reqs.append(prod.required_equipment)
	if prod.id == &"vacuum":
		reqs.append(&"conveyor")
	return reqs


func _status_text(state_key: StringName) -> String:
	match state_key:
		&"owned":
			return "INSTALLED"
		&"ready":
			return "AVAILABLE"
		&"dismantled":
			return "DISMANTLED"
		_:
			return "LOCKED"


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
	for item_id: StringName in FindItemRegistry.ALL_ITEM_IDS:
		var card: DossierEntryCard = ENTRY_CARD_SCENE.instantiate() as DossierEntryCard
		_bestiary_std_grid.add_child(card)
		card.entry_selected.connect(_on_bestiary_selected)
		_bestiary_cards[item_id] = card

	for item_id: StringName in FindItemRegistry.SECRET_ITEM_IDS:
		var card: DossierEntryCard = ENTRY_CARD_SCENE.instantiate() as DossierEntryCard
		_bestiary_sec_grid.add_child(card)
		card.entry_selected.connect(_on_bestiary_selected)
		_bestiary_cards[item_id] = card

	for def: Dictionary in DirectiveEconomy.ACHIEVEMENT_DEFS:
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
	if _bestiary_icons.has(item_id):
		return _bestiary_icons[item_id]
	var path: String = BESTIARY_ICON_PATTERN % String(item_id)
	var tex: Texture2D = load(path) as Texture2D if ResourceLoader.exists(path) else null
	_bestiary_icons[item_id] = tex
	return tex


func _refresh_bestiary_cards() -> void:
	var std_found: int = 0
	for item_id: StringName in FindItemRegistry.ALL_ITEM_IDS:
		var discovered: bool = _economy != null and _economy.is_item_discovered(item_id)
		if discovered:
			std_found += 1
		var data: FindItemData = FindItemRegistry.get_item_data(item_id)
		var card: DossierEntryCard = _bestiary_cards.get(item_id) as DossierEntryCard
		if card != null:
			card.configure(
				item_id,
				data.display_name if discovered else "???",
				"%d CR" % data.base_value if discovered else "---",
				data.category if discovered else "Uncataloged Effect",
				"[ CATALOGED ]" if discovered else "[ UNDISCOVERED ]",
				discovered,
				_get_bestiary_icon(item_id)
			)
	_bestiary_std_header.text = "STANDARD PASSENGER EFFECTS (%d / %d)" % [std_found, FindItemRegistry.ALL_ITEM_IDS.size()]

	var sec_found: int = 0
	for item_id: StringName in FindItemRegistry.SECRET_ITEM_IDS:
		var discovered: bool = _economy != null and _economy.is_item_discovered(item_id)
		if discovered:
			sec_found += 1
		var data: FindItemData = FindItemRegistry.get_item_data(item_id)
		var card: DossierEntryCard = _bestiary_cards.get(item_id) as DossierEntryCard
		if card != null:
			card.configure(
				item_id,
				data.display_name if discovered else "CLASSIFIED",
				"%d CR" % data.base_value if discovered else "???",
				"Classified Anomaly" if not discovered else data.category,
				"[ CATALOGED ]" if discovered else "[ CLASSIFIED ]",
				discovered,
				_get_bestiary_icon(item_id)
			)
	_bestiary_sec_header.text = "CLASSIFIED ANOMALIES (%d / %d)" % [sec_found, FindItemRegistry.SECRET_ITEM_IDS.size()]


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
			card.configure(
				aid,
				String(entry["title"]),
				"%d/%d" % [int(entry["progress"]), int(entry["target"])],
				String(entry["cond"]),
				"[ UNLOCKED ]" if unlocked else "[ IN PROGRESS ]",
				unlocked
			)
	_achievements_summary.text = "SERVICE COMMENDATIONS: %d / %d UNLOCKED" % [unlocked_count, entries.size()]


func _refresh_bestiary_inspector() -> void:
	for item_id: StringName in _bestiary_cards.keys():
		_bestiary_cards[item_id].set_selected(item_id == _selected_bestiary_id)

	var data: FindItemData = FindItemRegistry.get_item_data(_selected_bestiary_id)
	var discovered: bool = _economy != null and _economy.is_item_discovered(_selected_bestiary_id)
	var is_secret: bool = FindItemRegistry.SECRET_ITEM_IDS.has(_selected_bestiary_id)

	_order_head.text = "ARCHIVE RECORD"
	_spec_key_0.text = "Item ID:"
	_spec_key_1.text = "Base Value:"
	_spec_key_2.text = "Rarity:"
	_reqs_head.text = "HANDLING NOTES"
	_stamp_btn_wrap.visible = false
	var icon_tex: Texture2D = _get_bestiary_icon(_selected_bestiary_id)
	_insp_icon.visible = (icon_tex != null)
	_insp_icon.texture = icon_tex
	if _bestiary_insp_material == null:
		_bestiary_insp_material = ShaderMaterial.new()
		_bestiary_insp_material.shader = BESTIARY_ICON_SHADER
		_bestiary_insp_material.set_shader_parameter(&"outline_width", 3.2)
	_bestiary_insp_material.set_shader_parameter(&"is_discovered", discovered)
	_insp_icon.material = _bestiary_insp_material

	_insp_category.text = "CLASSIFIED ANOMALY" if is_secret else data.category.to_upper()
	_insp_title.text = data.display_name if discovered else ("Classified Item" if is_secret else "Undiscovered Item")
	_insp_desc.text = data.description if (discovered and data.description != "") else "Inspect luggage in the hangar to discover and catalog this item."
	_insp_id.text = String(data.id) if discovered else "???"
	_insp_price.text = "%d CR" % data.base_value if discovered else "---"
	_insp_status.text = _rarity_label(data.rarity) if discovered else "UNKNOWN"

	_req_row_0.visible = true
	_req_icon_0.visible = false
	_req_label_0.visible = true
	_req_label_0.text = "Material: %s" % data.material_type.capitalize() if discovered else "Status: Not yet cataloged"
	_req_label_0.add_theme_color_override(&"font_color", Color(0.12, 0.095, 0.07, 1.0))
	var show_prot: bool = discovered and data.protected_shipment
	_req_row_1.visible = show_prot
	_req_icon_1.visible = false
	_req_label_1.visible = show_prot
	if show_prot:
		_req_label_1.text = "[!] Protected shipment (operator review)"
		_req_label_1.add_theme_color_override(&"font_color", Color(0.65, 0.18, 0.15, 1.0))
	_req_row_2.visible = false


func _refresh_achievement_inspector() -> void:
	for aid: StringName in _achievement_cards.keys():
		_achievement_cards[aid].set_selected(aid == _selected_achievement_id)

	var entries: Array[Dictionary] = _economy.get_achievement_entries() if _economy != null else []
	var selected: Dictionary = {}
	for entry: Dictionary in entries:
		if entry["id"] == _selected_achievement_id:
			selected = entry
			break
	if selected.is_empty() and not entries.is_empty():
		selected = entries[0]

	_order_head.text = "COMMENDATION RECORD"
	_spec_key_0.text = "Award ID:"
	_spec_key_1.text = "Progress:"
	_spec_key_2.text = "Status:"
	_reqs_head.text = "REQUIREMENT"
	_stamp_btn_wrap.visible = false
	_insp_icon.visible = false
	_insp_icon.material = null

	var unlocked: bool = bool(selected.get("unlocked", false))
	_insp_category.text = "SERVICE COMMENDATION"
	_insp_title.text = String(selected.get("title", "Achievement"))
	_insp_desc.text = String(selected.get("desc", ""))
	_insp_id.text = String(selected.get("id", ""))
	_insp_price.text = "%d / %d" % [int(selected.get("progress", 0)), int(selected.get("target", 1))]
	_insp_status.text = "UNLOCKED" if unlocked else "LOCKED"

	_req_row_0.visible = true
	_req_icon_0.visible = false
	_req_label_0.visible = true
	_req_label_0.text = "%s  %s" % ["[✓]" if unlocked else "[ ]", String(selected.get("cond", ""))]
	_req_label_0.add_theme_color_override(&"font_color", Color(0.11, 0.41, 0.22, 1.0) if unlocked else Color(0.12, 0.095, 0.07, 1.0))
	_req_row_1.visible = false
	_req_row_2.visible = false


func _rarity_label(rarity: int) -> String:
	match rarity:
		1:
			return "TYPICAL"
		2:
			return "UNCOMMON"
		3:
			return "RARE"
		_:
			return "ITEM"
