extends CanvasLayer

signal resume_requested
signal quit_requested
signal tool_slot_pressed(tool_id: StringName)
## Reports when the player opens the Dossier from either entry point.
signal dossier_opened

const BALANCE_DELTA_BADGE_SCENE: PackedScene = preload("res://scenes/ui/balance_delta_badge.tscn")
const BALANCE_BG_BASE: Color = Color(0.075, 0.118, 0.11, 0.95)
const BALANCE_BORDER_BASE: Color = Color(0.92, 0.72, 0.34, 0.96)
const BALANCE_TEXT_BASE: Color = Color(0.96, 0.95, 0.91, 1.0)
const BALANCE_CREDIT_ACCENT: Color = Color(0.38, 0.96, 0.58, 1.0)
const BALANCE_FINE_ACCENT: Color = Color(0.98, 0.34, 0.3, 1.0)
const BALANCE_ORDER_ACCENT: Color = Color(0.94, 0.76, 0.36, 1.0)

@export_group("Inspection Cursor")
## Native cursor images keyed by the workbench interaction state.
@export var inspection_cursors: Dictionary[StringName, Texture2D]
## Pixel where the glove makes contact or the neutral ring is centered.
@export var inspection_cursor_hotspot: Vector2 = Vector2(16, 16)
@export_group("Debug HUD")
## Shows extra prototype/debug HUD labels (brand, shift name, carry status, goal/controls hints).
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
@onready var item_description_label: Label = %ItemDescription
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

## Tracks whether this HUD has installed a native cursor.
var _inspection_cursor_active: bool = false
## World-space luggage the floating prompt is attached to.
var _focus_target: Node3D
## Height of the focused item's visual bounds above its origin.
var _focus_height: float = 0.4
## Whether the interaction context has text to display.
var _context_active: bool = false
## Active tween running the pause folder entrance or exit.
var _folder_tween: Tween
## Active tween running the page switch inside the folder.
var _page_tween: Tween

func _ready() -> void:
	UiFeedback.attach_button(resume_button)
	UiFeedback.attach_button(settings_button)
	UiFeedback.attach_button(quit_button)
	if _balance_card != null:
		_balance_card_base_x = _balance_card.position.x
		var base_style: StyleBoxFlat = _balance_card.get_theme_stylebox(&"panel") as StyleBoxFlat
		if base_style != null:
			_balance_card_style = base_style.duplicate() as StyleBoxFlat
			_balance_card.add_theme_stylebox_override(&"panel", _balance_card_style)
	var d_mgr: DirectiveEconomy = get_node_or_null("/root/Directives") as DirectiveEconomy
	if d_mgr != null:
		d_mgr.balance_changed.connect(_on_directives_balance_changed)
		d_mgr.notification_posted.connect(_on_directives_notification)
		d_mgr.equipment_availability_changed.connect(_refresh_tool_hotbar)
		d_mgr.equipment_purchased.connect(_on_equipment_purchased_for_hotbar)
		d_mgr.achievement_unlocked.connect(_on_achievement_unlocked)
		d_mgr.balance_changed.connect(func(_b: int) -> void: _refresh_tech_tree_badge())
		d_mgr.equipment_availability_changed.connect(_refresh_tech_tree_badge)
		d_mgr.equipment_purchased.connect(func(_id: StringName) -> void: _refresh_tech_tree_badge())
		_last_known_balance = d_mgr.balance
		_displayed_balance = d_mgr.balance
		_set_balance_label(d_mgr.balance)
	if _tool_slots != null:
		for child: Node in _tool_slots.get_children():
			var btn: Button = child as Button
			if btn != null:
				var id: StringName = btn.get_meta(&"tool_id", &"")
				btn.pressed.connect(func() -> void: _on_tool_slot_clicked(id))
	if tech_tree_overlay != null:
		tech_tree_overlay.closed.connect(_on_tech_tree_closed)
	if _tech_tree_hud_btn != null:
		_tech_tree_hud_btn.pressed.connect(toggle_tech_tree)
		UiFeedback.attach_button(_tech_tree_hud_btn)
	if get_node_or_null("/root/Settings") != null:
		var s_mgr: GameSettings = get_node("/root/Settings") as GameSettings
		if s_mgr != null and not s_mgr.visual_style_changed.is_connected(_on_visual_style_changed):
			s_mgr.visual_style_changed.connect(_on_visual_style_changed)
	_refresh_tool_hotbar()
	_refresh_tech_tree_badge()
	_refresh_context_dock()
	_apply_debug_hud_visibility()


func _on_visual_style_changed(style_id: StringName) -> void:
	var s_mgr: GameSettings = get_node_or_null("/root/Settings") as GameSettings
	if s_mgr == null:
		return
	var preset: VisualStylePreset = s_mgr.get_visual_style_preset(style_id)
	var style_name: String = preset.display_name if preset != null else String(style_id)
	var idx: int = s_mgr.get_active_visual_style_index() + 1
	var total: int = s_mgr.get_visual_style_presets().size()
	_show_toast("[ STYLE %d/%d: %s  ·  [ / ] switch · \\ reset ]" % [idx, total, style_name], true)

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
	var tint: Color = Color(0.55, 0.96, 0.68, 1.0) if is_success else Color(1.0, 0.48, 0.44, 1.0)
	_show_toast("[ %s: %s ]" % [title, message], false, tint)
	if not is_success and _last_known_balance == 0 and not _tech_tree_open:
		if title.contains("MISSED") or title.contains("ERROR") or title.contains("BREACH"):
			_play_balance_feedback(0, true)
			_spawn_balance_delta(0, true)


func _set_balance_label(amount: int) -> void:
	if hud_balance_label != null:
		hud_balance_label.text = "%d CR" % amount


func _play_balance_roll(target_balance: int) -> void:
	if _balance_roll_tween != null and _balance_roll_tween.is_running():
		_balance_roll_tween.kill()
	var start_val: int = _displayed_balance if _displayed_balance >= 0 else target_balance
	_displayed_balance = target_balance
	_balance_roll_tween = create_tween()
	_balance_roll_tween.tween_method(
		func(v: float) -> void: _set_balance_label(int(round(v))),
		float(start_val),
		float(target_balance),
		0.42
	).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _play_balance_feedback(delta: int, is_fine: bool) -> void:
	if _balance_card == null:
		return
	if _balance_fx_tween != null and _balance_fx_tween.is_running():
		_balance_fx_tween.kill()
	_balance_card.pivot_offset = _balance_card.size * 0.5
	_balance_card.position.x = _balance_card_base_x

	var accent: Color = BALANCE_FINE_ACCENT if is_fine else (BALANCE_CREDIT_ACCENT if delta > 0 else BALANCE_ORDER_ACCENT)
	var bg_flash: Color = Color(0.24, 0.06, 0.06, 0.98) if is_fine else Color(0.08, 0.22, 0.14, 0.98)
	var duration: float = 0.72 if is_fine else 0.55

	_balance_fx_tween = create_tween().set_parallel(true)
	if _balance_card_style != null:
		_balance_card_style.border_color = accent
		_balance_card_style.bg_color = bg_flash
		_balance_fx_tween.tween_property(_balance_card_style, "border_color", BALANCE_BORDER_BASE, duration) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_balance_fx_tween.tween_property(_balance_card_style, "bg_color", BALANCE_BG_BASE, duration) \
			.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if hud_balance_label != null:
		hud_balance_label.add_theme_color_override(&"font_color", accent)
		_balance_fx_tween.tween_method(
			func(c: Color) -> void: hud_balance_label.add_theme_color_override(&"font_color", c),
			accent,
			BALANCE_TEXT_BASE,
			duration
		).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if is_fine:
		_balance_card.scale = Vector2(1.06, 1.06)
		_balance_fx_tween.tween_property(_balance_card, "scale", Vector2.ONE, 0.28) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		var shake: Tween = _balance_card.create_tween()
		for offset_x: float in [7.0, -6.0, 5.0, -3.5, 2.0, 0.0]:
			shake.tween_property(_balance_card, "position:x", _balance_card_base_x + offset_x, 0.048)
		if _credits_icon != null:
			_credits_icon.modulate = accent
			_balance_fx_tween.tween_property(_credits_icon, "modulate", Color.WHITE, duration)
	else:
		_balance_card.scale = Vector2(1.1, 1.1)
		_balance_fx_tween.tween_property(_balance_card, "scale", Vector2.ONE, 0.30) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		if _credits_icon != null:
			_credits_icon.pivot_offset = _credits_icon.size * 0.5
			_credits_icon.scale = Vector2(1.24, 1.24)
			_credits_icon.rotation_degrees = -14.0
			_balance_fx_tween.tween_property(_credits_icon, "scale", Vector2.ONE, 0.32) \
				.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			_balance_fx_tween.tween_property(_credits_icon, "rotation_degrees", 0.0, 0.34) \
				.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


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
	badge.reset_size()
	badge.pivot_offset = badge.size * 0.5
	badge.modulate.a = 0.0
	badge.scale = Vector2(0.76, 0.76)

	var hold_time: float = 1.65 if is_fine else 1.25
	var tween: Tween = badge.create_tween()
	tween.set_parallel(true)
	tween.tween_property(badge, "modulate:a", 1.0, 0.14)
	tween.tween_property(badge, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.set_parallel(false)
	tween.tween_interval(hold_time)
	tween.tween_property(badge, "modulate:a", 0.0, 0.32)
	tween.tween_callback(badge.queue_free)

func _show_toast(message: String, pause_safe: bool, tint: Color = Color.WHITE) -> void:
	if hud_toast_label == null:
		return
	hud_toast_label.text = message
	hud_toast_label.visible = true
	hud_toast_label.modulate = tint
	if _toast_tween != null and _toast_tween.is_running():
		_toast_tween.kill()
	_toast_tween = create_tween()
	if pause_safe:
		_toast_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_toast_tween.tween_interval(2.5)
	_toast_tween.tween_property(hud_toast_label, "modulate:a", 0.0, 0.5)
	_toast_tween.tween_callback(func() -> void: hud_toast_label.visible = false)


## Highlights the first manual-review alarm in the HUD.
func show_tutorial_review_alert() -> void:
	_show_toast("SIR, YOU NEED TO SEE THIS!", false, Color(1.0, 0.52, 0.55))


## Displays a spoken character line near the bottom center of the HUD.
func show_speech(line: String, quoted: bool = true) -> void:
	if _speech_panel == null or _speech_label == null:
		return
	_speech_label.text = "\"%s\"" % line if quoted else line
	_speech_panel.visible = true
	_speech_panel.reset_size()
	_speech_panel.pivot_offset = _speech_panel.size * 0.5
	_speech_panel.modulate.a = 0.0
	_speech_panel.scale = Vector2(0.94, 0.94)
	if _speech_tween != null and _speech_tween.is_valid():
		_speech_tween.kill()
	_speech_tween = create_tween()
	_speech_tween.set_parallel(true)
	_speech_tween.tween_property(_speech_panel, "modulate:a", 1.0, 0.16)
	_speech_tween.tween_property(_speech_panel, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_speech_tween.set_parallel(false)
	_speech_tween.tween_interval(2.6)
	_speech_tween.tween_property(_speech_panel, "modulate:a", 0.0, 0.35)
	_speech_tween.tween_callback(func() -> void: _speech_panel.visible = false)


func _on_achievement_unlocked(achievement_id: StringName, title: String) -> void:
	if _achievement_toast == null:
		return
	var desc: String = ""
	for def: Dictionary in DirectiveEconomy.ACHIEVEMENT_DEFS:
		if def.get("id", &"") == achievement_id:
			desc = String(def.get("desc", ""))
			break
	_achievement_queue.append({
		"id": achievement_id,
		"title": title,
		"desc": desc,
	})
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

	if _achievement_tween != null and _achievement_tween.is_running():
		_achievement_tween.kill()

	_achievement_toast.visible = true
	_achievement_toast.pivot_offset = _achievement_toast.size * 0.5
	_achievement_toast.modulate.a = 0.0
	_achievement_toast.scale = Vector2(0.88, 0.88)

	_achievement_tween = create_tween()
	_achievement_tween.set_parallel(true)
	_achievement_tween.tween_property(_achievement_toast, "modulate:a", 1.0, 0.22)
	_achievement_tween.tween_property(_achievement_toast, "scale", Vector2.ONE, 0.28).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_achievement_tween.set_parallel(false)
	_achievement_tween.tween_interval(3.4)
	_achievement_tween.tween_property(_achievement_toast, "modulate:a", 0.0, 0.35)
	_achievement_tween.tween_callback(func() -> void:
		_achievement_toast.visible = false
		_show_next_achievement_toast()
	)

func show_context(item_name: String, action: String, carrying: bool) -> void:
	_context_active = not item_name.is_empty()
	if context_panel != null:
		context_panel.visible = _context_active
	
	# Parse badge and clean name if present
	var clean_name: String = item_name
	var badge_text: String = ""
	if item_name.begins_with("[") and "\n" in item_name:
		var split_idx: int = item_name.find("\n")
		badge_text = item_name.substr(0, split_idx).strip_edges()
		clean_name = item_name.substr(split_idx + 1).strip_edges()
	
	# Parse description and prompt if present
	var desc_text: String = ""
	var clean_action: String = action
	if "\n\n" in action:
		var parts: PackedStringArray = action.split("\n\n", false, 1)
		desc_text = parts[0].strip_edges()
		clean_action = parts[1].strip_edges() if parts.size() > 1 else ""
	
	if item_badge_label != null:
		item_badge_label.visible = not badge_text.is_empty()
		item_badge_label.text = badge_text
	
	item_name_label.text = clean_name
	
	if item_description_label != null:
		item_description_label.visible = not desc_text.is_empty()
		item_description_label.text = desc_text
	
	action_label.text = clean_action
	
	# 3D floating tag remains compact and clean
	focus_name_label.text = clean_name
	focus_action_label.text = clean_action if not clean_action.is_empty() else action
	focus_tag.reset_size()
	
	carry_status.text = "CARRYING LUGGAGE" if carrying else "HANDS EMPTY"
	crosshair.text = "○" if not item_name.is_empty() else "·"

## Attaches the floating prompt to the luggage selected by the interaction ray.
func show_focus_target(target: Node3D) -> void:
	_focus_target = target
	_focus_height = _visual_height(target)

## Shows the lower prompt when a held tool needs a clear view of the target.
func _process(_delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	var tagged: bool = not _has_tool_in_hand() and _context_active and is_instance_valid(_focus_target) and camera != null
	if tagged:
		var anchor: Vector3 = _focus_target.global_position + Vector3.UP * _focus_height * 0.45
		tagged = not camera.is_position_behind(anchor)
		if tagged:
			focus_tag.reset_size()
			var view: Vector2 = get_viewport().get_visible_rect().size
			var size: Vector2 = focus_tag.size
			var point: Vector2 = camera.unproject_position(anchor) + Vector2(-size.x * 0.5, 12.0)
			point.x = clampf(point.x, 12.0, view.x - size.x - 12.0)
			point.y = clampf(point.y, 12.0, view.y - size.y - 12.0)
			focus_tag.position = point
	focus_tag.visible = tagged and not _tech_tree_open
	context_panel.visible = _context_active and not tagged and not _tech_tree_open


## Handles Tab shortcut for toggling the paper dossier tech tree and F3 for debug HUD.
func _unhandled_input(event: InputEvent) -> void:
	if OS.is_debug_build() and event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_F3:
		set_debug_hud(not debug_hud_enabled)
		get_viewport().set_input_as_handled()
		return
	if tech_tree_overlay == null:
		return
	if event.is_action_pressed(&"toggle_tech_tree"):
		if get_tree().paused:
			return
		var skill_check: Node = get_tree().get_first_node_in_group(&"lockpick_skill_check")
		if skill_check != null and bool(skill_check.call(&"is_active")):
			return
		toggle_tech_tree()
		get_viewport().set_input_as_handled()
	elif _tech_tree_open and (event.is_action_pressed(&"pause") or event.is_action_pressed(&"ui_cancel")):
		close_tech_tree()
		get_viewport().set_input_as_handled()


## Toggles the Tab paper dossier tech tree overlay.
func toggle_tech_tree() -> void:
	if _tech_tree_open:
		close_tech_tree()
	else:
		open_tech_tree()


## Opens the paper dossier tech tree and frees the cursor for selection.
func open_tech_tree() -> void:
	if tech_tree_overlay == null or _tech_tree_open:
		return
	_tech_tree_open = true
	_sync_hud_visibility()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().call_group(&"player", &"set_terminal_open", true)
	tech_tree_overlay.open()
	dossier_opened.emit()


## Closes the paper dossier tech tree if open.
func close_tech_tree() -> void:
	if tech_tree_overlay == null or not _tech_tree_open:
		return
	tech_tree_overlay.close()


## Reports whether the Tab paper dossier tech tree is currently open.
func is_tech_tree_open() -> bool:
	return _tech_tree_open


## Returns the active Dossier tab when the overlay is open.
func get_active_tab() -> StringName:
	return tech_tree_overlay.get_active_tab() if _tech_tree_open else &""


## Provides the selected or suggested product for the shop lesson.
func get_dossier_browse_product(suggest_tool: bool = true) -> StringName:
	return tech_tree_overlay.get_tutorial_browse_product(suggest_tool) if _tech_tree_open else &""


## The active tool in the HUD hotbar.
func get_equipped_tool() -> StringName:
	return _equipped_tool


## Reports whether the spotlight has reached the enabled order action.
func is_tutorial_order_target(target: Control) -> bool:
	return _tech_tree_open and tech_tree_overlay.is_tutorial_order_target(target)


## Identifies the requirements box under the highlighted product.
func is_tutorial_requirement_target(target: Control) -> bool:
	return _tech_tree_open and tech_tree_overlay.is_tutorial_requirement_target(target)


## Finds the actual Dossier badge, catalog tab, or owned tool slot for a tutorial spotlight.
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
	var inspecting: bool = player_node != null and bool(player_node.call(&"is_inspecting"))
	if not get_tree().paused and not inspecting:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _apply_debug_hud_visibility() -> void:
	if _debug_brand != null:
		_debug_brand.visible = debug_hud_enabled
	if _debug_terminal_name != null:
		_debug_terminal_name.visible = debug_hud_enabled
	if carry_status != null:
		carry_status.visible = debug_hud_enabled
	if _debug_footer != null:
		_debug_footer.visible = debug_hud_enabled


## Toggles optional debug/prototype HUD labels (also bound to F3 in debug builds).
func set_debug_hud(enabled: bool) -> void:
	debug_hud_enabled = enabled
	_apply_debug_hud_visibility()


func _sync_hud_visibility() -> void:
	var overlay_active: bool = _tech_tree_open
	if _hud_layout != null:
		_hud_layout.visible = not overlay_active
	if _crosshair_center != null:
		_crosshair_center.visible = not overlay_active
	if _tool_hotbar != null:
		_tool_hotbar.visible = not overlay_active
	if _tech_tree_hud_badge != null:
		_tech_tree_hud_badge.visible = not overlay_active
	if _balance_card != null:
		_balance_card.visible = not overlay_active
	if _balance_delta_feed != null:
		_balance_delta_feed.visible = not overlay_active
	if overlay_active:
		focus_tag.visible = false
		context_panel.visible = false
		if _speech_panel != null:
			_speech_panel.visible = false


func _refresh_tech_tree_badge() -> void:
	if _tech_tree_hud_badge == null or _tech_tree_notify_dot == null:
		return
	var d_mgr: DirectiveEconomy = get_node_or_null("/root/Directives") as DirectiveEconomy
	var can_buy_any: bool = false
	if d_mgr != null:
		for prod: EquipmentProduct in DirectiveEconomy.EQUIPMENT_CATALOG.products:
			if not d_mgr.owns_equipment(prod.id) and d_mgr.are_all_requirements_met(prod.id) and d_mgr.balance >= prod.price:
				can_buy_any = true
				break
	_tech_tree_notify_dot.visible = can_buy_any
	if _badge_pulse_tween != null and _badge_pulse_tween.is_valid():
		_badge_pulse_tween.kill()
	if can_buy_any:
		_tech_tree_notify_dot.modulate.a = 1.0
		_badge_pulse_tween = create_tween().set_loops()
		_badge_pulse_tween.tween_property(_tech_tree_notify_dot, "modulate:a", 0.35, 0.7)
		_badge_pulse_tween.tween_property(_tech_tree_notify_dot, "modulate:a", 1.0, 0.7)

## Measures the item's visual bounds once so the tag sits on its body.
func _visual_height(target: Node3D) -> float:
	if target == null:
		return 0.4
	var bounds: AABB
	var measured: bool = false
	for node: Node in target.find_children("*", "MeshInstance3D", true, false):
		var mesh: MeshInstance3D = node
		var mesh_bounds: AABB = mesh.global_transform * mesh.get_aabb()
		bounds = mesh_bounds if not measured else bounds.merge(mesh_bounds)
		measured = true
	if not measured:
		return 0.4
	return clampf(bounds.end.y - target.global_position.y, 0.12, 1.4)

func show_pause(value: bool) -> void:
	if _folder_tween and _folder_tween.is_valid():
		_folder_tween.kill()
	pause_overlay.visible = value
	if value:
		_show_pause_page()
		resume_button.grab_focus()
		_animate_folder_entrance()

func _animate_folder_entrance() -> void:
	folder_wrapper.pivot_offset = folder_wrapper.size * 0.5
	folder_wrapper.scale = Vector2(0.92, 0.92)
	folder_wrapper.modulate.a = 0.0
	_folder_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_parallel(true)
	_folder_tween.tween_property(folder_wrapper, "scale", Vector2.ONE, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_folder_tween.tween_property(folder_wrapper, "modulate:a", 1.0, 0.20)
	var mat: ShaderMaterial = pause_overlay.material as ShaderMaterial
	if mat != null:
		mat.set_shader_parameter("blur_amount", 0.0)
		mat.set_shader_parameter("vignette_opacity", 0.0)
		_folder_tween.tween_property(mat, "shader_parameter/blur_amount", 2.4, 0.24)
		_folder_tween.tween_property(mat, "shader_parameter/vignette_opacity", 0.7, 0.24)

## Slams an ink stamp onto the sheet: fast drop, slight rebound, ink fade-in.
func _stamp_slam(stamp: TextureRect, alpha: float, delay: float) -> void:
	if stamp == null or not stamp.visible:
		return
	stamp.pivot_offset = stamp.custom_minimum_size * 0.5
	stamp.scale = Vector2(1.6, 1.6)
	stamp.modulate.a = 0.0
	var tween: Tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_interval(delay)
	tween.tween_property(stamp, "modulate:a", alpha, 0.05)
	tween.parallel().tween_property(stamp, "scale", Vector2(0.96, 0.96), 0.12).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tween.tween_property(stamp, "scale", Vector2.ONE, 0.10).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## Reports whether the pause overlay is currently showing the settings page.
func is_settings_open() -> bool:
	return settings_menu.visible

## Returns from the settings page to the primary pause page.
func close_settings() -> void:
	settings_menu.close_menu()

func _show_pause_page() -> void:
	folder_tab_title.text = "PAUSE"
	tutorial_hints_check.set_pressed_no_signal(Settings.show_tutorial_hints)
	pause_page.visible = true
	pause_page.position = Vector2.ZERO
	pause_page.modulate.a = 1.0
	settings_menu.visible = false

## Updates the tutorial preference without entering the Settings page.
func _on_pause_tutorial_hints_toggled(enabled: bool) -> void:
	Settings.set_show_tutorial_hints(enabled)

func _on_settings_pressed() -> void:
	if _page_tween and _page_tween.is_valid():
		_page_tween.kill()
	folder_tab_title.text = "SETTINGS"
	pause_page.visible = false
	settings_menu.show_menu()
	settings_menu.position.x = 20.0
	settings_menu.modulate.a = 0.0
	_page_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_parallel(true)
	_page_tween.tween_property(settings_menu, "position:x", 0.0, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_page_tween.tween_property(settings_menu, "modulate:a", 1.0, 0.18)

func _on_settings_closed() -> void:
	if _page_tween and _page_tween.is_valid():
		_page_tween.kill()
	folder_tab_title.text = "PAUSE"
	settings_menu.visible = false
	tutorial_hints_check.set_pressed_no_signal(Settings.show_tutorial_hints)
	pause_page.visible = true
	pause_page.position.x = -20.0
	pause_page.modulate.a = 0.0
	_page_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_parallel(true)
	_page_tween.tween_property(pause_page, "position:x", 0.0, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_page_tween.tween_property(pause_page, "modulate:a", 1.0, 0.18)
	settings_button.grab_focus()

## Hides the walking reticle while the player uses the pointer at the workbench.
func show_inspection(active: bool) -> void:
	crosshair.visible = not active


## Updates the bottom tool hotbar when equipped tool, UV state, or carry state changes.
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
	_context_dock.size_flags_vertical = Control.SIZE_SHRINK_END if tool_in_hand else Control.SIZE_SHRINK_CENTER
	_context_clearance.visible = tool_in_hand


func _on_equipment_purchased_for_hotbar(_id: StringName) -> void:
	_refresh_tool_hotbar()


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
	var d_mgr: DirectiveEconomy = get_node_or_null("/root/Directives") as DirectiveEconomy
	_tool_hotbar.visible = not _tech_tree_open
	_tool_hotbar.modulate.a = 0.48 if _carrying_item else 1.0
	for child: Node in _tool_slots.get_children():
		var btn: Button = child as Button
		if btn == null:
			continue
		var id: StringName = btn.get_meta(&"tool_id", &"")
		var active: bool = d_mgr != null and d_mgr.is_equipment_active(id)
		btn.visible = true
		btn.disabled = not active
		btn.text = ""
		var icon_rect: TextureRect = btn.get_node_or_null("IconPad/Icon") as TextureRect
		var num_label: Label = btn.get_node_or_null("SlotNumPad/SlotNum") as Label
		if not active:
			btn.set_meta(&"selected", false)
			btn.set_meta(&"uv_lit", false)
			if tool_slot_normal_style != null:
				btn.add_theme_stylebox_override(&"normal", tool_slot_normal_style)
			btn.remove_theme_stylebox_override(&"hover")
			if icon_rect != null:
				icon_rect.visible = false
			if num_label != null:
				num_label.add_theme_color_override(&"font_color", Color(0.68, 0.74, 0.72, 0.45))
			continue
		var is_selected: bool = (_equipped_tool == id)
		var is_uv_lit: bool = (id == &"uv_light" and is_selected and _uv_active and not _carrying_item)
		btn.set_meta(&"selected", is_selected)
		btn.set_meta(&"uv_lit", is_uv_lit)
		var style: StyleBox = tool_slot_uv_on_style if is_uv_lit else (tool_slot_active_style if is_selected else tool_slot_normal_style)
		if style != null:
			btn.add_theme_stylebox_override(&"normal", style)
			if is_selected:
				btn.add_theme_stylebox_override(&"hover", style)
			else:
				btn.remove_theme_stylebox_override(&"hover")
		if icon_rect != null:
			icon_rect.visible = true
			icon_rect.modulate = Color(0.88, 0.76, 1.0) if is_uv_lit else (Color(0.99, 0.85, 0.46) if is_selected else Color(0.84, 0.89, 0.86, 0.92))
		if num_label != null:
			num_label.add_theme_color_override(&"font_color", Color(0.86, 0.74, 1.0) if is_uv_lit else (Color(0.99, 0.85, 0.46) if is_selected else Color(0.68, 0.74, 0.72, 0.85)))

## Applies the cursor selected by the workbench ray, or restores the system arrow.
func show_inspection_cursor(cursor: StringName) -> void:
	var texture: Texture2D = inspection_cursors.get(cursor)
	if texture == null:
		if cursor == &"grab":
			texture = inspection_cursors.get(&"lid")
		elif cursor == &"grab_held":
			texture = inspection_cursors.get(&"lid_held")
	Input.set_custom_mouse_cursor(texture, Input.CURSOR_ARROW, inspection_cursor_hotspot)
	_inspection_cursor_active = texture != null

## Restores the system cursor if the HUD is removed during inspection.
func _exit_tree() -> void:
	if _inspection_cursor_active:
		Input.set_custom_mouse_cursor(null)
	var s_mgr: GameSettings = get_node_or_null("/root/Settings") as GameSettings
	if s_mgr != null and s_mgr.visual_style_changed.is_connected(_on_visual_style_changed):
		s_mgr.visual_style_changed.disconnect(_on_visual_style_changed)

func _on_resume_pressed() -> void:
	resume_requested.emit()

func _on_quit_pressed() -> void:
	quit_requested.emit()
