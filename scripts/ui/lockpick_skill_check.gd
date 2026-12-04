class_name LockpickSkillCheck
extends Control

## Dead by Daylight style circular reaction check for picking padlocks.

signal completed(success: bool)
signal check_progressed(completed_checks: int, total_checks: int)

@export_group("Skill Check")
## Minimum number of consecutive reaction checks required to pick a padlock.
@export_range(1, 10, 1) var min_checks: int = 2
## Maximum number of consecutive reaction checks required to pick a padlock.
@export_range(1, 10, 1) var max_checks: int = 5
## Angular width of the valid hit zone in degrees.
@export_range(20.0, 90.0, 1.0, "suffix:deg") var zone_span_deg: float = 52.0
## Sweep speed of the needle in degrees per second.
@export_range(120.0, 480.0, 5.0, "suffix:deg/s") var sweep_speed_deg: float = 270.0
## Radius of the circular track in pixels.
@export_range(48.0, 140.0, 2.0, "suffix:px") var ring_radius: float = 78.0
## Pause between consecutive reaction checks in seconds.
@export_range(0.05, 1.0, 0.01, "suffix:s") var inter_check_delay: float = 0.22

@onready var _dial_panel: Control = %DialPanel
@onready var _dial_canvas: Control = %DialCanvas
@onready var _title_label: Label = %TitleLabel
@onready var _prompt_label: Label = %PromptLabel

var _active: bool = false
var _armed: bool = false
var _transitioning: bool = false
var _needle_deg: float = 0.0
var _zone_start_deg: float = 160.0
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


## Returns whether a lockpick reaction check is currently running.
func is_active() -> bool:
	return _active


## Opens the skill check for the targeted padlock.
func start(lock: BaggageLock, tools: Node = null) -> void:
	if _active or lock == null:
		return
	if _anim_tween != null:
		_anim_tween.kill()
	_target_lock = lock
	_tools = tools
	var low: int = mini(min_checks, max_checks)
	var high: int = maxi(min_checks, max_checks)
	_total_checks = randi_range(low, high)
	_completed_checks = 0
	_active = true
	visible = true
	modulate.a = 1.0
	_prepare_check(true)


func _prepare_check(initial: bool) -> void:
	if not _active:
		return
	_needle_deg = 0.0
	_zone_start_deg = randf_range(115.0, 285.0)
	_feedback_color = Color.TRANSPARENT
	_transitioning = false
	_armed = false
	if _dial_panel != null:
		_dial_panel.position = Vector2.ZERO
		_dial_panel.pivot_offset = _dial_panel.size * 0.5
		var start_scale: float = 0.86 if initial else 0.94
		_dial_panel.scale = Vector2(start_scale, start_scale)
		if _anim_tween != null:
			_anim_tween.kill()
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


## Evaluates whether the needle is inside the target arc at the moment of input.
func attempt_hit() -> void:
	if not _active or not _armed or _transitioning:
		return
	if _needle_deg >= _zone_start_deg and _needle_deg <= _zone_start_deg + zone_span_deg:
		_succeed()
	else:
		_fail()


## Aborts the active skill check without unlocking or rattling.
func cancel() -> void:
	if _anim_tween != null:
		_anim_tween.kill()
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
	_needle_deg += sweep_speed_deg * delta
	if _dial_canvas != null:
		_dial_canvas.queue_redraw()
	if _needle_deg >= 360.0:
		_fail()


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
		if _anim_tween != null:
			_anim_tween.kill()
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
	if _dial_panel != null:
		if _anim_tween != null:
			_anim_tween.kill()
		_anim_tween = create_tween()
		_anim_tween.tween_property(_dial_panel, "position:x", -9.0, 0.04)
		_anim_tween.tween_property(_dial_panel, "position:x", 9.0, 0.04)
		_anim_tween.tween_property(_dial_panel, "position:x", -5.0, 0.04)
		_anim_tween.tween_property(_dial_panel, "position:x", 0.0, 0.04)
		_anim_tween.tween_property(self, "modulate:a", 0.0, 0.16)
		_anim_tween.tween_callback(func() -> void: visible = false)
	else:
		_fade_out(0.24)


func _fade_out(duration: float) -> void:
	if _anim_tween != null:
		_anim_tween.kill()
	_anim_tween = create_tween()
	_anim_tween.tween_property(self, "modulate:a", 0.0, duration)
	_anim_tween.tween_callback(func() -> void: visible = false)


func _on_dial_draw() -> void:
	if _dial_canvas == null:
		return
	var center: Vector2 = _dial_canvas.size * 0.5
	var start_offset: float = -PI * 0.5
	var track_color: Color = Color(0.08, 0.10, 0.12, 0.86)
	var ring_color: Color = _feedback_color if _feedback_color.a > 0.01 else Color(0.76, 0.82, 0.85, 0.45)
	var zone_color: Color = _feedback_color if _feedback_color.a > 0.01 else Color(0.98, 0.78, 0.28, 0.96)
	var needle_color: Color = Color(0.98, 0.26, 0.22, 1.0)

	# Dark backing disc + outer track ring
	_dial_canvas.draw_circle(center, ring_radius + 12.0, Color(0.05, 0.06, 0.08, 0.62))
	_dial_canvas.draw_arc(center, ring_radius, 0.0, TAU, 64, track_color, 12.0, true)
	_dial_canvas.draw_arc(center, ring_radius, 0.0, TAU, 64, ring_color, 2.0, true)

	# Target success zone arc
	var zone_a0: float = start_offset + deg_to_rad(_zone_start_deg)
	var zone_a1: float = start_offset + deg_to_rad(_zone_start_deg + zone_span_deg)
	_dial_canvas.draw_arc(center, ring_radius, zone_a0, zone_a1, 24, zone_color, 10.0, true)

	# Sweeping needle
	var needle_rad: float = start_offset + deg_to_rad(clampf(_needle_deg, 0.0, 360.0))
	var dir: Vector2 = Vector2(cos(needle_rad), sin(needle_rad))
	_dial_canvas.draw_line(center + dir * (ring_radius - 13.0), center + dir * (ring_radius + 11.0), needle_color, 4.0, true)
	_dial_canvas.draw_circle(center + dir * ring_radius, 4.5, Color.WHITE)
