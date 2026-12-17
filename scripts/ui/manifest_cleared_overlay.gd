class_name ManifestClearedOverlay
extends ColorRect

## Skeuomorphic Terminal 04 shift clearance report shown when all 5,000 AN-225 bags are cleared.

signal return_to_menu_requested
signal continue_shift_requested

@onready var _report_card: Control = %ReportCard
@onready var _stamp_badge: PanelContainer = %StampBadge
@onready var _bags_value: Label = %BagsValue
@onready var _confiscated_value: Label = %ConfiscatedValue
@onready var _balance_value: Label = %BalanceValue
@onready var _bestiary_value: Label = %BestiaryValue
@onready var _equipment_value: Label = %EquipmentValue
@onready var _time_value: Label = %TimeValue
@onready var _continue_button: Button = %ContinueButton
@onready var _menu_button: Button = %MenuButton
@onready var _paper_sfx: AudioStreamPlayer = %PaperSfx
@onready var _stamp_sfx: AudioStreamPlayer = %StampSfx

var _anim_tween: Tween


func _ready() -> void:
	hide()
	for btn: Button in [_continue_button, _menu_button]:
		UiFeedback.attach_button(btn)


## Populates shift statistics and plays the paper arrival + ink stamp reveal.
func show_report(stats: Dictionary) -> void:
	_bags_value.text = str(int(stats.get("archived_luggage", 0)))
	_confiscated_value.text = str(int(stats.get("confiscated_items", 0)))
	_balance_value.text = "%d CR" % int(stats.get("peak_balance", 0))
	_bestiary_value.text = "%d / %d" % [int(stats.get("bestiary_count", 0)), int(stats.get("bestiary_total", 23))]
	_equipment_value.text = str(int(stats.get("equipment_count", 0)))
	_time_value.text = _format_duration(float(stats.get("shift_seconds", 0.0)))

	visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_menu_button.grab_focus()
	_play_reveal()


func hide_report() -> void:
	UiFeedback.kill_tween(_anim_tween)
	visible = false


func _play_reveal() -> void:
	UiFeedback.kill_tween(_anim_tween)
	if _paper_sfx != null:
		_paper_sfx.play()

	_report_card.pivot_offset = _report_card.size * 0.5
	_report_card.scale = Vector2(0.92, 0.92)
	_report_card.modulate.a = 0.0

	_stamp_badge.pivot_offset = _stamp_badge.size * 0.5
	_stamp_badge.scale = Vector2(1.85, 1.85)
	_stamp_badge.modulate.a = 0.0
	_stamp_badge.rotation_degrees = -6.0

	var mat: ShaderMaterial = material as ShaderMaterial
	if mat != null:
		mat.set_shader_parameter(&"blur_amount", 0.0)
		mat.set_shader_parameter(&"vignette_opacity", 0.0)

	_anim_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_anim_tween.set_parallel(true)
	_anim_tween.tween_property(_report_card, "scale", Vector2.ONE, 0.36).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_anim_tween.tween_property(_report_card, "modulate:a", 1.0, 0.28)
	if mat != null:
		_anim_tween.tween_property(mat, "shader_parameter/blur_amount", 2.8, 0.45)
		_anim_tween.tween_property(mat, "shader_parameter/vignette_opacity", 0.72, 0.45)

	_anim_tween.chain().tween_interval(0.18)
	_anim_tween.chain().tween_callback(func() -> void:
		if _stamp_sfx != null:
			_stamp_sfx.play())
	_anim_tween.set_parallel(true)
	_anim_tween.tween_property(_stamp_badge, "modulate:a", 1.0, 0.10)
	_anim_tween.tween_property(_stamp_badge, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)


func _format_duration(total_seconds: float) -> String:
	var sec_int: int = maxi(0, int(round(total_seconds)))
	var hours: int = sec_int / 3600
	var minutes: int = (sec_int % 3600) / 60
	var seconds: int = sec_int % 60
	if hours > 0:
		return "%02d:%02d:%02d" % [hours, minutes, seconds]
	return "%02d:%02d" % [minutes, seconds]


func _on_menu_button_pressed() -> void:
	return_to_menu_requested.emit()


func _on_continue_button_pressed() -> void:
	continue_shift_requested.emit()
