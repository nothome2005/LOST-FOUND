class_name TechTreeOverlay
extends ColorRect

## Paper dossier equipment progression tree toggled via Tab during gameplay.

signal closed

const TREE_EDGES: Array[Dictionary] = [
	{"from": &"turtle", "to": &"turtle_capacity_2", "idx": 0},
	{"from": &"turtle_capacity_2", "to": &"turtle_capacity_3", "idx": 0},
	{"from": &"turtle", "to": &"turtle_speed_2", "idx": 0},
	{"from": &"turtle_speed_2", "to": &"turtle_speed_3", "idx": 0},
	{"from": &"turtle", "to": &"vacuum", "idx": 0},
	{"from": &"conveyor", "to": &"scanner", "idx": 0},
	{"from": &"conveyor", "to": &"flipper", "idx": 0},
	{"from": &"conveyor", "to": &"fast_motor", "idx": 0},
	{"from": &"conveyor", "to": &"vacuum", "idx": 1},
	{"from": &"opener", "to": &"laser_cutter", "idx": 0},
	{"from": &"opener", "to": &"hydraulic_cutters", "idx": 0}
]

const CATALOG_EDGES: Array[Dictionary] = [
	{"from": &"tape_player", "to": &"cassette_set", "idx": 0}
]

@onready var _desk_stage: Control = %DeskStage
@onready var _inspector_stack: Control = %InspectorStack
@onready var _receipt_stack: Control = %ReceiptStack
@onready var _tab_tree_btn: Button = %TabTreeButton
@onready var _tab_catalog_btn: Button = %TabCatalogButton
@onready var _close_btn: Button = %CloseButton
@onready var _board_heading: Label = %BoardHeading
@onready var _panel_tree: Control = %PanelTree
@onready var _panel_catalog: Control = %PanelCatalog
@onready var _tree_connectors: TechTreeConnectors = %TreeConnectors
@onready var _catalog_connectors: TechTreeConnectors = %CatalogConnectors
@onready var _balance_stamp_label: Label = %BalanceStampLabel
@onready var _balance_sub_label: Label = %BalanceSubLabel
@onready var _insp_category: Label = %InspCategory
@onready var _insp_title: Label = %InspTitle
@onready var _insp_desc: Label = %InspDesc
@onready var _insp_id: Label = %InspId
@onready var _insp_price: Label = %InspPrice
@onready var _insp_status: Label = %InspStatus
@onready var _req_label_0: Label = %ReqLabel0
@onready var _req_label_1: Label = %ReqLabel1
@onready var _insp_icon: TextureRect = %InspIcon
@onready var _buy_btn: Button = %BuyButton
@onready var _toast_log: Label = %ToastLog
@onready var _economy: DirectiveEconomy = get_node_or_null("/root/Directives") as DirectiveEconomy

@export_group("Tab Styles")
@export var tab_selected_style: StyleBox
@export var tab_unselected_style: StyleBox

var _nodes_by_id: Dictionary[StringName, TechTreeNode] = {}
var _selected_id: StringName = &"turtle"
var _folder_tween: Tween
var _tab_tween: Tween
var _insp_tween: Tween
var _active_tab: StringName = &"tree"
var _is_closing: bool = false
var _desk_rest_pos: Vector2 = Vector2.ZERO
var _desk_rest_cached: bool = false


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
	_close_btn.pressed.connect(close)
	_buy_btn.pressed.connect(func() -> void: _attempt_purchase(_selected_id))

	_attach_button_feedback(_close_btn)
	_attach_button_feedback(_tab_tree_btn)
	_attach_button_feedback(_tab_catalog_btn)
	_attach_button_feedback(_buy_btn)

	if _economy != null:
		_economy.balance_changed.connect(_on_economy_updated)
		_economy.equipment_availability_changed.connect(_on_economy_updated)
		_economy.equipment_purchased.connect(_on_equipment_purchased)

	_switch_tab(&"tree", false)
	_refresh_all()


## Opens the equipment dossier overlay with a tactile folder entrance tween.
func open() -> void:
	if visible and not _is_closing:
		return
	_is_closing = false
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
	if _desk_rest_cached:
		_desk_stage.position = _desk_rest_pos
	_desk_stage.scale = Vector2.ONE
	_desk_stage.modulate.a = 1.0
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


func _switch_tab(tab_key: StringName, animate: bool) -> void:
	if animate and _active_tab == tab_key:
		return
	_active_tab = tab_key
	var is_tree: bool = (tab_key == &"tree")
	_panel_tree.visible = is_tree
	_panel_catalog.visible = not is_tree
	_board_heading.text = "[01] ДЕРЕВО АВТОМАТИЗАЦИИ (15)" if is_tree else "[02] ИНСТРУМЕНТЫ И УДОБСТВА (8)"
	_apply_tab_style(_tab_tree_btn, is_tree)
	_apply_tab_style(_tab_catalog_btn, not is_tree)
	_queue_redraw_connectors()

	if animate:
		if _tab_tween != null and _tab_tween.is_valid():
			_tab_tween.kill()
		var target_panel: Control = _panel_tree if is_tree else _panel_catalog
		var slide_from: float = -18.0 if is_tree else 18.0
		target_panel.position.x = slide_from
		target_panel.modulate.a = 0.0
		_tab_tween = create_tween().set_parallel(true)
		_tab_tween.tween_property(target_panel, "position:x", 0.0, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_tab_tween.tween_property(target_panel, "modulate:a", 1.0, 0.16)
		_tab_tween.finished.connect(_queue_redraw_connectors, CONNECT_ONE_SHOT)


func _apply_tab_style(btn: Button, selected: bool) -> void:
	var st: StyleBox = tab_selected_style if selected else tab_unselected_style
	if st != null:
		btn.add_theme_stylebox_override(&"normal", st)
		btn.add_theme_stylebox_override(&"hover", st)
		btn.add_theme_stylebox_override(&"pressed", st)


func _on_node_selected(id: StringName) -> void:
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
	if not _economy.equipment_available:
		_toast_log.text = "> Ожидайте посадки AN-225 и открытия рампы."
		return
	if _economy.purchase_equipment(id):
		if id == &"vacuum":
			_toast_log.text = "> GROUND VACUUM: Черепашка разобрана на турбину."
		else:
			_toast_log.text = "> Установлено: %s (-%d CR)." % [prod.display_name, prod.price]
		_animate_purchase_pop()
	else:
		_toast_log.text = "> Заказ отклонён (%s)." % prod.display_name


func _animate_inspector_refresh() -> void:
	if _insp_tween != null and _insp_tween.is_valid():
		_insp_tween.kill()
	_insp_icon.pivot_offset = _insp_icon.size * 0.5
	_insp_icon.scale = Vector2(0.84, 0.84)
	_insp_icon.modulate.a = 0.25
	_insp_title.modulate.a = 0.4
	_insp_tween = create_tween().set_parallel(true)
	_insp_tween.tween_property(_insp_icon, "scale", Vector2.ONE, 0.20).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_insp_tween.tween_property(_insp_icon, "modulate:a", 1.0, 0.16)
	_insp_tween.tween_property(_insp_title, "modulate:a", 1.0, 0.15)


func _animate_purchase_pop() -> void:
	if _receipt_stack != null:
		_receipt_stack.pivot_offset = _receipt_stack.size * 0.5
		_receipt_stack.scale = Vector2(1.08, 1.08)
		var rt: Tween = create_tween()
		rt.tween_property(_receipt_stack, "scale", Vector2.ONE, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_buy_btn.pivot_offset = _buy_btn.size * 0.5
	_buy_btn.scale = Vector2(1.1, 1.1)
	var bt: Tween = create_tween()
	bt.tween_property(_buy_btn, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _attach_button_feedback(btn: Button) -> void:
	if btn == null:
		return
	btn.mouse_entered.connect(func() -> void: _tween_btn(btn, Vector2(1.03, 1.03), 0.10))
	btn.mouse_exited.connect(func() -> void: _tween_btn(btn, Vector2.ONE, 0.12))
	btn.button_down.connect(func() -> void: _tween_btn(btn, Vector2(0.97, 0.97), 0.05))
	btn.button_up.connect(func() -> void: _tween_btn(btn, Vector2(1.03, 1.03) if btn.is_hovered() else Vector2.ONE, 0.10))


func _tween_btn(btn: Button, target: Vector2, duration: float) -> void:
	if btn.disabled:
		btn.scale = Vector2.ONE
		return
	btn.pivot_offset = btn.size * 0.5
	var t: Tween = create_tween()
	t.tween_property(btn, "scale", target, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _on_economy_updated(_arg: Variant = null) -> void:
	_refresh_all()


func _on_equipment_purchased(_id: StringName) -> void:
	_refresh_all()


func _refresh_all() -> void:
	if _economy != null:
		_balance_stamp_label.text = "CREDITS: %d CR" % _economy.balance
		_balance_sub_label.text = "%d CR" % _economy.balance
	for card: TechTreeNode in _nodes_by_id.values():
		card.refresh_state()
	_refresh_selection_and_inspector()
	_queue_redraw_connectors()


func _refresh_selection_and_inspector() -> void:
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

	var reqs: Array[StringName] = _get_prerequisites(prod)
	if reqs.is_empty():
		_req_label_0.visible = true
		_req_label_0.text = "Базовый модуль (без зависимостей)"
		_req_label_0.add_theme_color_override(&"font_color", Color(0.28, 0.24, 0.19, 1.0))
		_req_label_1.visible = false
	else:
		var req_labels: Array[Label] = [_req_label_0, _req_label_1]
		for i: int in range(req_labels.size()):
			var lbl: Label = req_labels[i]
			if i >= reqs.size():
				lbl.visible = false
				continue
			var req_id: StringName = reqs[i]
			var req_prod: EquipmentProduct = DirectiveEconomy.EQUIPMENT_CATALOG.find_product(req_id)
			var met: bool = _economy != null and _economy.owns_equipment(req_id)
			lbl.visible = true
			lbl.text = "%s  %s" % ["[✓]" if met else "[ ]", req_prod.display_name if req_prod != null else String(req_id)]
			lbl.add_theme_color_override(&"font_color", Color(0.11, 0.41, 0.22, 1.0) if met else Color(0.65, 0.18, 0.15, 1.0))

	var available: bool = _economy != null and _economy.equipment_available
	var balance: int = _economy.balance if _economy != null else 0
	var can_buy: bool = available and state_key == &"ready" and balance >= prod.price
	_buy_btn.disabled = not can_buy
	if state_key == &"owned":
		_buy_btn.text = "УСТАНОВЛЕНО"
	elif state_key == &"dismantled":
		_buy_btn.text = "СПИСАНО (VACUUM)"
	elif state_key == &"locked":
		_buy_btn.text = "ТРЕБУЕТСЯ ДОПУСК"
	elif not available:
		_buy_btn.text = "ЖДЁМ БОРТ AN-225"
	elif balance < prod.price:
		_buy_btn.text = "НЕ ХВАТАЕТ %d CR" % (prod.price - balance)
	else:
		_buy_btn.text = "УСТАНОВИТЬ · %d CR" % prod.price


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
			return "УСТАНОВЛЕНО"
		&"ready":
			return "ДОСТУПНО"
		&"dismantled":
			return "СПИСАНО"
		_:
			return "ЗАКРЫТО"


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
