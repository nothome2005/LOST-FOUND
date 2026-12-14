extends TextureRect

## Paper motion complements the scale feedback provided by MainMenu.

@export_group("Layout")
## Fraction of the folder available between the two stamps.
@export_range(0.25, 0.55, 0.01) var title_width: float = 0.405
## Delay between consecutive tags sliding onto the folder.
@export_range(0.0, 0.3, 0.01) var stagger: float = 0.085

## Original logo and GameTitle label.
@onready var title_row: HBoxContainer = %TitleRow
## Game version printed inside the tilted archive stamp.
@onready var version_stamp: Label = %VersionStamp
## Tags in entrance order.
@onready var tabs: Array[Button] = [%StartButton, %SettingsButton, %QuitButton, %AboutButton]

## Each tag can reverse its movement independently.
var _motion: Dictionary[Button, Tween] = {}
## Preserve the original tilt of the printed labels.
var _rest_angle: Dictionary[Button, float] = {}


## Let the aspect container finish layout before measuring the title.
func _ready() -> void:
	version_stamp.text = str(ProjectSettings.get_setting("application/config/version"))
	version_stamp.resized.connect(_fit_title)
	resized.connect(_fit_title)
	title_row.resized.connect(_fit_title)
	title_row.modulate.a = 0.0
	for tab: Button in tabs:
		_rest_angle[tab] = tab.rotation
		tab.modulate.a = 0.0
		tab.mouse_entered.connect(_lift.bind(tab, true))
		tab.mouse_exited.connect(_lower.bind(tab))
		tab.focus_entered.connect(_lift.bind(tab, true))
		tab.focus_exited.connect(_lower.bind(tab))
		tab.button_down.connect(_lift.bind(tab, false))
		tab.button_up.connect(_lower.bind(tab))
	_enter.call_deferred()


## Keep the original glyph proportions and outline at any aspect ratio.
func _fit_title() -> void:
	if version_stamp.size.x > 0.0:
		version_stamp.scale = Vector2.ONE * minf(size.x * 0.041 / version_stamp.size.x, size.y * 0.031 / version_stamp.size.y)
	for tab: Button in tabs:
		tab.pivot_offset = tab.size * 0.5
	if title_row.size.x > 0.0:
		title_row.scale = Vector2.ONE * size.x * title_width / title_row.size.x


## Settle the header first, then deal the four tabs from the right.
func _enter() -> void:
	_fit_title()
	var intro: Tween = create_tween().set_parallel()
	intro.tween_property(title_row, "modulate:a", 1.0, 0.35)
	intro.tween_property(title_row, "rotation", 0.0, 0.56).from(-0.055).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for index: int in tabs.size():
		var tab: Button = tabs[index]
		var delay: float = 0.14 + stagger * index
		intro.tween_property(tab, "modulate:a", 1.0, 0.28).set_delay(delay)
		for side: String in ["offset_left", "offset_right"]:
			intro.tween_property(tab, side, 0.0, 0.48).from(tab.size.x * 0.22).set_delay(delay).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Preserve keyboard feedback when the mouse leaves a focused button.
func _lower(tab: Button) -> void:
	_lift(tab, tab.has_focus() or tab.is_hovered())


## Tilt the physical label and warm its highlights without moving its anchors.
func _lift(tab: Button, raised: bool) -> void:
	if _motion.has(tab):
		_motion[tab].kill()
	var tween: Tween = create_tween().set_parallel().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_motion[tab] = tween
	tween.tween_property(tab, "rotation", _rest_angle[tab] - (0.018 if raised else 0.0), 0.18)
	tween.tween_property(tab, "modulate:r", 1.065 if raised else 1.0, 0.16)
	tween.tween_property(tab, "modulate:g", 1.045 if raised else 1.0, 0.16)
