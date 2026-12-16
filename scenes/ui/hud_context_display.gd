class_name HudContextDisplay
extends VBoxContainer

## Displays interaction context notes, 3D-projected focus tags, carry status, and crosshair state.

@onready var _context_panel: PanelContainer = %ContextPanel
@onready var _context_clearance: Control = %ContextClearance
@onready var _item_badge_label: Label = %ItemBadge
@onready var _item_name_label: Label = %ItemName
@onready var _desc_rule: ColorRect = get_node_or_null("%DescRule") as ColorRect
@onready var _item_description_label: Label = %ItemDescription
@onready var _action_strip: Control = get_node_or_null("%ActionStrip") as Control
@onready var _action_label: Label = %Action
@onready var _carry_status: Label = %CarryStatus
@onready var _crosshair: Label = %Crosshair
@onready var _focus_tag: PanelContainer = %FocusTag
@onready var _focus_name_label: Label = %FocusName
@onready var _focus_action_label: Label = %FocusAction

var _focus_target: Node3D
var _focus_height: float = 0.4
var _context_active: bool = false
var _tool_in_hand: bool = false
var _overlay_open: bool = false


func _ready() -> void:
	set_tool_clearance(false)


func _process(_delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	var tagged: bool = not _tool_in_hand and _context_active and is_instance_valid(_focus_target) and camera != null
	if tagged:
		var anchor: Vector3 = _focus_target.global_position + Vector3.UP * _focus_height * 0.45
		tagged = not camera.is_position_behind(anchor)
		if tagged:
			_focus_tag.reset_size()
			var view: Vector2 = get_viewport().get_visible_rect().size
			var sz: Vector2 = _focus_tag.size
			var pt: Vector2 = camera.unproject_position(anchor) + Vector2(-sz.x * 0.5, 12.0)
			_focus_tag.position = Vector2(clampf(pt.x, 12.0, view.x - sz.x - 12.0), clampf(pt.y, 12.0, view.y - sz.y - 12.0))
	_focus_tag.visible = tagged and not _overlay_open
	_context_panel.visible = _context_active and not tagged and not _overlay_open


func show_context(item_name: String, action: String, carrying: bool) -> void:
	_context_active = not item_name.is_empty()
	_context_panel.visible = _context_active
	var clean_name: String = item_name
	var badge_text: String = ""
	if item_name.begins_with("[") and "\n" in item_name:
		var split_idx: int = item_name.find("\n")
		badge_text = item_name.substr(0, split_idx).strip_edges()
		clean_name = item_name.substr(split_idx + 1).strip_edges()
	var desc_text: String = ""
	var clean_action: String = action
	if "\n\n" in action:
		var parts: PackedStringArray = action.split("\n\n", false, 1)
		desc_text = parts[0].strip_edges()
		clean_action = parts[1].strip_edges() if parts.size() > 1 else ""
	if _item_badge_label != null:
		var clean_badge: String = badge_text.trim_prefix("[").trim_suffix("]").strip_edges().replace("  ·  ", " · ")
		_item_badge_label.visible = not clean_badge.is_empty()
		_item_badge_label.text = clean_badge
	_item_name_label.text = clean_name
	if _desc_rule != null:
		_desc_rule.visible = not desc_text.is_empty()
	if _item_description_label != null:
		_item_description_label.visible = not desc_text.is_empty()
		_item_description_label.text = desc_text
	if _action_strip != null:
		_action_strip.visible = not clean_action.is_empty()
	_action_label.text = _format_action_line(clean_action)
	_context_panel.reset_size()
	_context_panel.pivot_offset = _context_panel.size * 0.5
	if not clean_name.is_empty():
		var tilt_slot: int = posmod(clean_name.hash(), 5)
		_context_panel.rotation = [-0.026, -0.015, 0.014, -0.021, 0.009][tilt_slot]
	_focus_name_label.text = clean_name
	_focus_action_label.text = clean_action if not clean_action.is_empty() else action
	_focus_tag.reset_size()
	_carry_status.text = "CARRYING LUGGAGE" if carrying else "HANDS EMPTY"
	_crosshair.text = "○" if not item_name.is_empty() else "·"


func show_focus_target(target: Node3D) -> void:
	_focus_target = target
	_focus_height = _visual_height(target)


func set_tool_clearance(tool_in_hand: bool) -> void:
	_tool_in_hand = tool_in_hand
	size_flags_vertical = Control.SIZE_SHRINK_END
	if _context_clearance != null:
		_context_clearance.visible = true
		_context_clearance.custom_minimum_size.y = 48.0 if tool_in_hand else 8.0


func set_overlay_open(open: bool) -> void:
	_overlay_open = open
	if open:
		_focus_tag.visible = false
		_context_panel.visible = false


func _visual_height(target: Node3D) -> float:
	if target == null:
		return 0.4
	var bounds: AABB
	var measured: bool = false
	for node: Node in target.find_children("*", "MeshInstance3D", true, false):
		var mesh: MeshInstance3D = node
		var mb: AABB = mesh.global_transform * mesh.get_aabb()
		bounds = mb if not measured else bounds.merge(mb)
		measured = true
	return clampf(bounds.end.y - target.global_position.y, 0.12, 1.4) if measured else 0.4


func _format_action_line(raw: String) -> String:
	if raw.is_empty():
		return ""
	var parts: PackedStringArray = raw.split("   ", false)
	var formatted: PackedStringArray = []
	for part: String in parts:
		var item: String = part.strip_edges().replace("  ·  ", "\u00A0·\u00A0").replace(" · ", "\u00A0·\u00A0")
		if not item.is_empty():
			formatted.append(item)
	return "  /  ".join(formatted)
