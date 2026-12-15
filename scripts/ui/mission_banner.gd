class_name MissionBanner
extends Control

## Displays the full-width dramatic mission announcement banner when stepping airside.

signal banner_finished

@export_group("Timing")
## Time the full banner fades and slides in.
@export_range(0.1, 2.0, 0.05, "suffix:s") var intro_duration: float = 0.35
## How long the banner remains centered at full opacity after fading in.
@export_range(1.0, 25.0, 0.25, "suffix:s") var hold_duration: float = 4.05
## Time the banner fades out after holding.
@export_range(0.1, 3.0, 0.05, "suffix:s") var outro_duration: float = 0.55

@onready var _band_panel: PanelContainer = %BandPanel
@onready var _eyebrow_label: Label = %EyebrowLabel
@onready var _headline_label: Label = %HeadlineLabel
@onready var _subline_label: Label = %SublineLabel
@onready var _detail_label: Label = %DetailLabel
@onready var _rule_top_left: ColorRect = %RuleTopLeft
@onready var _rule_top_right: ColorRect = %RuleTopRight
@onready var _rule_bottom_left: ColorRect = %RuleBottomLeft
@onready var _rule_bottom_right: ColorRect = %RuleBottomRight
@onready var _sfx: AudioStreamPlayer = %BannerSfx

var _tween: Tween
var _suppressed: bool = false


func _ready() -> void:
	hide()
	modulate.a = 0.0


## Shows the huge cinematic mission announcement across the viewport center.
func show_banner(
	headline: String = "SORT 5,000 BAGS",
	subline: String = "FROM THE AN-225 CARGO PLANE",
	eyebrow: String = "NEW MISSION",
	detail: String = "TERMINAL 04  ·  AIRSIDE APRON  ·  5,000 PIECES OF LUGGAGE ABOARD"
) -> void:
	if not is_inside_tree() or is_queued_for_deletion():
		return
	if _tween != null:
		_tween.kill()
	_eyebrow_label.text = eyebrow
	_headline_label.text = headline
	_subline_label.text = subline
	_detail_label.text = detail

	_rule_top_left.custom_minimum_size.x = 0.0
	_rule_top_right.custom_minimum_size.x = 0.0
	_rule_bottom_left.custom_minimum_size.x = 0.0
	_rule_bottom_right.custom_minimum_size.x = 0.0
	_band_panel.pivot_offset = _band_panel.size * 0.5
	_band_panel.scale = Vector2(1.04, 0.92)
	modulate.a = 0.0
	visible = not _suppressed

	if _sfx != null and _sfx.is_inside_tree():
		_sfx.play()

	_tween = create_tween()
	_tween.set_parallel(true)
	_tween.tween_property(self, "modulate:a", 1.0, intro_duration).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_band_panel, "scale", Vector2.ONE, intro_duration).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_rule_top_left, "custom_minimum_size:x", 220.0, intro_duration * 1.15).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_rule_top_right, "custom_minimum_size:x", 220.0, intro_duration * 1.15).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_rule_bottom_left, "custom_minimum_size:x", 150.0, intro_duration * 1.15).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_property(_rule_bottom_right, "custom_minimum_size:x", 150.0, intro_duration * 1.15).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.chain().tween_interval(hold_duration)
	_tween.chain().tween_property(self, "modulate:a", 0.0, outro_duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.tween_property(_band_panel, "scale", Vector2(0.985, 0.985), outro_duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_tween.chain().tween_callback(_on_banner_done)


func set_overlay_open(open: bool) -> void:
	_suppressed = open
	if open:
		visible = false
	elif _tween != null and _tween.is_valid() and _tween.is_running():
		visible = true


func is_banner_active() -> bool:
	return _tween != null and _tween.is_valid() and _tween.is_running()


func _on_banner_done() -> void:
	hide()
	banner_finished.emit()
