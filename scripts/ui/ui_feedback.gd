class_name UiFeedback
extends RefCounted

## Shared hover, focus, and press scale micro-tween helpers for UI controls.


static func attach_button(
	button: Button,
	hover_scale: float = 1.025,
	press_scale: float = 0.0,
	duration: float = 0.14,
	skip_disabled: bool = false
) -> void:
	if button == null:
		return
	button.pivot_offset = button.custom_minimum_size * 0.5
	var hover_vec: Vector2 = Vector2(hover_scale, hover_scale)
	button.mouse_entered.connect(func() -> void: tween_scale(button, hover_vec, duration, skip_disabled))
	button.mouse_exited.connect(func() -> void: tween_scale(button, Vector2.ONE, duration, skip_disabled))
	button.focus_entered.connect(func() -> void: tween_scale(button, hover_vec, duration, skip_disabled))
	button.focus_exited.connect(func() -> void: tween_scale(button, Vector2.ONE, duration, skip_disabled))
	if press_scale > 0.0:
		var press_vec: Vector2 = Vector2(press_scale, press_scale)
		button.button_down.connect(func() -> void: tween_scale(button, press_vec, 0.05, skip_disabled))
		button.button_up.connect(func() -> void:
			var target: Vector2 = hover_vec if button.has_focus() or button.is_hovered() else Vector2.ONE
			tween_scale(button, target, duration, skip_disabled)
		)


static func tween_scale(control: Control, target_scale: Vector2, duration: float = 0.14, skip_disabled: bool = false) -> void:
	if control == null:
		return
	if skip_disabled and control is BaseButton and (control as BaseButton).disabled:
		control.scale = Vector2.ONE
		return
	control.pivot_offset = control.size * 0.5
	var tween: Tween = control.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.tween_property(control, "scale", target_scale, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
