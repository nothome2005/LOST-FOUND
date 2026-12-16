class_name HudToolHotbar
extends PanelContainer

## Renders the inspection tool hotbar slots and emits selection events.

signal tool_slot_pressed(tool_id: StringName)

@onready var _tool_slots: HBoxContainer = get_node_or_null("%ToolSlots") as HBoxContainer
@onready var _directives: DirectiveEconomy = get_node_or_null("/root/Directives") as DirectiveEconomy

var _normal_style: StyleBox
var _active_style: StyleBox
var _uv_on_style: StyleBox
var _equipped_tool: StringName = &""
var _uv_active: bool = false
var _carrying_item: bool = false
var _overlay_open: bool = false


func _ready() -> void:
	if _directives != null:
		_directives.equipment_availability_changed.connect(refresh)
		_directives.equipment_purchased.connect(func(_id: StringName) -> void: refresh())
	if _tool_slots != null:
		for child: Node in _tool_slots.get_children():
			if child is Button:
				var id: StringName = child.get_meta(&"tool_id", &"")
				(child as Button).pressed.connect(func() -> void: _on_slot_clicked(id))
	refresh()


func configure_styles(normal_style: StyleBox, active_style: StyleBox, uv_on_style: StyleBox) -> void:
	_normal_style = normal_style
	_active_style = active_style
	_uv_on_style = uv_on_style
	refresh()


func set_state(equipped_id: StringName, uv_active: bool, carrying: bool) -> void:
	_equipped_tool = equipped_id
	_uv_active = uv_active
	_carrying_item = carrying
	refresh()


func set_overlay_open(open: bool) -> void:
	_overlay_open = open
	visible = not _overlay_open


func get_equipped_tool() -> StringName:
	return _equipped_tool


func has_tool_in_hand() -> bool:
	return _equipped_tool != &"" and not _carrying_item


func get_slot_control(tool_id: StringName) -> Control:
	if _tool_slots == null:
		return null
	for child: Node in _tool_slots.get_children():
		if child.get_meta(&"tool_id", &"") == tool_id:
			return child as Control
	return null


func refresh() -> void:
	if _tool_slots == null:
		return
	visible = not _overlay_open
	modulate.a = 0.48 if _carrying_item else 1.0
	for child: Node in _tool_slots.get_children():
		var btn: Button = child as Button
		if btn == null:
			continue
		var id: StringName = btn.get_meta(&"tool_id", &"")
		var active: bool = _directives != null and _directives.is_equipment_active(id)
		var is_selected: bool = active and (_equipped_tool == id)
		var is_uv_lit: bool = active and (id == &"uv_light" and is_selected and _uv_active and not _carrying_item)
		btn.visible = true
		btn.disabled = not active
		btn.text = ""
		btn.set_meta(&"selected", is_selected)
		btn.set_meta(&"uv_lit", is_uv_lit)
		var style: StyleBox = _uv_on_style if is_uv_lit else (_active_style if is_selected else _normal_style)
		if style != null:
			btn.add_theme_stylebox_override(&"normal", style)
			if is_selected:
				btn.add_theme_stylebox_override(&"hover", style)
			else:
				btn.remove_theme_stylebox_override(&"hover")
		var icon_rect: TextureRect = btn.get_node_or_null("IconPad/Icon") as TextureRect
		var num_label: Label = btn.get_node_or_null("SlotNumPad/SlotNum") as Label
		if icon_rect != null:
			icon_rect.visible = active
			if active:
				icon_rect.modulate = Color(0.88, 0.76, 1.0) if is_uv_lit else (Color(0.99, 0.85, 0.46) if is_selected else Color(0.84, 0.89, 0.86, 0.92))
		if num_label != null:
			var num_color: Color = Color(0.68, 0.74, 0.72, 0.45) if not active else (Color(0.86, 0.74, 1.0) if is_uv_lit else (Color(0.99, 0.85, 0.46) if is_selected else Color(0.68, 0.74, 0.72, 0.85)))
			num_label.add_theme_color_override(&"font_color", num_color)


func _on_slot_clicked(tool_id: StringName) -> void:
	if tool_id == &"":
		return
	tool_slot_pressed.emit(tool_id)
	var tools: Node = get_tree().get_first_node_in_group(&"inspection_uv_lamp")
	if tools != null and not tool_slot_pressed.is_connected(Callable(tools, &"select_tool")):
		tools.call(&"select_tool", tool_id)
