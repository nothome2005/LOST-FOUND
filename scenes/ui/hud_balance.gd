class_name HudBalance
extends PanelContainer

## Displays the player's credit balance, rolling counter animations, and delta badges.

const DELTA_BADGE_SCENE: PackedScene = preload("res://scenes/ui/balance_delta_badge.tscn")
const BG_BASE := Color(0.945, 0.91, 0.835, 0.97)
const BORDER_BASE := Color(0.45, 0.36, 0.24, 0.88)
const TEXT_BASE := Color(0.1, 0.08, 0.055, 1.0)
const ICON_BASE := Color(0.32, 0.22, 0.12, 0.95)
const CREDIT_ACCENT := Color(0.11, 0.44, 0.22, 1.0)
const FINE_ACCENT := Color(0.68, 0.14, 0.12, 1.0)
const ORDER_ACCENT := Color(0.58, 0.36, 0.12, 1.0)

@onready var _balance_label: Label = get_node_or_null("%HudBalanceLabel") as Label
@onready var _credits_icon: TextureRect = get_node_or_null("%CreditsIcon") as TextureRect
@onready var _delta_feed: VBoxContainer = get_node_or_null("%BalanceDeltaFeed") as VBoxContainer
@onready var _directives: DirectiveEconomy = get_node_or_null("/root/Directives") as DirectiveEconomy

var suppress_fx: bool = false

var _roll_tween: Tween
var _fx_tween: Tween
var _card_style: StyleBoxFlat
var _base_x: float = 228.0
var _displayed_balance: int = -1
var _last_known_balance: int = -1


func _ready() -> void:
	_base_x = position.x
	var base_style: StyleBoxFlat = get_theme_stylebox(&"panel") as StyleBoxFlat
	if base_style != null:
		_card_style = base_style.duplicate() as StyleBoxFlat
		add_theme_stylebox_override(&"panel", _card_style)
	if _directives == null:
		return
	_directives.balance_changed.connect(_on_balance_changed)
	_directives.notification_posted.connect(_on_notification_posted)
	_last_known_balance = _directives.balance
	_displayed_balance = _directives.balance
	_set_label(_directives.balance)


func _on_balance_changed(new_balance: int) -> void:
	if _last_known_balance < 0:
		_last_known_balance = new_balance
		_displayed_balance = new_balance
		_set_label(new_balance)
		return
	var delta: int = new_balance - _last_known_balance
	_last_known_balance = new_balance
	if delta == 0:
		return
	if suppress_fx:
		_displayed_balance = new_balance
		_set_label(new_balance)
		return
	_play_roll(new_balance)
	_play_feedback(delta, delta < 0)
	_spawn_delta_badge(delta, delta < 0)


func _on_notification_posted(title: String, _message: String, is_success: bool) -> void:
	if is_success or _last_known_balance != 0 or suppress_fx:
		return
	if title.contains("MISSED") or title.contains("ERROR") or title.contains("BREACH"):
		_play_feedback(0, true)
		_spawn_delta_badge(0, true)


func _set_label(amount: int) -> void:
	if _balance_label != null:
		_balance_label.text = "%d CR" % amount


func _play_roll(target_balance: int) -> void:
	UiFeedback.kill_tween(_roll_tween)
	var start_val: int = _displayed_balance if _displayed_balance >= 0 else target_balance
	_displayed_balance = target_balance
	_roll_tween = create_tween()
	_roll_tween.tween_method(
		func(v: float) -> void: _set_label(int(round(v))),
		float(start_val),
		float(target_balance),
		0.42
	).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _play_feedback(delta: int, is_fine: bool) -> void:
	UiFeedback.kill_tween(_fx_tween)
	pivot_offset = size * 0.5
	position.x = _base_x
	var accent: Color = FINE_ACCENT if is_fine else (CREDIT_ACCENT if delta > 0 else ORDER_ACCENT)
	var duration: float = 0.72 if is_fine else 0.55

	_fx_tween = create_tween().set_parallel(true)
	if _card_style != null:
		_card_style.border_color = accent
		_card_style.bg_color = Color(0.97, 0.84, 0.82, 0.98) if is_fine else Color(0.86, 0.95, 0.86, 0.98)
		_fx_tween.tween_property(_card_style, "border_color", BORDER_BASE, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_fx_tween.tween_property(_card_style, "bg_color", BG_BASE, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if _balance_label != null:
		_balance_label.add_theme_color_override(&"font_color", accent)
		_fx_tween.tween_method(
			func(c: Color) -> void: _balance_label.add_theme_color_override(&"font_color", c),
			accent, TEXT_BASE, duration
		).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	scale = Vector2(1.06, 1.06) if is_fine else Vector2(1.1, 1.1)
	_fx_tween.tween_property(self, "scale", Vector2.ONE, 0.28 if is_fine else 0.30).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	if is_fine:
		var shake: Tween = create_tween()
		for offset_x: float in [7.0, -6.0, 5.0, -3.5, 2.0, 0.0]:
			shake.tween_property(self, "position:x", _base_x + offset_x, 0.048)
		if _credits_icon != null:
			_credits_icon.modulate = accent
			_fx_tween.tween_property(_credits_icon, "modulate", ICON_BASE, duration)
	elif _credits_icon != null:
		_credits_icon.pivot_offset = _credits_icon.size * 0.5
		_credits_icon.scale = Vector2(1.24, 1.24)
		_credits_icon.rotation_degrees = -14.0
		_fx_tween.tween_property(_credits_icon, "scale", Vector2.ONE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_fx_tween.tween_property(_credits_icon, "rotation_degrees", 0.0, 0.34).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _spawn_delta_badge(delta: int, is_fine: bool) -> void:
	if _delta_feed == null or DELTA_BADGE_SCENE == null:
		return
	while _delta_feed.get_child_count() >= 3:
		var oldest: Node = _delta_feed.get_child(0)
		_delta_feed.remove_child(oldest)
		oldest.queue_free()
	var badge: PanelContainer = DELTA_BADGE_SCENE.instantiate() as PanelContainer
	if badge == null:
		return
	var accent: Color = FINE_ACCENT if is_fine else (CREDIT_ACCENT if delta > 0 else ORDER_ACCENT)
	var style: StyleBoxFlat = badge.get_theme_stylebox(&"panel") as StyleBoxFlat
	if style != null:
		var inst_style: StyleBoxFlat = style.duplicate() as StyleBoxFlat
		inst_style.border_color = accent
		inst_style.bg_color = Color(0.18, 0.05, 0.05, 0.95) if is_fine else Color(0.055, 0.11, 0.085, 0.94)
		badge.add_theme_stylebox_override(&"panel", inst_style)
	var tag_lbl: Label = badge.get_node_or_null("Row/TagLabel") as Label
	var amt_lbl: Label = badge.get_node_or_null("Row/AmountLabel") as Label
	if tag_lbl != null:
		tag_lbl.text = "FINE" if is_fine else "ORDER"
		tag_lbl.visible = is_fine or delta < 0
		tag_lbl.add_theme_color_override(&"font_color", Color(1.0, 0.72, 0.7, 0.95) if is_fine else Color(0.84, 0.9, 0.85, 0.9))
	if amt_lbl != null:
		amt_lbl.text = ("-%d CR" % absi(delta)) if is_fine else ("+%d CR" % delta if delta > 0 else "%d CR" % delta)
		amt_lbl.add_theme_color_override(&"font_color", accent)
	_delta_feed.add_child(badge)
	UiFeedback.play_popup_toast(badge, 0.76, 0.14, 0.22, 1.65 if is_fine else 1.25, 0.32, badge.queue_free)
