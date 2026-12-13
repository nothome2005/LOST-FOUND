class_name LockpickSkillCheck
extends Control

## Dead by Daylight style circular reaction check for picking padlocks.

signal completed(success: bool)
signal check_progressed(completed_checks: int, total_checks: int)

@export_group("Skill Check")
@export_range(1, 10, 1) var min_checks: int = 2
@export_range(1, 10, 1) var max_checks: int = 5
@export_range(15.0, 90.0, 1.0, "suffix:deg") var min_zone_span_deg: float = 34.0
@export_range(20.0, 110.0, 1.0, "suffix:deg") var max_zone_span_deg: float = 64.0
@export_range(100.0, 400.0, 5.0, "suffix:deg/s") var min_sweep_speed_deg: float = 200.0
@export_range(140.0, 520.0, 5.0, "suffix:deg/s") var max_sweep_speed_deg: float = 340.0
@export_range(0.0, 1.0, 0.05) var reverse_direction_chance: float = 0.4
@export_range(0.0, 1.0, 0.05) var mid_sweep_change_chance: float = 0.35
@export_range(48.0, 140.0, 2.0, "suffix:px") var ring_radius: float = 78.0
@export_range(0.05, 1.0, 0.01, "suffix:s") var inter_check_delay: float = 0.22

@onready var _dial_panel: Control = %DialPanel
@onready var _dial_content: Control = %DialContent
@onready var _dial_canvas: Control = %DialCanvas
@onready var _title_label: Label = %TitleLabel
@onready var _prompt_label: Label = %PromptLabel

var _active: bool = false
var _armed: bool = false
var _transitioning: bool = false
var _needle_deg: float = 0.0
var _traveled_deg: float = 0.0
var _max_travel_deg: float = 360.0
var _direction: int = 1
var _current_speed_deg: float = 270.0
var _current_zone_span_deg: float = 52.0
var _zone_start_deg: float = 160.0
var _mid_change_pending: bool = false
var _mid_change_trigger_deg: float = 0.0
var _total_checks: int = 1
var _completed_checks: int = 0
var _target_lock: BaggageLock
var _tools: Node
var _feedback_color: Color = Color.TRANSPARENT
var _anim_tween: Tween


func _ready() -> void:
	add_to_group(&"lockpick_skill_check")
	visible = false
	if _dial_canvas != null and not _dial_canvas.draw.is_connected(_on_dial_draw):
		_dial_canvas.draw.connect(_on_dial_draw)


func is_active() -> bool:
	return _active


func start(lock: BaggageLock, tools: Node = null) -> void:
	if _active or lock == null:
		return
	_kill_anim()
	_target_lock = lock
	_tools = tools
	_total_checks = randi_range(mini(min_checks, max_checks), maxi(min_checks, max_checks))
	_completed_checks = 0
	_active = true
	visible = true
	modulate.a = 1.0
	_prepare_check(true)


func _prepare_check(initial: bool) -> void:
	if not _active:
		return
	_current_zone_span_deg = randf_range(minf(min_zone_span_deg, max_zone_span_deg), maxf(min_zone_span_deg, max_zone_span_deg))
	_current_speed_deg = randf_range(minf(min_sweep_speed_deg, max_sweep_speed_deg), maxf(min_sweep_speed_deg, max_sweep_speed_deg))
	_direction = -1 if randf() < reverse_direction_chance else 1
	_needle_deg = randf_range(0.0, 360.0)
	_traveled_deg = 0.0
	_max_travel_deg = 360.0
	var offset: float = randf_range(75.0, maxf(85.0, 325.0 - _current_zone_span_deg))
	_zone_start_deg = fposmod(_needle_deg + offset, 360.0) if _direction > 0 else fposmod(_needle_deg - offset - _current_zone_span_deg, 360.0)
	_mid_change_pending = randf() < mid_sweep_change_chance
	_mid_change_trigger_deg = randf_range(40.0, 95.0)
	_feedback_color = Color.TRANSPARENT
	_transitioning = false
	_armed = false
	if _dial_content != null:
		_dial_content.position = Vector2.ZERO
	if _dial_panel != null:
		var panel_size: Vector2 = _dial_panel.size if _dial_panel.size != Vector2.ZERO else _dial_panel.custom_minimum_size
		_dial_panel.pivot_offset = panel_size * 0.5
		_dial_panel.scale = Vector2.ONE * (0.86 if initial else 0.94)
		_kill_anim()
		_anim_tween = create_tween()
		_anim_tween.tween_property(_dial_panel, "scale", Vector2.ONE, 0.10 if initial else 0.08).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if _title_label != null:
		_title_label.text = "PICK LOCK %d/%d" % [_completed_checks + 1, _total_checks]
	if _prompt_label != null:
		_prompt_label.text = "SPACE / LMB"
	if _dial_canvas != null:
		_dial_canvas.queue_redraw()
	call_deferred(&"_arm_input")


func _arm_input() -> void:
	_armed = _active and not _transitioning


func attempt_hit() -> void:
	if not _active or not _armed or _transitioning:
		return
	if fposmod(_needle_deg - _zone_start_deg, 360.0) <= _current_zone_span_deg:
		_succeed()
	else:
		_fail()


func cancel() -> void:
	_kill_anim()
	_active = false
	_armed = false
	_transitioning = false
	_completed_checks = 0
	_total_checks = 0
	_target_lock = null
	_tools = null
	visible = false


func _process(delta: float) -> void:
	if not _active or _transitioning:
		return
	var step_deg: float = _current_speed_deg * delta
	_needle_deg = fposmod(_needle_deg + float(_direction) * step_deg, 360.0)
	_traveled_deg += step_deg
	if _mid_change_pending and _traveled_deg >= _mid_change_trigger_deg:
		_maybe_apply_mid_sweep_change()
	if _dial_canvas != null:
		_dial_canvas.queue_redraw()
	if _traveled_deg >= _max_travel_deg:
		_fail()


func _distance_to_zone_in_direction(angle_deg: float, dir: int) -> float:
	return fposmod(_zone_start_deg - angle_deg, 360.0) if dir > 0 else fposmod(angle_deg - fposmod(_zone_start_deg + _current_zone_span_deg, 360.0), 360.0)


func _maybe_apply_mid_sweep_change() -> void:
	_mid_change_pending = false
	if _distance_to_zone_in_direction(_needle_deg, _direction) <= 55.0:
		return
	_current_speed_deg = randf_range(minf(min_sweep_speed_deg, max_sweep_speed_deg), maxf(min_sweep_speed_deg, max_sweep_speed_deg))
	if randf() < reverse_direction_chance and _distance_to_zone_in_direction(_needle_deg, -_direction) > 70.0:
		_direction *= -1
		_max_travel_deg = maxf(_max_travel_deg, 360.0 + _traveled_deg * 2.0)


func _succeed() -> void:
	_completed_checks += 1
	_armed = false
	_feedback_color = Color(0.28, 0.92, 0.48, 1.0)
	if _dial_canvas != null:
		_dial_canvas.queue_redraw()
	if _tools != null and _tools.has_method(&"play_tool_action"):
		_tools.call(&"play_tool_action", &"lockpick")
	check_progressed.emit(_completed_checks, _total_checks)
	if _completed_checks < _total_checks:
		_transitioning = true
		_kill_anim()
		_anim_tween = create_tween()
		_anim_tween.tween_interval(inter_check_delay)
		_anim_tween.tween_callback(func() -> void: _prepare_check(false))
		return
	_active = false
	_transitioning = false
	var lock: BaggageLock = _target_lock
	_target_lock = null
	_tools = null
	if is_instance_valid(lock):
		lock.complete_lockpick_success()
	completed.emit(true)
	_fade_out(0.18)


func _fail() -> void:
	_active = false
	_armed = false
	_transitioning = false
	_completed_checks = 0
	_total_checks = 0
	_feedback_color = Color(0.95, 0.28, 0.28, 1.0)
	if _dial_canvas != null:
		_dial_canvas.queue_redraw()
	var lock: BaggageLock = _target_lock
	_target_lock = null
	_tools = null
	if is_instance_valid(lock):
		lock.fail_lockpick()
	completed.emit(false)
	if _dial_content != null:
		_kill_anim()
		_anim_tween = create_tween()
		for x_off: float in [-9.0, 9.0, -5.0, 0.0]:
			_anim_tween.tween_property(_dial_content, "position:x", x_off, 0.04)
		_anim_tween.tween_property(self, "modulate:a", 0.0, 0.16)
		_anim_tween.tween_callback(func() -> void: visible = false)
	else:
		_fade_out(0.24)


func _fade_out(duration: float) -> void:
	_kill_anim()
	_anim_tween = create_tween()
	_anim_tween.tween_property(self, "modulate:a", 0.0, duration)
	_anim_tween.tween_callback(func() -> void: visible = false)


func _kill_anim() -> void:
	if _anim_tween != null:
		_anim_tween.kill()


func _on_dial_draw() -> void:
	if _dial_canvas == null:
		return
	var center: Vector2 = _dial_canvas.size * 0.5
	var start_offset: float = -PI * 0.5
	var has_fb: bool = _feedback_color.a > 0.01
	_dial_canvas.draw_circle(center, ring_radius + 12.0, Color(0.05, 0.06, 0.08, 0.62))
	_dial_canvas.draw_arc(center, ring_radius, 0.0, TAU, 64, Color(0.08, 0.10, 0.12, 0.86), 12.0, true)
	_dial_canvas.draw_arc(center, ring_radius, 0.0, TAU, 64, _feedback_color if has_fb else Color(0.76, 0.82, 0.85, 0.45), 2.0, true)
	_dial_canvas.draw_arc(center, ring_radius, start_offset + deg_to_rad(_zone_start_deg), start_offset + deg_to_rad(_zone_start_deg + _current_zone_span_deg), 24, _feedback_color if has_fb else Color(0.98, 0.78, 0.28, 0.96), 10.0, true)
	var needle_rad: float = start_offset + deg_to_rad(_needle_deg)
	var dir: Vector2 = Vector2(cos(needle_rad), sin(needle_rad))
	_dial_canvas.draw_line(center + dir * (ring_radius - 13.0), center + dir * (ring_radius + 11.0), Color(0.98, 0.26, 0.22, 1.0), 4.0, true)
	_dial_canvas.draw_circle(center + dir * ring_radius, 4.5, Color.WHITE)
