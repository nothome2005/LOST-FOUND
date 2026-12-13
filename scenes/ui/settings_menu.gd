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
@onready var cloud_style_option: OptionButton = %CloudStyleOption
@onready var vsync_check: CheckButton = %VSyncCheck
@onready var fullscreen_check: CheckButton = %FullscreenCheck
@onready var enhanced_lighting_check: CheckButton = %EnhancedLightingCheck
@onready var tutorial_hints_check: CheckButton = %TutorialHintsCheck
@onready var vsync_graphic: SwitchGraphic = %VSyncGraphic
@onready var fullscreen_graphic: SwitchGraphic = %FullscreenGraphic
@onready var enhanced_lighting_graphic: SwitchGraphic = %EnhancedLightingGraphic
@onready var fps_value: Label = %FpsValue
@onready var save_timer: Timer = %SaveTimer
@onready var close_button: Button = %CloseButton

var _syncing: bool = false
var _current_tab_idx: int = 0


func _ready() -> void:
	var titles: Array[String] = ["AUDIO", "GRAPHICS", "GAMEPLAY"]
	for i: int in range(titles.size()):
		tabs.set_tab_title(i, titles[i])
	tabs.tab_changed.connect(_on_tab_changed)
	for btn: Control in [close_button, frame_rate_option, visual_style_option, cloud_style_option]:
		UiFeedback.attach_button(btn)
	for sw: Control in [vsync_check, fullscreen_check, enhanced_lighting_check]:
		_attach_hover_scale(sw, 1.06)
	for sl: Control in [master_slider, music_slider, effects_slider, ambience_slider]:
		_attach_hover_scale(sl, 1.02)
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
	if page == null:
		return
	var dir: float = 1.0 if tab_idx >= _current_tab_idx else -1.0
	_current_tab_idx = tab_idx
	page.position.x = 24.0 * dir
	page.modulate.a = 0.0
	var tw: Tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_parallel(true)
	tw.tween_property(page, "position:x", 0.0, 0.20).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(page, "modulate:a", 1.0, 0.20).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _attach_hover_scale(ctrl: Control, hover_scale: float) -> void:
	if ctrl == null:
		return
	ctrl.pivot_offset = ctrl.custom_minimum_size * 0.5
	var on_enter := func() -> void: _tween_scale(ctrl, Vector2(hover_scale, hover_scale))
	var on_exit := func() -> void: _tween_scale(ctrl, Vector2.ONE)
	ctrl.mouse_entered.connect(on_enter)
	ctrl.mouse_exited.connect(on_exit)
	ctrl.focus_entered.connect(on_enter)
	ctrl.focus_exited.connect(on_exit)


func _tween_scale(control: Control, target_scale: Vector2) -> void:
	control.pivot_offset = control.size * 0.5
	create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).tween_property(control, "scale", target_scale, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _tween_switch_punch(control: Control) -> void:
	control.pivot_offset = control.size * 0.5
	var tw: Tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(control, "scale", Vector2(0.90, 0.90), 0.05).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(control, "scale", Vector2(1.14, 1.14), 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(control, "scale", Vector2(1.06, 1.06) if (control.has_focus() or control.is_hovered()) else Vector2.ONE, 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	var flash: Tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	flash.tween_property(control, "modulate", Color(1.25, 1.15, 0.95, 1.0), 0.06)
	flash.tween_property(control, "modulate", Color.WHITE, 0.14)


func _tween_label_pop(label: Label) -> void:
	label.pivot_offset = label.size * 0.5
	var tw: Tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(label, "scale", Vector2(1.18, 1.18), 0.05).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(label, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func show_menu() -> void:
	visible = true
	_sync_controls()
	master_slider.grab_focus()


func close_menu() -> void:
	Settings.save_settings()
	visible = false
	closed.emit()


func _populate_frame_rates() -> void:
	frame_rate_option.clear()
	for max_fps: int in Settings.get_frame_rate_options():
		frame_rate_option.add_item("Unlimited" if max_fps == 0 else "%d FPS" % max_fps)
		frame_rate_option.set_item_metadata(frame_rate_option.item_count - 1, max_fps)


func _populate_visual_styles() -> void:
	visual_style_option.clear()
	for preset: VisualStylePreset in Settings.get_visual_style_presets():
		if preset == null:
			continue
		visual_style_option.add_item(preset.display_name)
		var idx: int = visual_style_option.item_count - 1
		visual_style_option.set_item_metadata(idx, preset.id)
		visual_style_option.set_item_tooltip(idx, preset.description)


func _sync_controls() -> void:
	tutorial_hints_check.set_pressed_no_signal(Settings.show_tutorial_hints)
	_syncing = true
	master_slider.value = Settings.get_bus_volume(&"Master")
	music_slider.value = Settings.get_bus_volume(&"Music")
	effects_slider.value = Settings.get_bus_volume(&"SFX")
	ambience_slider.value = Settings.get_bus_volume(&"Ambience")
	_select_by_meta(frame_rate_option, Settings.frame_rate)
	_select_by_meta(visual_style_option, Settings.visual_style_id)
	cloud_style_option.select(cloud_style_option.get_item_index(Settings.cloud_style))
	vsync_check.button_pressed = Settings.vsync_enabled
	fullscreen_check.button_pressed = Settings.fullscreen_enabled
	enhanced_lighting_check.button_pressed = Settings.enhanced_lighting
	if vsync_graphic != null:
		vsync_graphic.set_state(Settings.vsync_enabled, false)
	if fullscreen_graphic != null:
		fullscreen_graphic.set_state(Settings.fullscreen_enabled, false)
	if enhanced_lighting_graphic != null:
		enhanced_lighting_graphic.set_state(Settings.enhanced_lighting, false)
	_syncing = false
	for pair: Array in [[master_value, master_slider], [music_value, music_slider], [effects_value, effects_slider], [ambience_value, ambience_slider]]:
		(pair[0] as Label).text = "%d%%" % roundi((pair[1] as HSlider).value * 100.0)
	_update_fps_label()


func _select_by_meta(opt: OptionButton, target: Variant) -> void:
	for i: int in range(opt.item_count):
		if opt.get_item_metadata(i) == target:
			opt.select(i)
			return
	if opt.item_count > 0:
		opt.select(0)


func _on_settings_visual_style_changed(style_id: StringName) -> void:
	var prev: bool = _syncing
	_syncing = true
	_select_by_meta(visual_style_option, style_id)
	_syncing = prev


func _update_fps_label() -> void:
	fps_value.text = "%d FPS" % Engine.get_frames_per_second()


func _apply_bus_slider(bus: StringName, label: Label, value: float) -> void:
	if _syncing:
		return
	Settings.set_bus_volume(bus, value)
	label.text = "%d%%" % roundi(value * 100.0)
	_tween_label_pop(label)
	save_timer.start()


func _on_master_slider_value_changed(value: float) -> void: _apply_bus_slider(&"Master", master_value, value)
func _on_music_slider_value_changed(value: float) -> void: _apply_bus_slider(&"Music", music_value, value)
func _on_effects_slider_value_changed(value: float) -> void: _apply_bus_slider(&"SFX", effects_value, value)
func _on_ambience_slider_value_changed(value: float) -> void: _apply_bus_slider(&"Ambience", ambience_value, value)


func _on_frame_rate_selected(index: int) -> void:
	if _syncing:
		return
	Settings.set_frame_rate(int(frame_rate_option.get_item_metadata(index)))
	UiFeedback.tween_scale(frame_rate_option, Vector2(1.04, 1.04))
	_update_fps_label()
	save_timer.start()


func _on_visual_style_selected(index: int) -> void:
	if _syncing:
		return
	Settings.set_visual_style(StringName(visual_style_option.get_item_metadata(index)))
	UiFeedback.tween_scale(visual_style_option, Vector2(1.04, 1.04))
	save_timer.start()


func _on_cloud_style_selected(index: int) -> void:
	if _syncing:
		return
	Settings.set_cloud_style(cloud_style_option.get_item_id(index))
	UiFeedback.tween_scale(cloud_style_option, Vector2(1.04, 1.04))
	save_timer.start()


func _apply_switch(graphic: SwitchGraphic, check: CheckButton, setter: Callable, enabled: bool) -> void:
	if graphic != null:
		graphic.set_state(enabled, not _syncing)
	if not _syncing:
		_tween_switch_punch(check)
		setter.call(enabled)
		save_timer.start()


func _on_vsync_toggled(enabled: bool) -> void: _apply_switch(vsync_graphic, vsync_check, Settings.set_vsync, enabled)
func _on_fullscreen_toggled(enabled: bool) -> void: _apply_switch(fullscreen_graphic, fullscreen_check, Settings.set_fullscreen, enabled)
func _on_enhanced_lighting_toggled(enabled: bool) -> void: _apply_switch(enhanced_lighting_graphic, enhanced_lighting_check, Settings.set_enhanced_lighting, enabled)
func _on_tutorial_hints_toggled(enabled: bool) -> void: Settings.set_show_tutorial_hints(enabled)
func _on_save_timer_timeout() -> void: Settings.save_settings()
func _on_fps_timer_timeout() -> void:
	if visible:
		_update_fps_label()
func _on_close_pressed() -> void: close_menu()
