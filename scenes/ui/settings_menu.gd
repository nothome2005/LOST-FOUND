class_name SettingsMenu
extends VBoxContainer

## Pause-menu page with independent audio bus levels and display preferences.

signal closed

@onready var tabs: TabContainer = %Tabs
@onready var master_slider: HSlider = %MasterSlider
@onready var music_slider: HSlider = %MusicSlider
@onready var effects_slider: HSlider = %EffectsSlider
@onready var ambience_slider: HSlider = %AmbienceSlider
@onready var master_value: Label = %MasterValue
@onready var music_value: Label = %MusicValue
@onready var effects_value: Label = %EffectsValue
@onready var ambience_value: Label = %AmbienceValue
@onready var frame_rate_option: OptionButton = %FrameRateOption
@onready var vsync_check: CheckButton = %VSyncCheck
@onready var fullscreen_check: CheckButton = %FullscreenCheck
@onready var fps_value: Label = %FpsValue
@onready var save_timer: Timer = %SaveTimer
@onready var close_button: Button = %CloseButton

## Prevents programmatic control updates from writing preferences back.
var _syncing: bool = false


func _ready() -> void:
	tabs.set_tab_title(0, "ЗВУК")
	tabs.set_tab_title(1, "ГРАФИКА")
	tabs.tab_changed.connect(_on_tab_changed)
	_attach_button_feedback(close_button)
	_populate_frame_rates()
	_sync_controls()


func _on_tab_changed(tab_idx: int) -> void:
	var page: Control = tabs.get_child(tab_idx) as Control
	if page != null:
		page.modulate.a = 0.0
		var tween: Tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		tween.tween_property(page, "modulate:a", 1.0, 0.18).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _attach_button_feedback(button: Button) -> void:
	if button == null:
		return
	button.pivot_offset = button.custom_minimum_size * 0.5
	button.mouse_entered.connect(func() -> void: _tween_button_scale(button, Vector2(1.025, 1.025)))
	button.mouse_exited.connect(func() -> void: _tween_button_scale(button, Vector2.ONE))
	button.focus_entered.connect(func() -> void: _tween_button_scale(button, Vector2(1.025, 1.025)))
	button.focus_exited.connect(func() -> void: _tween_button_scale(button, Vector2.ONE))


func _tween_button_scale(button: Button, target_scale: Vector2) -> void:
	button.pivot_offset = button.size * 0.5
	var tween: Tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(button, "scale", target_scale, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


## Prepares the page from the current preferences and gives the first slider focus.
func show_menu() -> void:
	visible = true
	_sync_controls()
	master_slider.grab_focus()


## Persists pending changes and asks the HUD to return to the pause page.
func close_menu() -> void:
	Settings.save_settings()
	visible = false
	closed.emit()


func _populate_frame_rates() -> void:
	frame_rate_option.clear()
	for max_fps: int in Settings.get_frame_rate_options():
		frame_rate_option.add_item(_frame_rate_label(max_fps))
		var index: int = frame_rate_option.item_count - 1
		frame_rate_option.set_item_metadata(index, max_fps)


func _sync_controls() -> void:
	_syncing = true
	master_slider.value = Settings.get_bus_volume(&"Master")
	music_slider.value = Settings.get_bus_volume(&"Music")
	effects_slider.value = Settings.get_bus_volume(&"SFX")
	ambience_slider.value = Settings.get_bus_volume(&"Ambience")
	_select_frame_rate(Settings.frame_rate)
	vsync_check.button_pressed = Settings.vsync_enabled
	fullscreen_check.button_pressed = Settings.fullscreen_enabled
	_syncing = false
	_update_volume_labels()
	_update_fps_label()


func _select_frame_rate(max_fps: int) -> void:
	for index: int in range(frame_rate_option.item_count):
		if int(frame_rate_option.get_item_metadata(index)) == max_fps:
			frame_rate_option.select(index)
			return
	frame_rate_option.select(0)


func _update_volume_labels() -> void:
	master_value.text = _format_percent(master_slider.value)
	music_value.text = _format_percent(music_slider.value)
	effects_value.text = _format_percent(effects_slider.value)
	ambience_value.text = _format_percent(ambience_slider.value)


func _update_fps_label() -> void:
	fps_value.text = "%d FPS" % Engine.get_frames_per_second()


func _format_percent(volume: float) -> String:
	return "%d%%" % roundi(volume * 100.0)


func _frame_rate_label(max_fps: int) -> String:
	return "Не ограничено" if max_fps == 0 else "%d FPS" % max_fps


func _queue_save() -> void:
	save_timer.start()


func _on_master_slider_value_changed(value: float) -> void:
	if _syncing:
		return
	Settings.set_bus_volume(&"Master", value)
	master_value.text = _format_percent(value)
	_queue_save()


func _on_music_slider_value_changed(value: float) -> void:
	if _syncing:
		return
	Settings.set_bus_volume(&"Music", value)
	music_value.text = _format_percent(value)
	_queue_save()


func _on_effects_slider_value_changed(value: float) -> void:
	if _syncing:
		return
	Settings.set_bus_volume(&"SFX", value)
	effects_value.text = _format_percent(value)
	_queue_save()


func _on_ambience_slider_value_changed(value: float) -> void:
	if _syncing:
		return
	Settings.set_bus_volume(&"Ambience", value)
	ambience_value.text = _format_percent(value)
	_queue_save()


func _on_frame_rate_selected(index: int) -> void:
	if _syncing:
		return
	Settings.set_frame_rate(int(frame_rate_option.get_item_metadata(index)))
	_update_fps_label()
	_queue_save()


func _on_vsync_toggled(enabled: bool) -> void:
	if _syncing:
		return
	Settings.set_vsync(enabled)
	_queue_save()


func _on_fullscreen_toggled(enabled: bool) -> void:
	if _syncing:
		return
	Settings.set_fullscreen(enabled)
	_queue_save()


func _on_save_timer_timeout() -> void:
	Settings.save_settings()


func _on_fps_timer_timeout() -> void:
	if visible:
		_update_fps_label()


func _on_close_pressed() -> void:
	close_menu()
