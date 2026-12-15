class_name HudNotifications
extends PanelContainer

## Manages HUD toast banners, character speech lines, and queued achievement popups.

@onready var _toast_label: Label = get_node_or_null("%HudToastLabel") as Label
@onready var _speech_panel: PanelContainer = get_node_or_null("%SpeechPanel") as PanelContainer
@onready var _speech_label: Label = get_node_or_null("%SpeechLabel") as Label
@onready var _title_label: Label = get_node_or_null("%AchievementToastTitle") as Label
@onready var _desc_label: Label = get_node_or_null("%AchievementToastDesc") as Label
@onready var _directives: DirectiveEconomy = get_node_or_null("/root/Directives") as DirectiveEconomy
@onready var _settings: GameSettings = get_node_or_null("/root/Settings") as GameSettings

var _toast_tween: Tween
var _speech_tween: Tween
var _achievement_tween: Tween
var _achievement_queue: Array[Dictionary] = []
var _achievement_showing: bool = false


func _ready() -> void:
	if _directives != null:
		_directives.notification_posted.connect(_on_directives_notification)
		_directives.achievement_unlocked.connect(_on_achievement_unlocked)
	if _settings != null and not _settings.visual_style_changed.is_connected(_on_visual_style_changed):
		_settings.visual_style_changed.connect(_on_visual_style_changed)


func _exit_tree() -> void:
	if _settings != null and _settings.visual_style_changed.is_connected(_on_visual_style_changed):
		_settings.visual_style_changed.disconnect(_on_visual_style_changed)


func show_toast(message: String, pause_safe: bool, tint: Color = Color.WHITE) -> void:
	if _toast_label == null:
		return
	_toast_label.text = message
	_toast_label.visible = true
	_toast_label.modulate = tint
	UiFeedback.kill_tween(_toast_tween)
	_toast_tween = create_tween()
	if pause_safe:
		_toast_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_toast_tween.tween_interval(2.5)
	_toast_tween.tween_property(_toast_label, "modulate:a", 0.0, 0.5)
	_toast_tween.tween_callback(func() -> void: _toast_label.visible = false)


func show_speech(line: String, quoted: bool = true) -> void:
	if _speech_panel == null or _speech_label == null:
		return
	_speech_label.text = "\"%s\"" % line if quoted else line
	UiFeedback.kill_tween(_speech_tween)
	_speech_tween = UiFeedback.play_popup_toast(
		_speech_panel, 0.94, 0.16, 0.22, 2.6, 0.35,
		func() -> void: _speech_panel.visible = false
	)


func hide_speech() -> void:
	if _speech_panel != null:
		_speech_panel.visible = false


func _on_visual_style_changed(style_id: StringName) -> void:
	if _settings == null:
		return
	var preset: VisualStylePreset = _settings.get_visual_style_preset(style_id)
	var style_name: String = preset.display_name if preset != null else String(style_id)
	show_toast(style_name, true)


func _on_directives_notification(title: String, message: String, is_success: bool) -> void:
	if title == "ACHIEVEMENT UNLOCKED":
		return
	var tint: Color = Color(0.55, 0.96, 0.68, 1.0) if is_success else Color(1.0, 0.48, 0.44, 1.0)
	show_toast("%s · %s" % [title, message], false, tint)


func _on_achievement_unlocked(achievement_id: StringName, title: String) -> void:
	var desc: String = ""
	for def: Dictionary in DirectiveEconomy.ACHIEVEMENT_CATALOG.entries:
		if def.get("id", &"") == achievement_id:
			desc = String(def.get("desc", ""))
			break
	_achievement_queue.append({"id": achievement_id, "title": title, "desc": desc})
	if not _achievement_showing:
		_show_next_achievement()


func _show_next_achievement() -> void:
	if _achievement_queue.is_empty():
		_achievement_showing = false
		return
	_achievement_showing = true
	var entry: Dictionary = _achievement_queue.pop_front()
	if _title_label != null:
		_title_label.text = String(entry.get("title", "Achievement Unlocked"))
	if _desc_label != null:
		_desc_label.text = String(entry.get("desc", ""))
	UiFeedback.kill_tween(_achievement_tween)
	_achievement_tween = UiFeedback.play_popup_toast(
		self, 0.88, 0.22, 0.28, 3.4, 0.35,
		func() -> void:
			visible = false
			_show_next_achievement()
	)
