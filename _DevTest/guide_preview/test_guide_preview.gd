extends Control

## Interactive test bench for evaluating the 2K skeletal guide animation in _DevTest.

@onready var background_rect: ColorRect = %BackgroundRect
@onready var full_stage: Control = %FullStage
@onready var call_stage: Control = %CallStage
@onready var full_guide: GuideCharacterPreview = %FullGuide
@onready var call_guide: GuideCharacterPreview = %CallGuide
@onready var talk_button: Button = %TalkButton
@onready var blink_button: Button = %BlinkButton
@onready var expression_option: OptionButton = %ExpressionOption
@onready var bg_option: OptionButton = %BgOption
@onready var breath_slider: HSlider = %BreathSlider
@onready var hair_slider: HSlider = %HairSlider
@onready var breath_value_label: Label = %BreathValue
@onready var hair_value_label: Label = %HairValue
@onready var call_status_label: Label = %CallStatusLabel
@onready var wave_bars: HBoxContainer = %WaveBars

var _wave_time: float = 0.0
var _talking: bool = true


func _ready() -> void:
	expression_option.add_item("Closed Smile", GuideCharacterPreview.IdleExpression.CLOSED_SMILE)
	expression_option.add_item("Big Smile", GuideCharacterPreview.IdleExpression.BIG_SMILE)
	expression_option.add_item("Playful Smirk", GuideCharacterPreview.IdleExpression.SMIRK)
	expression_option.selected = 0

	bg_option.add_item("Dark Hangar Slate", 0)
	bg_option.add_item("Retro CRT Green", 1)
	bg_option.add_item("Light Studio", 2)
	bg_option.selected = 0

	full_stage.resized.connect(_layout_stages)
	call_stage.resized.connect(_layout_stages)
	talk_button.toggled.connect(_on_talk_toggled)
	blink_button.pressed.connect(_on_blink_pressed)
	expression_option.item_selected.connect(_on_expression_selected)
	bg_option.item_selected.connect(_on_bg_selected)
	breath_slider.value_changed.connect(_on_breath_changed)
	hair_slider.value_changed.connect(_on_hair_changed)

	talk_button.button_pressed = true
	_apply_talking(true)
	_on_breath_changed(breath_slider.value)
	_on_hair_changed(hair_slider.value)
	_layout_stages.call_deferred()


func _layout_stages() -> void:
	if full_stage.size.x > 10.0 and full_stage.size.y > 10.0:
		var fs: float = minf(full_stage.size.x / 1536.0, full_stage.size.y / 2048.0) * 0.96
		full_guide.scale = Vector2(fs, fs)
		full_guide.position = full_stage.size * 0.5 - Vector2(768.0, 1024.0) * fs
	if call_stage.size.x > 10.0 and call_stage.size.y > 10.0:
		var cs: float = minf(call_stage.size.x / 720.0, call_stage.size.y / 760.0)
		call_guide.scale = Vector2(cs, cs)
		call_guide.position = Vector2(call_stage.size.x * 0.5 - 736.0 * cs, call_stage.size.y * 0.5 - 375.0 * cs)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key: InputEventKey = event as InputEventKey
		if key.pressed and not key.echo:
			if key.keycode == KEY_SPACE:
				talk_button.button_pressed = not talk_button.button_pressed
				get_viewport().set_input_as_handled()
			elif key.keycode == KEY_B:
				_on_blink_pressed()
				get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	_wave_time += delta
	for i: int in range(wave_bars.get_child_count()):
		var bar: ColorRect = wave_bars.get_child(i) as ColorRect
		if bar == null:
			continue
		var level: float = 0.18
		if _talking:
			level = 0.30 + 0.70 * absf(sin(_wave_time * (7.5 + float(i) * 1.4) + float(i) * 0.9))
		bar.custom_minimum_size.y = 4.0 + level * 22.0


func _on_talk_toggled(pressed: bool) -> void:
	_apply_talking(pressed)


func _apply_talking(talking: bool) -> void:
	_talking = talking
	full_guide.is_talking = talking
	call_guide.is_talking = talking
	talk_button.text = "Talking: ON (Space)" if talking else "Talking: OFF (Space)"
	call_status_label.text = "● LIVE TRANSMISSION — DISPATCH" if talking else "○ STANDBY — MONITORING"
	call_status_label.modulate = Color(0.45, 0.96, 0.58) if talking else Color(0.95, 0.78, 0.38)


func _on_blink_pressed() -> void:
	full_guide.trigger_blink()
	call_guide.trigger_blink()


func _on_expression_selected(index: int) -> void:
	var expr: GuideCharacterPreview.IdleExpression = expression_option.get_item_id(index) as GuideCharacterPreview.IdleExpression
	full_guide.idle_expression = expr
	call_guide.idle_expression = expr


func _on_bg_selected(index: int) -> void:
	match index:
		0:
			background_rect.color = Color(0.11, 0.13, 0.17, 1.0)
		1:
			background_rect.color = Color(0.05, 0.12, 0.08, 1.0)
		2:
			background_rect.color = Color(0.84, 0.85, 0.87, 1.0)


func _on_breath_changed(value: float) -> void:
	full_guide.breath_intensity = value
	call_guide.breath_intensity = value
	breath_value_label.text = "%.2fx" % value


func _on_hair_changed(value: float) -> void:
	full_guide.hair_breeze_intensity = value
	call_guide.hair_breeze_intensity = value
	hair_value_label.text = "%.2fx" % value
