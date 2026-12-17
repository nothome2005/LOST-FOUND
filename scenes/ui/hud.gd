extends CanvasLayer

## Coordinates HUD widgets, dossier overlay, inspection cursor, and tutorial UI targets.

signal resume_requested
signal quit_requested
signal tool_slot_pressed(tool_id: StringName)
signal dossier_opened

@export_group("Inspection Cursor")
@export var inspection_cursors: Dictionary[StringName, Texture2D]
@export var inspection_cursor_hotspot: Vector2 = Vector2(16, 16)
@export_group("Debug HUD")
@export var debug_hud_enabled: bool = false
@export_group("Tool Hotbar")
@export var tool_slot_normal_style: StyleBox
@export var tool_slot_active_style: StyleBox
@export var tool_slot_uv_on_style: StyleBox

@onready var _balance_card: HudBalance = %BalanceCard
@onready var _balance_delta_feed: VBoxContainer = %BalanceDeltaFeed
@onready var _notifications: HudNotifications = %AchievementToast
@onready var _mission_banner: MissionBanner = %MissionBanner
@onready var _tool_hotbar: HudToolHotbar = %ToolHotbar
@onready var _pause_menu: HudPauseMenu = %PauseOverlay
@onready var _context_display: HudContextDisplay = %ContextDock
@onready var _hud_balance_label: Label = %HudBalanceLabel
@onready var _hud_layout: Control = %Layout
@onready var _crosshair_center: Control = %CrosshairCenter
@onready var _crosshair: Label = %Crosshair
@onready var _carry_status: Label = %CarryStatus
@onready var _tech_tree_hud_badge: PanelContainer = %TechTreeHudBadge
@onready var _guide_hint_badge: PanelContainer = %GuideHintBadge
@onready var _tech_tree_hud_btn: Button = %TechTreeHudBtn
@onready var _tech_tree_notify_dot: ColorRect = %TechTreeNotifyDot
@onready var _debug_brand: Control = %Brand
@onready var _debug_terminal_name: Control = %TerminalName
@onready var _debug_footer: Control = %Footer
@onready var tech_tree_overlay: TechTreeOverlay = %TechTreeOverlay
@onready var _directives: DirectiveEconomy = get_node_or_null("/root/Directives") as DirectiveEconomy

var _badge_pulse_tween: Tween
var _tech_tree_open: bool = false
var _cinematic_hidden: bool = false
var _inspection_cursor_active: bool = false
var _pending_tools_state: Dictionary = {}


func _ready() -> void:
	_pause_menu.resume_requested.connect(resume_requested.emit)
	_pause_menu.quit_requested.connect(quit_requested.emit)
	_tool_hotbar.tool_slot_pressed.connect(tool_slot_pressed.emit)
	_tool_hotbar.configure_styles(tool_slot_normal_style, tool_slot_active_style, tool_slot_uv_on_style)
	if not _pending_tools_state.is_empty():
		show_tools_state(_pending_tools_state["id"], _pending_tools_state["uv"], _pending_tools_state["carrying"])
		_pending_tools_state.clear()
	tech_tree_overlay.closed.connect(_on_tech_tree_closed)
	_tech_tree_hud_btn.pressed.connect(toggle_tech_tree)
	UiFeedback.attach_button(_tech_tree_hud_btn)
	if _directives != null:
		_directives.balance_changed.connect(func(_b: int) -> void: _refresh_tech_tree_badge())
		_directives.equipment_availability_changed.connect(_refresh_tech_tree_badge)
		_directives.equipment_purchased.connect(func(_id: StringName) -> void: _refresh_tech_tree_badge())
	_refresh_tech_tree_badge()
	_apply_debug_hud_visibility()


func _exit_tree() -> void:
	if _inspection_cursor_active:
		Input.set_custom_mouse_cursor(null)


func _unhandled_input(event: InputEvent) -> void:
	if (OS.is_debug_build() or OS.has_feature("cheat_menu")) and event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_F3:
		set_debug_hud(not debug_hud_enabled)
		get_viewport().set_input_as_handled()
		return
	if tech_tree_overlay == null:
		return
	if event.is_action_pressed(&"toggle_tech_tree") and not (event is InputEventKey and (event as InputEventKey).alt_pressed):
		var skill_check: Node = get_tree().get_first_node_in_group(&"lockpick_skill_check")
		if _cinematic_hidden or get_tree().paused or (skill_check != null and bool(skill_check.call(&"is_active"))):
			return
		toggle_tech_tree()
		get_viewport().set_input_as_handled()
	elif _tech_tree_open and (event.is_action_pressed(&"pause") or event.is_action_pressed(&"ui_cancel")):
		close_tech_tree()
		get_viewport().set_input_as_handled()


func show_tutorial_review_alert() -> void:
	_notifications.show_toast("SIR, YOU NEED TO SEE THIS!", false, Color(1.0, 0.52, 0.55))


func show_speech(line: String, quoted: bool = true) -> void:
	_notifications.show_speech(line, quoted)


## Hides or restores the entire HUD layer during cinematic arrival sequences.
func set_cinematic_hidden(hidden: bool) -> void:
	_cinematic_hidden = hidden
	if hidden and _tech_tree_open:
		close_tech_tree()
	visible = not hidden


## Displays the full-screen outdoor AN-225 mission title banner.
func show_mission_banner(
	headline: String = "SORT 5,000 BAGS",
	subline: String = "FROM THE AN-225 CARGO PLANE",
	eyebrow: String = "NEW MISSION",
	detail: String = "TERMINAL 04  ·  AIRSIDE APRON  ·  5,000 PIECES OF LUGGAGE ABOARD"
) -> void:
	_notifications.hide_speech()
	if _mission_banner != null:
		_mission_banner.show_banner(headline, subline, eyebrow, detail)


func is_mission_banner_active() -> bool:
	return _mission_banner != null and _mission_banner.is_banner_active()


func get_mission_banner() -> MissionBanner:
	return _mission_banner


func show_context(item_name: String, action: String, carrying: bool) -> void:
	_context_display.show_context(item_name, action, carrying)


func show_focus_target(target: Node3D) -> void:
	_context_display.show_focus_target(target)


func show_pause(value: bool) -> void:
	_pause_menu.show_pause(value)


func is_settings_open() -> bool:
	return _pause_menu.is_settings_open()


func close_settings() -> void:
	_pause_menu.close_settings()


func show_inspection(active: bool) -> void:
	_crosshair.visible = not active


func show_tools_state(equipped_id: StringName, uv_active: bool, carrying: bool) -> void:
	if _tool_hotbar == null:
		_pending_tools_state = {"id": equipped_id, "uv": uv_active, "carrying": carrying}
		return
	_tool_hotbar.set_state(equipped_id, uv_active, carrying)
	if _context_display != null:
		_context_display.set_tool_clearance(_tool_hotbar.has_tool_in_hand())


func get_equipped_tool() -> StringName:
	return _tool_hotbar.get_equipped_tool() if _tool_hotbar != null else _pending_tools_state.get("id", &"")


func show_inspection_cursor(cursor: StringName) -> void:
	var texture: Texture2D = inspection_cursors.get(cursor)
	if texture == null and cursor in [&"grab", &"grab_held"]:
		texture = inspection_cursors.get(&"lid" if cursor == &"grab" else &"lid_held")
	Input.set_custom_mouse_cursor(texture, Input.CURSOR_ARROW, inspection_cursor_hotspot)
	_inspection_cursor_active = texture != null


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
		return _hud_balance_label
	if _tech_tree_open:
		return tech_tree_overlay.get_tutorial_product_target(id)
	return _tool_hotbar.get_slot_control(id)


func set_debug_hud(enabled: bool) -> void:
	debug_hud_enabled = enabled
	_apply_debug_hud_visibility()


func _on_tech_tree_closed() -> void:
	_tech_tree_open = false
	_sync_hud_visibility()
	get_tree().call_group(&"player", &"set_terminal_open", false)
	var player_node: Node = get_tree().get_first_node_in_group(&"player")
	if not get_tree().paused and not (player_node != null and bool(player_node.call(&"is_inspecting"))):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _apply_debug_hud_visibility() -> void:
	for ctrl: Control in [_debug_brand, _debug_terminal_name, _carry_status, _debug_footer]:
		if ctrl != null:
			ctrl.visible = debug_hud_enabled


func _sync_hud_visibility() -> void:
	_balance_card.suppress_fx = _tech_tree_open
	_tool_hotbar.set_overlay_open(_tech_tree_open)
	_context_display.set_overlay_open(_tech_tree_open)
	if _mission_banner != null:
		_mission_banner.set_overlay_open(_tech_tree_open)
	for ctrl: Control in [_hud_layout, _crosshair_center, _tech_tree_hud_badge, _guide_hint_badge, _balance_card, _balance_delta_feed]:
		if ctrl != null:
			ctrl.visible = not _tech_tree_open
	if _tech_tree_open:
		_notifications.hide_speech()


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
	UiFeedback.kill_tween(_badge_pulse_tween)
	if can_buy_any:
		_tech_tree_notify_dot.modulate.a = 1.0
		_badge_pulse_tween = create_tween().set_loops()
		_badge_pulse_tween.tween_property(_tech_tree_notify_dot, "modulate:a", 0.35, 0.7)
		_badge_pulse_tween.tween_property(_tech_tree_notify_dot, "modulate:a", 1.0, 0.7)
