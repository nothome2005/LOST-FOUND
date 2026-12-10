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
@onready var visual_style_option: OptionButton = %VisualStyleOption
## Selects the airfield's sky independently of the overall visual style.
@onready var cloud_style_option: OptionButton = %CloudStyleOption
@onready var vsync_check: CheckButton = %VSyncCheck
@onready var fullscreen_check: CheckButton = %FullscreenCheck
@onready var tutorial_hints_check: CheckButton = %TutorialHintsCheck
@onready var vsync_graphic: SwitchGraphic = %VSyncGraphic
@onready var fullscreen_graphic: SwitchGraphic = %FullscreenGraphic
@onready var fps_value: Label = %FpsValue
@onready var save_timer: Timer = %SaveTimer
@onready var close_button: Button = %CloseButton

## Prevents programmatic control updates from writing preferences back.
var _syncing: bool = false
var _current_tab_idx: int = 0


func _ready() -> void:
	tabs.set_tab_title(0, "AUDIO")
	tabs.set_tab_title(1, "GRAPHICS")
	tabs.set_tab_title(2, "GAMEPLAY")
	tabs.tab_changed.connect(_on_tab_changed)
	UiFeedback.attach_button(close_button)
	UiFeedback.attach_button(frame_rate_option)
	UiFeedback.attach_button(visual_style_option)
	UiFeedback.attach_button(cloud_style_option)
	_attach_switch_feedback(vsync_check)
	_attach_switch_feedback(fullscreen_check)
	_attach_slider_feedback(master_slider, master_value)
	_attach_slider_feedback(music_slider, music_value)
	_attach_slider_feedback(effects_slider, effects_value)
	_attach_slider_feedback(ambience_slider, ambience_value)
	_populate_frame_rates()
	_populate_visual_styles()
	if not Settings.visual_style_changed.is_connected(_on_settings_visual_style_changed):
		Settings.visual_style_changed.connect(_on_settings_visual_style_changed)
	_sync_controls()


func _exit_tree() -> void:
	var s_mgr: GameSettings = get_node_or_null("/root/Settings") as GameSettings
	if s_mgr != null and s_mgr.visual_style_changed.is_connected(_on_settings_visual_style_changed):
		s_mgr.visual_style_changed.disconnect(_on_settings_visual_style_changed)


func _on_tab_changed(tab_idx: int) -> void:
	var page: Control = tabs.get_child(tab_idx) as Control
	if page != null:
		var dir: float = 1.0 if tab_idx >= _current_tab_idx else -1.0
		_current_tab_idx = tab_idx
		page.position.x = 24.0 * dir
		page.modulate.a = 0.0
		var tween: Tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_parallel(true)
		tween.tween_property(page, "position:x", 0.0, 0.20).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tween.tween_property(page, "modulate:a", 1.0, 0.20).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _attach_switch_feedback(switch: CheckButton) -> void:
	if switch == null:
		return
	switch.pivot_offset = switch.custom_minimum_size * 0.5
	switch.mouse_entered.connect(func() -> void: _tween_switch_scale(switch, Vector2(1.06, 1.06)))
	switch.mouse_exited.connect(func() -> void: _tween_switch_scale(switch, Vector2.ONE))
	switch.focus_entered.connect(func() -> void: _tween_switch_scale(switch, Vector2(1.06, 1.06)))
	switch.focus_exited.connect(func() -> void: _tween_switch_scale(switch, Vector2.ONE))


func _tween_switch_scale(control: Control, target_scale: Vector2) -> void:
	control.pivot_offset = control.size * 0.5
	var tween: Tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(control, "scale", target_scale, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _tween_switch_punch(control: Control) -> void:
	control.pivot_offset = control.size * 0.5
	var tween: Tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(control, "scale", Vector2(0.90, 0.90), 0.05).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(control, "scale", Vector2(1.14, 1.14), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	var end_scale: Vector2 = Vector2(1.06, 1.06) if control.has_focus() or control.is_hovered() else Vector2.ONE
	tween.tween_property(control, "scale", end_scale, 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	var flash: Tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	flash.tween_property(control, "modulate", Color(1.25, 1.15, 0.95, 1.0), 0.06)
	flash.tween_property(control, "modulate", Color.WHITE, 0.14)


func _attach_slider_feedback(slider: HSlider, _value_label: Label) -> void:
	if slider == null:
		return
	slider.pivot_offset = slider.custom_minimum_size * 0.5
	slider.mouse_entered.connect(func() -> void: _tween_control_scale(slider, Vector2(1.02, 1.02)))
	slider.mouse_exited.connect(func() -> void: _tween_control_scale(slider, Vector2.ONE))
	slider.focus_entered.connect(func() -> void: _tween_control_scale(slider, Vector2(1.02, 1.02)))
	slider.focus_exited.connect(func() -> void: _tween_control_scale(slider, Vector2.ONE))


func _tween_control_scale(control: Control, target_scale: Vector2) -> void:
	control.pivot_offset = control.size * 0.5
	var tween: Tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(control, "scale", target_scale, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _tween_label_pop(label: Label) -> void:
	label.pivot_offset = label.size * 0.5
	var tween: Tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(label, "scale", Vector2(1.18, 1.18), 0.05).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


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


func _populate_visual_styles() -> void:
	visual_style_option.clear()
	for preset: VisualStylePreset in Settings.get_visual_style_presets():
		if preset == null:
			continue
		visual_style_option.add_item(preset.display_name)
		var index: int = visual_style_option.item_count - 1
		visual_style_option.set_item_metadata(index, preset.id)
		visual_style_option.set_item_tooltip(index, preset.description)


func _sync_controls() -> void:
	tutorial_hints_check.set_pressed_no_signal(Settings.show_tutorial_hints)
	_syncing = true
	master_slider.value = Settings.get_bus_volume(&"Master")
	music_slider.value = Settings.get_bus_volume(&"Music")
	effects_slider.value = Settings.get_bus_volume(&"SFX")
	ambience_slider.value = Settings.get_bus_volume(&"Ambience")
	_select_frame_rate(Settings.frame_rate)
	_select_visual_style(Settings.visual_style_id)
	cloud_style_option.select(cloud_style_option.get_item_index(Settings.cloud_style))
	vsync_check.button_pressed = Settings.vsync_enabled
	fullscreen_check.button_pressed = Settings.fullscreen_enabled
	if vsync_graphic != null:
		vsync_graphic.set_state(Settings.vsync_enabled, false)
	if fullscreen_graphic != null:
		fullscreen_graphic.set_state(Settings.fullscreen_enabled, false)
	_syncing = false
	_update_volume_labels()
	_update_fps_label()


func _select_frame_rate(max_fps: int) -> void:
	for index: int in range(frame_rate_option.item_count):
		if int(frame_rate_option.get_item_metadata(index)) == max_fps:
			frame_rate_option.select(index)
			return
	frame_rate_option.select(0)


func _select_visual_style(style_id: StringName) -> void:
	for index: int in range(visual_style_option.item_count):
		if StringName(visual_style_option.get_item_metadata(index)) == style_id:
			visual_style_option.select(index)
			return
	if visual_style_option.item_count > 0:
		visual_style_option.select(0)


func _on_settings_visual_style_changed(style_id: StringName) -> void:
	var prev_syncing: bool = _syncing
	_syncing = true
	_select_visual_style(style_id)
	_syncing = prev_syncing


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
	return "Unlimited" if max_fps == 0 else "%d FPS" % max_fps


func _queue_save() -> void:
	save_timer.start()


func _on_master_slider_value_changed(value: float) -> void:
	if _syncing:
		return
	Settings.set_bus_volume(&"Master", value)
	master_value.text = _format_percent(value)
	_tween_label_pop(master_value)
	_queue_save()


func _on_music_slider_value_changed(value: float) -> void:
	if _syncing:
		return
	Settings.set_bus_volume(&"Music", value)
	music_value.text = _format_percent(value)
	_tween_label_pop(music_value)
	_queue_save()


func _on_effects_slider_value_changed(value: float) -> void:
	if _syncing:
		return
	Settings.set_bus_volume(&"SFX", value)
	effects_value.text = _format_percent(value)
	_tween_label_pop(effects_value)
	_queue_save()


func _on_ambience_slider_value_changed(value: float) -> void:
	if _syncing:
		return
	Settings.set_bus_volume(&"Ambience", value)
	ambience_value.text = _format_percent(value)
	_tween_label_pop(ambience_value)
	_queue_save()


func _on_frame_rate_selected(index: int) -> void:
	if _syncing:
		return
	Settings.set_frame_rate(int(frame_rate_option.get_item_metadata(index)))
	UiFeedback.tween_scale(frame_rate_option, Vector2(1.04, 1.04))
	_update_fps_label()
	_queue_save()


func _on_visual_style_selected(index: int) -> void:
	if _syncing:
		return
	var style_id: StringName = StringName(visual_style_option.get_item_metadata(index))
	Settings.set_visual_style(style_id)
	UiFeedback.tween_scale(visual_style_option, Vector2(1.04, 1.04))
	_queue_save()


## Applies the cloud preset and uses the existing deferred settings save.
func _on_cloud_style_selected(index: int) -> void:
	if _syncing:
		return
	Settings.set_cloud_style(cloud_style_option.get_item_id(index))
	UiFeedback.tween_scale(cloud_style_option, Vector2(1.04, 1.04))
	_queue_save()


func _on_vsync_toggled(enabled: bool) -> void:
	if vsync_graphic != null:
		vsync_graphic.set_state(enabled, not _syncing)
	if not _syncing:
		_tween_switch_punch(vsync_check)
		Settings.set_vsync(enabled)
		_queue_save()


func _on_fullscreen_toggled(enabled: bool) -> void:
	if fullscreen_graphic != null:
		fullscreen_graphic.set_state(enabled, not _syncing)
	if not _syncing:
		_tween_switch_punch(fullscreen_check)
		Settings.set_fullscreen(enabled)
		_queue_save()


## Applies the same preference from the main menu and pause settings.
func _on_tutorial_hints_toggled(enabled: bool) -> void:
	Settings.set_show_tutorial_hints(enabled)


func _on_save_timer_timeout() -> void:
	Settings.save_settings()


func _on_fps_timer_timeout() -> void:
	if visible:
		_update_fps_label()


func _on_close_pressed() -> void:
	close_menu()
