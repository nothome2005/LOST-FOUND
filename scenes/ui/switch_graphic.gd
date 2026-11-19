class_name SwitchGraphic
extends Control

## Visual toggle switch for CheckButton with smooth Tween-animated knob slide and color transition.

const OFF_X: float = 5.0
const ON_X: float = 25.0

const COLOR_OFF_BG: Color = Color(0.847, 0.8, 0.659, 1.0) # #D8CCA8
const COLOR_OFF_BORDER: Color = Color(0.62, 0.56, 0.447, 1.0) # #9E8F72
const COLOR_OFF_KNOB: Color = Color(0.42, 0.45, 0.443, 1.0) # #6B7371

const COLOR_ON_BG: Color = Color(0.761, 0.525, 0.204, 1.0) # #C28634
const COLOR_ON_BORDER: Color = Color(0.478, 0.31, 0.086, 1.0) # #7A4F16
const COLOR_ON_KNOB: Color = Color(1.0, 0.984, 0.949, 1.0) # #FFFBF2

@onready var pill: Panel = %Pill
@onready var knob: Panel = %Knob

var _pill_style: StyleBoxFlat
var _knob_style: StyleBoxFlat
var _tween: Tween
var _squash_tween: Tween


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	_init_styles()


func _init_styles() -> void:
	if _pill_style != null:
		return
	var base_pill: StyleBoxFlat = pill.get_theme_stylebox(&"panel") as StyleBoxFlat
	_pill_style = (base_pill.duplicate() if base_pill != null else StyleBoxFlat.new()) as StyleBoxFlat
	pill.add_theme_stylebox_override(&"panel", _pill_style)

	var base_knob: StyleBoxFlat = knob.get_theme_stylebox(&"panel") as StyleBoxFlat
	_knob_style = (base_knob.duplicate() if base_knob != null else StyleBoxFlat.new()) as StyleBoxFlat
	knob.add_theme_stylebox_override(&"panel", _knob_style)
	knob.pivot_offset = knob.custom_minimum_size * 0.5


func set_state(enabled: bool, animated: bool = true) -> void:
	_init_styles()

	var target_x: float = ON_X if enabled else OFF_X
	var target_bg: Color = COLOR_ON_BG if enabled else COLOR_OFF_BG
	var target_border: Color = COLOR_ON_BORDER if enabled else COLOR_OFF_BORDER
	var target_knob: Color = COLOR_ON_KNOB if enabled else COLOR_OFF_KNOB

	if not animated:
		if _tween and _tween.is_valid():
			_tween.kill()
		if _squash_tween and _squash_tween.is_valid():
			_squash_tween.kill()
		knob.position.x = target_x
		knob.scale = Vector2.ONE
		_pill_style.bg_color = target_bg
		_pill_style.border_color = target_border
		_knob_style.bg_color = target_knob
		return

	if _tween and _tween.is_valid():
		_tween.kill()
	if _squash_tween and _squash_tween.is_valid():
		_squash_tween.kill()

	_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_parallel(true)
	_tween.tween_property(knob, "position:x", target_x, 0.20).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_pill_style, "bg_color", target_bg, 0.18)
	_tween.tween_property(_pill_style, "border_color", target_border, 0.18)
	_tween.tween_property(_knob_style, "bg_color", target_knob, 0.18)

	_squash_tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	_squash_tween.tween_property(knob, "scale", Vector2(1.22, 0.85), 0.07).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_squash_tween.tween_property(knob, "scale", Vector2.ONE, 0.13).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
