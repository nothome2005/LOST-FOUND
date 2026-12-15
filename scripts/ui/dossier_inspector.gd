class_name DossierInspector
extends Control

## Displays the right-hand dossier inspector sheet for equipment, bestiary items, and achievements.

signal buy_pressed

const BESTIARY_ICON_SHADER: Shader = preload("res://resources/ui/bestiary_item_icon.gdshader")
const FindItemRegistry = preload("res://scripts/resources/find_item_registry.gd")
const FindItemData = preload("res://scripts/resources/find_item_data.gd")

const COLOR_INK := Color(0.12, 0.095, 0.07, 1.0)
const COLOR_OK := Color(0.11, 0.41, 0.22, 1.0)
const COLOR_ERR := Color(0.65, 0.18, 0.15, 1.0)

@onready var _category: Label = %InspCategory
@onready var _title: Label = %InspTitle
@onready var _desc: Label = %InspDesc
@onready var _spec_keys: Array[Label] = [%SpecKey1, %SpecKey2]
@onready var _price: Label = %InspPrice
@onready var _status: Label = %InspStatus
@onready var _reqs_head: Label = %ReqsHead
@onready var _reqs_box: Control = %ReqsBox
@onready var _req_rows: Array[HBoxContainer] = [%ReqRow0, %ReqRow1, %ReqRow2]
@onready var _req_icons: Array[TextureRect] = [%ReqIcon0, %ReqIcon1, %ReqIcon2]
@onready var _req_labels: Array[Label] = [%ReqLabel0, %ReqLabel1, %ReqLabel2]
@onready var _icon: TextureRect = %InspIcon
@onready var _stamp_btn_wrap: Control = %StampBtnWrap
@onready var _buy_btn: Button = %BuyButton
@onready var _toast_log: Label = %ToastLog

var _bestiary_material: ShaderMaterial
var _insp_tween: Tween
var _toast_tween: Tween


func _ready() -> void:
	_buy_btn.pressed.connect(buy_pressed.emit)
	UiFeedback.attach_button(_buy_btn, 1.03, 0.97, 0.10, true)


func get_buy_button() -> Button:
	return _buy_btn


func get_reqs_box() -> Control:
	return _reqs_box


func reset_visuals() -> void:
	modulate.a = 1.0
	_icon.rotation_degrees = 0.0


func show_equipment(card: TechTreeNode, nodes_by_id: Dictionary, economy: DirectiveEconomy) -> void:
	_set_chrome(["Cost:", "Status:"], "REQUIRES", true)
	_icon.visible = true
	_icon.material = null
	if card == null or card.get_product() == null:
		return
	var prod: EquipmentProduct = card.get_product()
	var state_key: StringName = card.get_state_key()
	var status_txt: String = {&"owned": "INSTALLED", &"ready": "AVAILABLE", &"dismantled": "DISMANTLED"}.get(state_key, "LOCKED")
	_set_fields(prod.category.to_upper(), prod.display_name, prod.description, "%d CR" % prod.price, status_txt)
	_icon.texture = card.icon_texture
	_set_req_rows(_build_requirement_entries(prod, nodes_by_id, economy))

	var balance: int = economy.balance if economy != null else 0
	_buy_btn.disabled = not (economy != null and state_key == &"ready" and balance >= prod.price)
	match state_key:
		&"owned": _buy_btn.text = "INSTALLED"
		&"dismantled": _buy_btn.text = "DISMANTLED (VACUUM)"
		&"locked": _buy_btn.text = "LOCKED"
		_: _buy_btn.text = "NEED %d MORE CR" % (prod.price - balance) if balance < prod.price else "INSTALL · %d CR" % prod.price


func show_bestiary(item_id: StringName, icon_tex: Texture2D, economy: DirectiveEconomy) -> void:
	var data: FindItemData = FindItemRegistry.get_item_data(item_id)
	var discovered: bool = economy != null and economy.is_item_discovered(item_id)
	var is_secret: bool = FindItemRegistry.SECRET_ITEM_IDS.has(item_id)

	_set_chrome(["Value:", "Rarity:"], "NOTES", false)
	_icon.visible = (icon_tex != null)
	_icon.texture = icon_tex
	if _bestiary_material == null:
		_bestiary_material = ShaderMaterial.new()
		_bestiary_material.shader = BESTIARY_ICON_SHADER
		_bestiary_material.set_shader_parameter(&"outline_width", 3.2)
	_bestiary_material.set_shader_parameter(&"is_discovered", discovered)
	_icon.material = _bestiary_material

	_set_fields(
		"CLASSIFIED ANOMALY" if is_secret else data.category.to_upper(),
		data.display_name if discovered else ("Classified Item" if is_secret else "Undiscovered Item"),
		data.description if (discovered and data.description != "") else "Search luggage to discover this item.",
		"%d CR" % data.base_value if discovered else "---",
		{1: "TYPICAL", 2: "UNCOMMON", 3: "RARE"}.get(data.rarity, "ITEM") if discovered else "UNKNOWN"
	)
	var rows: Array[Dictionary] = []
	if discovered:
		rows.append({"text": "Material: %s" % data.material_type.capitalize(), "color": COLOR_INK, "icon": null})
	if discovered and data.protected_shipment:
		rows.append({"text": "[!] Protected · Manual review", "color": COLOR_ERR, "icon": null})
	_set_req_rows(rows)


func show_achievement(achievement_id: StringName, economy: DirectiveEconomy) -> void:
	var entries: Array[Dictionary] = economy.get_achievement_entries() if economy != null else []
	var selected: Dictionary = entries[0] if not entries.is_empty() else {}
	for entry: Dictionary in entries:
		if entry["id"] == achievement_id:
			selected = entry
			break
	var unlocked: bool = bool(selected.get("unlocked", false))
	_set_chrome(["Progress:", "Status:"], "REQUIREMENT", false)
	_icon.visible = false
	_icon.material = null
	_set_fields(
		"ACHIEVEMENT",
		String(selected.get("title", "Achievement")),
		String(selected.get("desc", "")),
		"%d / %d" % [int(selected.get("progress", 0)), int(selected.get("target", 1))],
		"UNLOCKED" if unlocked else "LOCKED"
	)
	_set_req_rows([{"text": "%s  %s" % ["[✓]" if unlocked else "[ ]", String(selected.get("cond", ""))], "color": COLOR_OK if unlocked else COLOR_INK, "icon": null}])


func animate_refresh() -> void:
	UiFeedback.kill_tween(_insp_tween)
	_insp_tween = create_tween().set_parallel(true)
	if _icon.visible:
		_icon.pivot_offset = _icon.size * 0.5
		_icon.scale = Vector2(0.80, 0.80)
		_icon.rotation_degrees = -5.0
		_icon.modulate.a = 0.2
		_insp_tween.tween_property(_icon, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_insp_tween.tween_property(_icon, "rotation_degrees", 0.0, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_insp_tween.tween_property(_icon, "modulate:a", 1.0, 0.16)
	var text_nodes: Array[Control] = [_category, _title, _desc]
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


func show_toast(message: String, is_success: bool) -> void:
	if _toast_log == null:
		return
	_toast_log.text = message
	UiFeedback.kill_tween(_toast_tween)
	_toast_log.pivot_offset = _toast_log.size * 0.5
	_toast_log.modulate = Color(0.11, 0.45, 0.22, 0.0) if is_success else Color(0.72, 0.2, 0.16, 0.0)
	_toast_log.scale = Vector2(0.97, 0.97)
	_toast_tween = create_tween().set_parallel(true)
	_toast_tween.tween_property(_toast_log, "modulate:a", 1.0, 0.14)
	_toast_tween.tween_property(_toast_log, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_toast_tween.tween_property(_toast_log, "modulate:a", 0.0, 0.35).set_delay(3.0)


func _build_requirement_entries(prod: EquipmentProduct, nodes_by_id: Dictionary, economy: DirectiveEconomy) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	var prereqs: Array[StringName] = []
	if prod.required_equipment != &"":
		prereqs.append(prod.required_equipment)
	if prod.id == &"vacuum":
		prereqs.append(&"conveyor")
	for req_id: StringName in prereqs:
		entries.append(_make_equip_req(req_id, "", nodes_by_id, economy))
	if prod.required_tool != &"":
		entries.append(_make_equip_req(prod.required_tool, "Tool: ", nodes_by_id, economy))
	if prod.required_stat_key != &"" and prod.required_stat_count > 0:
		var cur: int = economy.get_tool_experience(prod.required_stat_key) if economy != null else 0
		var met: bool = cur >= prod.required_stat_count
		var label: String = prod.required_stat_label if not prod.required_stat_label.is_empty() else String(prod.required_stat_key)
		entries.append({"text": "%s  %s (%d/%d)" % ["[✓]" if met else "[ ]", label, mini(cur, prod.required_stat_count), prod.required_stat_count], "met": met, "color": COLOR_OK if met else COLOR_ERR, "icon": null})
	return entries


func _make_equip_req(req_id: StringName, prefix: String, nodes_by_id: Dictionary, economy: DirectiveEconomy) -> Dictionary:
	var req_prod: EquipmentProduct = DirectiveEconomy.EQUIPMENT_CATALOG.find_product(req_id)
	var met: bool = economy != null and economy.owns_equipment(req_id)
	var req_card: TechTreeNode = nodes_by_id.get(req_id) as TechTreeNode
	return {
		"text": "%s  %s%s" % ["[✓]" if met else "[ ]", prefix, req_prod.display_name if req_prod != null else String(req_id)],
		"met": met,
		"color": COLOR_OK if met else COLOR_ERR,
		"icon": req_card.icon_texture if req_card != null else null,
	}


func _set_chrome(keys: Array[String], reqs_head: String, show_buy: bool) -> void:
	for i: int in range(_spec_keys.size()):
		_spec_keys[i].text = keys[i]
	_reqs_head.text = reqs_head
	_stamp_btn_wrap.visible = show_buy


func _set_fields(cat: String, title: String, desc: String, price_txt: String, status_txt: String) -> void:
	_category.text = cat
	_title.text = title
	_desc.text = desc
	_price.text = price_txt
	_status.text = status_txt


func _set_req_rows(entries: Array[Dictionary]) -> void:
	_reqs_box.visible = not entries.is_empty()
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
