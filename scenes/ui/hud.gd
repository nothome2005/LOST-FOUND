extends CanvasLayer

signal resume_requested
signal quit_requested
signal tool_slot_pressed(tool_id: StringName)
signal dossier_opened

const BALANCE_DELTA_BADGE_SCENE: PackedScene = preload("res://scenes/ui/balance_delta_badge.tscn")
const BALANCE_BG_BASE := Color(0.945, 0.91, 0.835, 0.97)
const BALANCE_BORDER_BASE := Color(0.45, 0.36, 0.24, 0.88)
const BALANCE_TEXT_BASE := Color(0.1, 0.08, 0.055, 1.0)
const BALANCE_ICON_BASE := Color(0.32, 0.22, 0.12, 0.95)
const BALANCE_CREDIT_ACCENT := Color(0.11, 0.44, 0.22, 1.0)
const BALANCE_FINE_ACCENT := Color(0.68, 0.14, 0.12, 1.0)
const BALANCE_ORDER_ACCENT := Color(0.58, 0.36, 0.12, 1.0)

@export_group("Inspection Cursor")
@export var inspection_cursors: Dictionary[StringName, Texture2D]
@export var inspection_cursor_hotspot: Vector2 = Vector2(16, 16)
@export_group("Debug HUD")
@export var debug_hud_enabled: bool = false
@export_group("Tool Hotbar")
@export var tool_slot_normal_style: StyleBox
@export var tool_slot_active_style: StyleBox
@export var tool_slot_uv_on_style: StyleBox

@onready var context_panel: PanelContainer = %ContextPanel
@onready var _context_dock: VBoxContainer = %ContextDock
@onready var _context_clearance: Control = %ContextClearance
@onready var item_badge_label: Label = %ItemBadge
@onready var item_name_label: Label = %ItemName
@onready var _desc_rule: ColorRect = get_node_or_null("%DescRule") as ColorRect
@onready var item_description_label: Label = %ItemDescription
@onready var _action_strip: Control = get_node_or_null("%ActionStrip") as Control
@onready var action_label: Label = %Action
@onready var carry_status: Label = %CarryStatus
@onready var crosshair: Label = %Crosshair
@onready var pause_overlay: ColorRect = %PauseOverlay
@onready var folder_wrapper: VBoxContainer = %FolderWrapper
@onready var folder_tab_title: Label = %TabTitle
@onready var pause_page: VBoxContainer = %PausePage
@onready var resume_button: Button = %ResumeButton
@onready var settings_button: Button = %SettingsButton
@onready var quit_button: Button = %QuitButton
@onready var tutorial_hints_check: CheckButton = %PauseTutorialHints
@onready var settings_menu: SettingsMenu = %SettingsMenu
@onready var focus_tag: PanelContainer = %FocusTag
@onready var focus_name_label: Label = %FocusName
@onready var focus_action_label: Label = %FocusAction
@onready var hud_balance_label: Label = get_node_or_null("%HudBalanceLabel") as Label
@onready var _balance_card: PanelContainer = get_node_or_null("%BalanceCard") as PanelContainer
@onready var _credits_icon: TextureRect = get_node_or_null("%CreditsIcon") as TextureRect
@onready var _balance_delta_feed: VBoxContainer = get_node_or_null("%BalanceDeltaFeed") as VBoxContainer
@onready var hud_toast_label: Label = get_node_or_null("%HudToastLabel") as Label
@onready var _hud_layout: Control = get_node_or_null("%Layout") as Control
@onready var _crosshair_center: Control = get_node_or_null("%CrosshairCenter") as Control
@onready var _tool_hotbar: PanelContainer = get_node_or_null("%ToolHotbar") as PanelContainer
@onready var _tool_slots: HBoxContainer = get_node_or_null("%ToolSlots") as HBoxContainer
@onready var _tech_tree_hud_badge: PanelContainer = get_node_or_null("%TechTreeHudBadge") as PanelContainer
@onready var _tech_tree_hud_btn: Button = get_node_or_null("%TechTreeHudBtn") as Button
@onready var _tech_tree_notify_dot: ColorRect = get_node_or_null("%TechTreeNotifyDot") as ColorRect
@onready var _achievement_toast: PanelContainer = get_node_or_null("%AchievementToast") as PanelContainer
@onready var _achievement_toast_title: Label = get_node_or_null("%AchievementToastTitle") as Label
@onready var _achievement_toast_desc: Label = get_node_or_null("%AchievementToastDesc") as Label
@onready var _speech_panel: PanelContainer = get_node_or_null("%SpeechPanel") as PanelContainer
@onready var _speech_label: Label = get_node_or_null("%SpeechLabel") as Label
@onready var _debug_brand: Control = get_node_or_null("%Brand") as Control
@onready var _debug_terminal_name: Control = get_node_or_null("%TerminalName") as Control
@onready var _debug_footer: Control = get_node_or_null("%Footer") as Control
@onready var tech_tree_overlay: TechTreeOverlay = get_node_or_null("%TechTreeOverlay") as TechTreeOverlay
@onready var _directives: DirectiveEconomy = get_node_or_null("/root/Directives") as DirectiveEconomy
@onready var _settings: GameSettings = get_node_or_null("/root/Settings") as GameSettings

var _toast_tween: Tween
var _balance_roll_tween: Tween
var _balance_fx_tween: Tween
var _balance_card_style: StyleBoxFlat
var _balance_card_base_x: float = 228.0
var _displayed_balance: int = -1
var _last_known_balance: int = -1
var _speech_tween: Tween
var _achievement_tween: Tween
var _achievement_queue: Array[Dictionary] = []
var _achievement_showing: bool = false
var _badge_pulse_tween: Tween
var _tech_tree_open: bool = false
var _equipped_tool: StringName = &""
var _uv_active: bool = false
var _carrying_item: bool = false
var _inspection_cursor_active: bool = false
var _focus_target: Node3D
var _focus_height: float = 0.4
var _context_active: bool = false
var _folder_tween: Tween
var _page_tween: Tween


func _ready() -> void:
	for btn: Button in [resume_button, settings_button, quit_button]:
		UiFeedback.attach_button(btn)
	if _balance_card != null:
		_balance_card_base_x = _balance_card.position.x
		var base_style: StyleBoxFlat = _balance_card.get_theme_stylebox(&"panel") as StyleBoxFlat
		if base_style != null:
			_balance_card_style = base_style.duplicate() as StyleBoxFlat
			_balance_card.add_theme_stylebox_override(&"panel", _balance_card_style)
	if _directives != null:
		_directives.balance_changed.connect(_on_directives_balance_changed)
		_directives.notification_posted.connect(_on_directives_notification)
		_directives.equipment_availability_changed.connect(_refresh_tool_hotbar)
		_directives.equipment_purchased.connect(func(_id: StringName) -> void: _refresh_tool_hotbar())
		_directives.achievement_unlocked.connect(_on_achievement_unlocked)
		_directives.balance_changed.connect(func(_b: int) -> void: _refresh_tech_tree_badge())
		_directives.equipment_availability_changed.connect(_refresh_tech_tree_badge)
		_directives.equipment_purchased.connect(func(_id: StringName) -> void: _refresh_tech_tree_badge())
		_last_known_balance = _directives.balance
		_displayed_balance = _directives.balance
		_set_balance_label(_directives.balance)
	if _tool_slots != null:
		for child: Node in _tool_slots.get_children():
			if child is Button:
				var id: StringName = child.get_meta(&"tool_id", &"")
				(child as Button).pressed.connect(func() -> void: _on_tool_slot_clicked(id))
	if tech_tree_overlay != null:
		tech_tree_overlay.closed.connect(_on_tech_tree_closed)
	if _tech_tree_hud_btn != null:
		_tech_tree_hud_btn.pressed.connect(toggle_tech_tree)
		UiFeedback.attach_button(_tech_tree_hud_btn)
	if _settings != null and not _settings.visual_style_changed.is_connected(_on_visual_style_changed):
		_settings.visual_style_changed.connect(_on_visual_style_changed)
	_refresh_tool_hotbar()
	_refresh_tech_tree_badge()
	_refresh_context_dock()
	_apply_debug_hud_visibility()


func _on_visual_style_changed(style_id: StringName) -> void:
	if _settings == null:
		return
	var preset: VisualStylePreset = _settings.get_visual_style_preset(style_id)
	var style_name: String = preset.display_name if preset != null else String(style_id)
	_show_toast("[ STYLE %d/%d: %s  ·  [ / ] switch · \\ reset ]" % [_settings.get_active_visual_style_index() + 1, _settings.get_visual_style_presets().size(), style_name], true)


func _on_directives_balance_changed(new_balance: int) -> void:
	if _last_known_balance < 0:
		_last_known_balance = new_balance
		_displayed_balance = new_balance
		_set_balance_label(new_balance)
		return
	var delta: int = new_balance - _last_known_balance
	_last_known_balance = new_balance
	if delta == 0:
		return
	if _tech_tree_open:
		_displayed_balance = new_balance
		_set_balance_label(new_balance)
		return
	_play_balance_roll(new_balance)
	_play_balance_feedback(delta, delta < 0)
	_spawn_balance_delta(delta, delta < 0)


func _on_directives_notification(title: String, message: String, is_success: bool) -> void:
	if title == "ACHIEVEMENT UNLOCKED":
		return
	_show_toast("[ %s: %s ]" % [title, message], false, Color(0.55, 0.96, 0.68, 1.0) if is_success else Color(1.0, 0.48, 0.44, 1.0))
	if not is_success and _last_known_balance == 0 and not _tech_tree_open and (title.contains("MISSED") or title.contains("ERROR") or title.contains("BREACH")):
		_play_balance_feedback(0, true)
		_spawn_balance_delta(0, true)


func _set_balance_label(amount: int) -> void:
	if hud_balance_label != null:
		hud_balance_label.text = "%d CR" % amount


func _play_balance_roll(target_balance: int) -> void:
	_kill_tween(_balance_roll_tween)
	var start_val: int = _displayed_balance if _displayed_balance >= 0 else target_balance
	_displayed_balance = target_balance
	_balance_roll_tween = create_tween()
	_balance_roll_tween.tween_method(func(v: float) -> void: _set_balance_label(int(round(v))), float(start_val), float(target_balance), 0.42).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _play_balance_feedback(delta: int, is_fine: bool) -> void:
	if _balance_card == null:
		return
	_kill_tween(_balance_fx_tween)
	_balance_card.pivot_offset = _balance_card.size * 0.5
	_balance_card.position.x = _balance_card_base_x
	var accent: Color = BALANCE_FINE_ACCENT if is_fine else (BALANCE_CREDIT_ACCENT if delta > 0 else BALANCE_ORDER_ACCENT)
	var duration: float = 0.72 if is_fine else 0.55

	_balance_fx_tween = create_tween().set_parallel(true)
	if _balance_card_style != null:
		_balance_card_style.border_color = accent
		_balance_card_style.bg_color = Color(0.97, 0.84, 0.82, 0.98) if is_fine else Color(0.86, 0.95, 0.86, 0.98)
		_balance_fx_tween.tween_property(_balance_card_style, "border_color", BALANCE_BORDER_BASE, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_balance_fx_tween.tween_property(_balance_card_style, "bg_color", BALANCE_BG_BASE, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if hud_balance_label != null:
		hud_balance_label.add_theme_color_override(&"font_color", accent)
		_balance_fx_tween.tween_method(func(c: Color) -> void: hud_balance_label.add_theme_color_override(&"font_color", c), accent, BALANCE_TEXT_BASE, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_balance_card.scale = Vector2(1.06, 1.06) if is_fine else Vector2(1.1, 1.1)
	_balance_fx_tween.tween_property(_balance_card, "scale", Vector2.ONE, 0.28 if is_fine else 0.30).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if is_fine:
		var shake: Tween = _balance_card.create_tween()
		for offset_x: float in [7.0, -6.0, 5.0, -3.5, 2.0, 0.0]:
			shake.tween_property(_balance_card, "position:x", _balance_card_base_x + offset_x, 0.048)
		if _credits_icon != null:
			_credits_icon.modulate = accent
			_balance_fx_tween.tween_property(_credits_icon, "modulate", BALANCE_ICON_BASE, duration)
	elif _credits_icon != null:
		_credits_icon.pivot_offset = _credits_icon.size * 0.5
		_credits_icon.scale = Vector2(1.24, 1.24)
		_credits_icon.rotation_degrees = -14.0
		_balance_fx_tween.tween_property(_credits_icon, "scale", Vector2.ONE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_balance_fx_tween.tween_property(_credits_icon, "rotation_degrees", 0.0, 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _spawn_balance_delta(delta: int, is_fine: bool) -> void:
	if _balance_delta_feed == null or BALANCE_DELTA_BADGE_SCENE == null:
		return
	while _balance_delta_feed.get_child_count() >= 3:
		var oldest: Node = _balance_delta_feed.get_child(0)
		_balance_delta_feed.remove_child(oldest)
		oldest.queue_free()
	var badge: PanelContainer = BALANCE_DELTA_BADGE_SCENE.instantiate() as PanelContainer
	if badge == null:
		return
	var accent: Color = BALANCE_FINE_ACCENT if is_fine else (BALANCE_CREDIT_ACCENT if delta > 0 else BALANCE_ORDER_ACCENT)
	var style: StyleBoxFlat = badge.get_theme_stylebox(&"panel") as StyleBoxFlat
	if style != null:
		var inst_style: StyleBoxFlat = style.duplicate() as StyleBoxFlat
		inst_style.border_color = accent
		inst_style.bg_color = Color(0.18, 0.05, 0.05, 0.95) if is_fine else Color(0.055, 0.11, 0.085, 0.94)
		badge.add_theme_stylebox_override(&"panel", inst_style)
	var tag_lbl: Label = badge.get_node_or_null("Row/TagLabel") as Label
	var amt_lbl: Label = badge.get_node_or_null("Row/AmountLabel") as Label
	if tag_lbl != null:
		tag_lbl.text = "FINE!" if is_fine else ("CREDIT" if delta > 0 else "ORDER")
		tag_lbl.add_theme_color_override(&"font_color", Color(1.0, 0.72, 0.7, 0.95) if is_fine else Color(0.84, 0.9, 0.85, 0.9))
	if amt_lbl != null:
		amt_lbl.text = ("-%d CR" % absi(delta)) if is_fine else ("+%d CR" % delta if delta > 0 else "%d CR" % delta)
		amt_lbl.add_theme_color_override(&"font_color", accent)
	_balance_delta_feed.add_child(badge)
	_play_popup_toast(badge, 0.76, 0.14, 0.22, 1.65 if is_fine else 1.25, 0.32, badge.queue_free)


func _show_toast(message: String, pause_safe: bool, tint: Color = Color.WHITE) -> void:
	if hud_toast_label == null:
		return
	hud_toast_label.text = message
	hud_toast_label.visible = true
	hud_toast_label.modulate = tint
	_kill_tween(_toast_tween)
	_toast_tween = create_tween()
	if pause_safe:
		_toast_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_toast_tween.tween_interval(2.5)
	_toast_tween.tween_property(hud_toast_label, "modulate:a", 0.0, 0.5)
	_toast_tween.tween_callback(func() -> void: hud_toast_label.visible = false)


func show_tutorial_review_alert() -> void:
	_show_toast("SIR, YOU NEED TO SEE THIS!", false, Color(1.0, 0.52, 0.55))


func show_speech(line: String, quoted: bool = true) -> void:
	if _speech_panel == null or _speech_label == null:
		return
	_speech_label.text = "\"%s\"" % line if quoted else line
	_kill_tween(_speech_tween)
	_speech_tween = _play_popup_toast(_speech_panel, 0.94, 0.16, 0.22, 2.6, 0.35, func() -> void: _speech_panel.visible = false)


func _on_achievement_unlocked(achievement_id: StringName, title: String) -> void:
	if _achievement_toast == null:
		return
	var desc: String = ""
	for def: Dictionary in DirectiveEconomy.ACHIEVEMENT_CATALOG.entries:
		if def.get("id", &"") == achievement_id:
			desc = String(def.get("desc", ""))
			break
	_achievement_queue.append({"id": achievement_id, "title": title, "desc": desc})
	if not _achievement_showing:
		_show_next_achievement_toast()


func _show_next_achievement_toast() -> void:
	if _achievement_toast == null or _achievement_queue.is_empty():
		_achievement_showing = false
		return
	_achievement_showing = true
	var entry: Dictionary = _achievement_queue.pop_front()
	if _achievement_toast_title != null:
		_achievement_toast_title.text = String(entry.get("title", "Achievement Unlocked"))
	if _achievement_toast_desc != null:
		_achievement_toast_desc.text = String(entry.get("desc", ""))
	_kill_tween(_achievement_tween)
	_achievement_tween = _play_popup_toast(_achievement_toast, 0.88, 0.22, 0.28, 3.4, 0.35, func() -> void:
		_achievement_toast.visible = false
		_show_next_achievement_toast())


func show_context(item_name: String, action: String, carrying: bool) -> void:
	_context_active = not item_name.is_empty()
	if context_panel != null:
		context_panel.visible = _context_active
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
	if item_badge_label != null:
		var clean_badge: String = badge_text.trim_prefix("[").trim_suffix("]").strip_edges().replace("  ·  ", " · ")
		item_badge_label.visible = not clean_badge.is_empty()
		item_badge_label.text = clean_badge
	item_name_label.text = clean_name
	if _desc_rule != null:
		_desc_rule.visible = not desc_text.is_empty()
	if item_description_label != null:
		item_description_label.visible = not desc_text.is_empty()
		item_description_label.text = desc_text
	if _action_strip != null:
		_action_strip.visible = not clean_action.is_empty()
	action_label.text = _format_action_line(clean_action)
	if context_panel != null:
		context_panel.reset_size()
		context_panel.pivot_offset = context_panel.size * 0.5
		if not clean_name.is_empty():
			var tilt_slot: int = posmod(clean_name.hash(), 5)
			context_panel.rotation = [-0.026, -0.015, 0.014, -0.021, 0.009][tilt_slot]
	focus_name_label.text = clean_name
	focus_action_label.text = clean_action if not clean_action.is_empty() else action
	focus_tag.reset_size()
	carry_status.text = "CARRYING LUGGAGE" if carrying else "HANDS EMPTY"
	crosshair.text = "○" if not item_name.is_empty() else "·"


func show_focus_target(target: Node3D) -> void:
	_focus_target = target
	_focus_height = _visual_height(target)


func _process(_delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	var tagged: bool = not _has_tool_in_hand() and _context_active and is_instance_valid(_focus_target) and camera != null
	if tagged:
		var anchor: Vector3 = _focus_target.global_position + Vector3.UP * _focus_height * 0.45
		tagged = not camera.is_position_behind(anchor)
		if tagged:
			focus_tag.reset_size()
			var view: Vector2 = get_viewport().get_visible_rect().size
			var sz: Vector2 = focus_tag.size
			var pt: Vector2 = camera.unproject_position(anchor) + Vector2(-sz.x * 0.5, 12.0)
			focus_tag.position = Vector2(clampf(pt.x, 12.0, view.x - sz.x - 12.0), clampf(pt.y, 12.0, view.y - sz.y - 12.0))
	focus_tag.visible = tagged and not _tech_tree_open
	context_panel.visible = _context_active and not tagged and not _tech_tree_open


func _unhandled_input(event: InputEvent) -> void:
	if OS.is_debug_build() and event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_F3:
		set_debug_hud(not debug_hud_enabled)
		get_viewport().set_input_as_handled()
		return
	if tech_tree_overlay == null:
		return
	if event.is_action_pressed(&"toggle_tech_tree"):
		var skill_check: Node = get_tree().get_first_node_in_group(&"lockpick_skill_check")
		if get_tree().paused or (skill_check != null and bool(skill_check.call(&"is_active"))):
			return
		toggle_tech_tree()
		get_viewport().set_input_as_handled()
	elif _tech_tree_open and (event.is_action_pressed(&"pause") or event.is_action_pressed(&"ui_cancel")):
		close_tech_tree()
		get_viewport().set_input_as_handled()


func toggle_tech_tree() -> void:
	if _tech_tree_open:
		close_tech_tree()
	else:
		open_tech_tree()


func open_tech_tree() -> void:
	if tech_tree_overlay == null or _tech_tree_open:
		return
	_tech_tree_open = true
	_sync_hud_visibility()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().call_group(&"player", &"set_terminal_open", true)
	tech_tree_overlay.open()
	dossier_opened.emit()


func close_tech_tree() -> void:
	if tech_tree_overlay != null and _tech_tree_open:
		tech_tree_overlay.close()


func is_tech_tree_open() -> bool:
	return _tech_tree_open


func get_active_tab() -> StringName:
	return tech_tree_overlay.get_active_tab() if _tech_tree_open else &""


func get_dossier_browse_product(suggest_tool: bool = true) -> StringName:
	return tech_tree_overlay.get_tutorial_browse_product(suggest_tool) if _tech_tree_open else &""


func get_equipped_tool() -> StringName:
	return _equipped_tool


func is_tutorial_order_target(target: Control) -> bool:
	return _tech_tree_open and tech_tree_overlay.is_tutorial_order_target(target)


func is_tutorial_requirement_target(target: Control) -> bool:
	return _tech_tree_open and tech_tree_overlay.is_tutorial_requirement_target(target)


func get_tutorial_target(id: StringName) -> Control:
	if id == &"catalog":
		return tech_tree_overlay.get_catalog_tab() if _tech_tree_open else null
	if id == &"close_dossier":
		return tech_tree_overlay.get_tutorial_close_target() if _tech_tree_open else null
	if id == &"dossier":
		return _tech_tree_hud_badge
	if id == &"balance":
		return hud_balance_label
	if _tech_tree_open:
		return tech_tree_overlay.get_tutorial_product_target(id)
	for child: Node in _tool_slots.get_children():
		if child.get_meta(&"tool_id", &"") == id:
			return child as Control
	return null


func _on_tech_tree_closed() -> void:
	_tech_tree_open = false
	_sync_hud_visibility()
	get_tree().call_group(&"player", &"set_terminal_open", false)
	var player_node: Node = get_tree().get_first_node_in_group(&"player")
	if not get_tree().paused and not (player_node != null and bool(player_node.call(&"is_inspecting"))):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _apply_debug_hud_visibility() -> void:
	for ctrl: Control in [_debug_brand, _debug_terminal_name, carry_status, _debug_footer]:
		if ctrl != null:
			ctrl.visible = debug_hud_enabled


func set_debug_hud(enabled: bool) -> void:
	debug_hud_enabled = enabled
	_apply_debug_hud_visibility()


func _sync_hud_visibility() -> void:
	for ctrl: Control in [_hud_layout, _crosshair_center, _tool_hotbar, _tech_tree_hud_badge, _balance_card, _balance_delta_feed]:
		if ctrl != null:
			ctrl.visible = not _tech_tree_open
	if _tech_tree_open:
		for ctrl: Control in [focus_tag, context_panel, _speech_panel]:
			if ctrl != null:
				ctrl.visible = false


func _refresh_tech_tree_badge() -> void:
	if _tech_tree_hud_badge == null or _tech_tree_notify_dot == null:
		return
	var can_buy_any: bool = false
	if _directives != null:
		for prod: EquipmentProduct in DirectiveEconomy.EQUIPMENT_CATALOG.products:
			if not _directives.owns_equipment(prod.id) and _directives.are_all_requirements_met(prod.id) and _directives.balance >= prod.price:
				can_buy_any = true
				break
	_tech_tree_notify_dot.visible = can_buy_any
	_kill_tween(_badge_pulse_tween)
	if can_buy_any:
		_tech_tree_notify_dot.modulate.a = 1.0
		_badge_pulse_tween = create_tween().set_loops()
		_badge_pulse_tween.tween_property(_tech_tree_notify_dot, "modulate:a", 0.35, 0.7)
		_badge_pulse_tween.tween_property(_tech_tree_notify_dot, "modulate:a", 1.0, 0.7)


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


func show_pause(value: bool) -> void:
	_kill_tween(_folder_tween)
	pause_overlay.visible = value
	if not value:
		return
	_show_pause_page()
	resume_button.grab_focus()
	folder_wrapper.pivot_offset = folder_wrapper.size * 0.5
	folder_wrapper.scale = Vector2(0.92, 0.92)
	folder_wrapper.modulate.a = 0.0
	_folder_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_parallel(true)
	_folder_tween.tween_property(folder_wrapper, "scale", Vector2.ONE, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_folder_tween.tween_property(folder_wrapper, "modulate:a", 1.0, 0.20)
	var mat: ShaderMaterial = pause_overlay.material as ShaderMaterial
	if mat != null:
		mat.set_shader_parameter(&"blur_amount", 0.0)
		mat.set_shader_parameter(&"vignette_opacity", 0.0)
		_folder_tween.tween_property(mat, "shader_parameter/blur_amount", 2.4, 0.24)
		_folder_tween.tween_property(mat, "shader_parameter/vignette_opacity", 0.7, 0.24)


func is_settings_open() -> bool:
	return settings_menu.visible


func close_settings() -> void:
	settings_menu.close_menu()


func _show_pause_page() -> void:
	folder_tab_title.text = "PAUSE"
	tutorial_hints_check.set_pressed_no_signal(Settings.show_tutorial_hints)
	pause_page.visible = true
	pause_page.position = Vector2.ZERO
	pause_page.modulate.a = 1.0
	settings_menu.visible = false


func _on_pause_tutorial_hints_toggled(enabled: bool) -> void:
	Settings.set_show_tutorial_hints(enabled)


func _on_settings_pressed() -> void:
	folder_tab_title.text = "SETTINGS"
	pause_page.visible = false
	settings_menu.show_menu()
	_slide_pause_page(settings_menu, 20.0)


func _on_settings_closed() -> void:
	folder_tab_title.text = "PAUSE"
	settings_menu.visible = false
	tutorial_hints_check.set_pressed_no_signal(Settings.show_tutorial_hints)
	pause_page.visible = true
	_slide_pause_page(pause_page, -20.0)
	settings_button.grab_focus()


func _slide_pause_page(page: Control, from_x: float) -> void:
	_kill_tween(_page_tween)
	page.position.x = from_x
	page.modulate.a = 0.0
	_page_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_parallel(true)
	_page_tween.tween_property(page, "position:x", 0.0, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_page_tween.tween_property(page, "modulate:a", 1.0, 0.18)


func show_inspection(active: bool) -> void:
	crosshair.visible = not active


func show_tools_state(equipped_id: StringName, uv_active: bool, carrying: bool) -> void:
	_equipped_tool = equipped_id
	_uv_active = uv_active
	_carrying_item = carrying
	_refresh_tool_hotbar()
	_refresh_context_dock()


func _has_tool_in_hand() -> bool:
	return _equipped_tool != &"" and not _carrying_item


func _refresh_context_dock() -> void:
	if _context_dock == null:
		return
	var tool_in_hand: bool = _has_tool_in_hand()
	_context_dock.size_flags_vertical = Control.SIZE_SHRINK_END
	if _context_clearance != null:
		_context_clearance.visible = true
		_context_clearance.custom_minimum_size.y = 48.0 if tool_in_hand else 8.0


func _on_tool_slot_clicked(tool_id: StringName) -> void:
	if tool_id == &"":
		return
	tool_slot_pressed.emit(tool_id)
	var tools: Node = get_tree().get_first_node_in_group(&"inspection_uv_lamp")
	if tools != null and not tool_slot_pressed.is_connected(Callable(tools, &"select_tool")):
		tools.call(&"select_tool", tool_id)


func _refresh_tool_hotbar() -> void:
	if _tool_hotbar == null or _tool_slots == null:
		return
	_tool_hotbar.visible = not _tech_tree_open
	_tool_hotbar.modulate.a = 0.48 if _carrying_item else 1.0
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
		var style: StyleBox = tool_slot_uv_on_style if is_uv_lit else (tool_slot_active_style if is_selected else tool_slot_normal_style)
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
			num_label.add_theme_color_override(&"font_color", Color(0.68, 0.74, 0.72, 0.45) if not active else (Color(0.86, 0.74, 1.0) if is_uv_lit else (Color(0.99, 0.85, 0.46) if is_selected else Color(0.68, 0.74, 0.72, 0.85))))


func show_inspection_cursor(cursor: StringName) -> void:
	var texture: Texture2D = inspection_cursors.get(cursor)
	if texture == null and cursor in [&"grab", &"grab_held"]:
		texture = inspection_cursors.get(&"lid" if cursor == &"grab" else &"lid_held")
	Input.set_custom_mouse_cursor(texture, Input.CURSOR_ARROW, inspection_cursor_hotspot)
	_inspection_cursor_active = texture != null


func _exit_tree() -> void:
	if _inspection_cursor_active:
		Input.set_custom_mouse_cursor(null)
	if _settings != null and _settings.visual_style_changed.is_connected(_on_visual_style_changed):
		_settings.visual_style_changed.disconnect(_on_visual_style_changed)


func _on_resume_pressed() -> void:
	resume_requested.emit()


func _on_quit_pressed() -> void:
	quit_requested.emit()


func _play_popup_toast(ctrl: Control, from_scale: float, in_a: float, in_s: float, hold: float, out_a: float, on_done: Callable) -> Tween:
	ctrl.visible = true
	ctrl.reset_size()
	ctrl.pivot_offset = ctrl.size * 0.5
	ctrl.modulate.a = 0.0
	ctrl.scale = Vector2(from_scale, from_scale)
	var tw: Tween = ctrl.create_tween()
	tw.set_parallel(true)
	tw.tween_property(ctrl, "modulate:a", 1.0, in_a)
	tw.tween_property(ctrl, "scale", Vector2.ONE, in_s).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.set_parallel(false)
	tw.tween_interval(hold)
	tw.tween_property(ctrl, "modulate:a", 0.0, out_a)
	tw.tween_callback(on_done)
	return tw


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


func _kill_tween(tw: Tween) -> void:
	if tw != null and tw.is_valid():
		tw.kill()
