class_name HudPauseMenu
extends ColorRect

## Controls the folder-style pause overlay, settings sub-page transitions, and blur tween.

signal resume_requested
signal quit_requested

@onready var _folder_wrapper: VBoxContainer = %FolderWrapper
@onready var _tab_title: Label = %TabTitle
@onready var _pause_page: VBoxContainer = %PausePage
@onready var _resume_button: Button = %ResumeButton
@onready var _settings_button: Button = %SettingsButton
@onready var _quit_button: Button = %QuitButton
@onready var _tutorial_hints_check: CheckButton = %PauseTutorialHints
@onready var _settings_menu: SettingsMenu = %SettingsMenu
@onready var _settings: GameSettings = get_node_or_null("/root/Settings") as GameSettings

var _folder_tween: Tween
var _page_tween: Tween


func _ready() -> void:
	for btn: Button in [_resume_button, _settings_button, _quit_button]:
		UiFeedback.attach_button(btn)


func show_pause(value: bool) -> void:
	UiFeedback.kill_tween(_folder_tween)
	visible = value
	if not value:
		return
	_show_pause_page()
	_resume_button.grab_focus()
	_folder_wrapper.pivot_offset = _folder_wrapper.size * 0.5
	_folder_wrapper.scale = Vector2(0.92, 0.92)
	_folder_wrapper.modulate.a = 0.0
	_folder_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_parallel(true)
	_folder_tween.tween_property(_folder_wrapper, "scale", Vector2.ONE, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_folder_tween.tween_property(_folder_wrapper, "modulate:a", 1.0, 0.20)
	var mat: ShaderMaterial = material as ShaderMaterial
	if mat != null:
		mat.set_shader_parameter(&"blur_amount", 0.0)
		mat.set_shader_parameter(&"vignette_opacity", 0.0)
		_folder_tween.tween_property(mat, "shader_parameter/blur_amount", 2.4, 0.24)
		_folder_tween.tween_property(mat, "shader_parameter/vignette_opacity", 0.7, 0.24)


func is_settings_open() -> bool:
	return _settings_menu.visible


func close_settings() -> void:
	_settings_menu.close_menu()


func _show_pause_page() -> void:
	_tab_title.text = "PAUSE"
	if _settings != null:
		_tutorial_hints_check.set_pressed_no_signal(_settings.show_tutorial_hints)
	_pause_page.visible = true
	_pause_page.position = Vector2.ZERO
	_pause_page.modulate.a = 1.0
	_settings_menu.visible = false


func _on_resume_pressed() -> void:
	resume_requested.emit()


func _on_quit_pressed() -> void:
	quit_requested.emit()


func _on_pause_tutorial_hints_toggled(enabled: bool) -> void:
	if _settings != null:
		_settings.set_show_tutorial_hints(enabled)


func _on_settings_pressed() -> void:
	_tab_title.text = "SETTINGS"
	_pause_page.visible = false
	_settings_menu.show_menu()
	_slide_page(_settings_menu, 20.0)


func _on_settings_closed() -> void:
	_tab_title.text = "PAUSE"
	_settings_menu.visible = false
	if _settings != null:
		_tutorial_hints_check.set_pressed_no_signal(_settings.show_tutorial_hints)
	_pause_page.visible = true
	_slide_page(_pause_page, -20.0)
	_settings_button.grab_focus()


func _slide_page(page: Control, from_x: float) -> void:
	UiFeedback.kill_tween(_page_tween)
	page.position.x = from_x
	page.modulate.a = 0.0
	_page_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_parallel(true)
	_page_tween.tween_property(page, "position:x", 0.0, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_page_tween.tween_property(page, "modulate:a", 1.0, 0.18)
