class_name LandingSequence
extends Node

## Locks the exit, builds approach tension, triggers the AN-225 touchdown impact, and unlocks airside access.

signal approach_started
signal door_unlocked
signal sequence_finished

@export_group("Scene Links")
@export var bag_root: Node3D
@export var door: HangarDoor
@export var yard_gate: AnimationPlayer
@export var aircraft: An225Mriya
@export var shake: CameraShake
@export var rumble: AudioStreamPlayer
@export var thud: AudioStreamPlayer3D
@export var player_interaction: Node
@export var hud: CanvasLayer
@export var tutorial_ui: CanvasLayer

@export_group("Tension FX & Audio")
@export var klaxon: AudioStreamPlayer
@export var rattle: AudioStreamPlayer
@export var unlock_sfx: AudioStreamPlayer
@export var warning_siren: WarningSiren
@export var warning_light: Light3D
@export var hangar_lighting: Node3D
@export var flicker_lights: Array[Light3D] = []

@export_group("Timing")
## Total time the exit stays sealed from initial approach until rollout completes.
@export_range(2.0, 30.0, 0.5, "suffix:s") var lock_duration: float = 16.0
## Fraction of lock_duration spent building tension before main-gear touchdown.
@export_range(0.3, 0.85, 0.05) var touchdown_ratio: float = 0.625

@onready var _unlock_timer: Timer = %UnlockTimer
@onready var _approach_delay_timer: Timer = %ApproachDelayTimer
@onready var _hud_restore_timer: Timer = %HudRestoreTimer

var _picked_ids: Dictionary = {}
var _total_bags: int = 0
var _pending_trigger: bool = false
var _started: bool = false
var _door_unlocked: bool = false
var _ramp_triggered: bool = false
var _arrived: bool = false
var _sequence_tween: Tween
var _audio_tween: Tween
var _light_tween: Tween
var _warning_tween: Tween
var _base_light_energies: Array[float] = []


func _ready() -> void:
	for child: Node in bag_root.get_children():
		if child.is_in_group("luggage"):
			_total_bags += 1
	assert(_total_bags > 1, "LandingSequence needs the hangar baggage pile.")
	_cache_base_lighting()
	if is_instance_valid(door) and not door.door_opened.is_connected(_on_hangar_door_opened):
		door.door_opened.connect(_on_hangar_door_opened)


func _cache_base_lighting() -> void:
	if is_instance_valid(hangar_lighting):
		for child: Node in hangar_lighting.get_children():
			if (child is SpotLight3D or child is OmniLight3D) and not flicker_lights.has(child):
				flicker_lights.append(child as Light3D)
	_base_light_energies.clear()
	for light: Light3D in flicker_lights:
		_base_light_energies.append(light.light_energy if is_instance_valid(light) else 1.0)
	if is_instance_valid(warning_siren):
		warning_siren.stop_alarm()
	if is_instance_valid(warning_light):
		warning_light.visible = false
		warning_light.light_energy = 0.0


func has_started() -> bool:
	return _started


func is_door_unlocked() -> bool:
	return _door_unlocked


## Called by the interaction ray before the bag leaves the pile.
func _on_item_picked_up(item: RigidBody3D) -> void:
	if _started or _pending_trigger or item == null or not bag_root.is_ancestor_of(item):
		return
	var id: int = item.get_instance_id()
	if _picked_ids.has(id):
		return
	_picked_ids[id] = true
	if _picked_ids.size() == _total_bags - 1:
		_pending_trigger = true
		if is_instance_valid(_approach_delay_timer):
			_approach_delay_timer.start()
		else:
			_start_landing()


func _on_approach_delay_timeout() -> void:
	_start_landing()


func _start_landing() -> void:
	if _started or _arrived:
		return
	_pending_trigger = false
	_started = true
	_door_unlocked = false
	if is_instance_valid(player_interaction) and player_interaction.has_method(&"drop_held_item"):
		player_interaction.call(&"drop_held_item")
	_set_all_ui_visible(false)
	if is_instance_valid(_hud_restore_timer):
		_hud_restore_timer.start()
	door.force_close_and_lock()
	approach_started.emit()

	var total: float = maxf(lock_duration, 2.0)
	var approach_time: float = total * touchdown_ratio
	var rollout_time: float = maxf(total - approach_time, 0.8)

	aircraft.animate_landing(approach_time, rollout_time)
	_kill_fx_tweens()

	# Phase 1: Distant low roar + lockdown alarm + overhead structural shudder.
	if klaxon != null:
		klaxon.play()

	rumble.volume_db = -42.0
	rumble.pitch_scale = 0.74
	rumble.play()

	_audio_tween = create_tween()
	_audio_tween.tween_property(rumble, "volume_db", -19.0, approach_time * 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_audio_tween.parallel().tween_property(rumble, "pitch_scale", 0.90, approach_time * 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_audio_tween.tween_property(rumble, "volume_db", -6.5, approach_time * 0.30).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_audio_tween.parallel().tween_property(rumble, "pitch_scale", 1.00, approach_time * 0.30).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_audio_tween.tween_property(rumble, "volume_db", -0.5, approach_time * 0.25).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	_audio_tween.parallel().tween_property(rumble, "pitch_scale", 1.10, approach_time * 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

	# Phase 3: Reverse-thrust sustain followed by gradual engine spool-down during rollout.
	var sustain_roar: float = minf(1.35, rollout_time * 0.28)
	var fade_time: float = maxf(rollout_time - sustain_roar, 0.35)
	_audio_tween.tween_interval(sustain_roar)
	_audio_tween.tween_property(rumble, "volume_db", -56.0, fade_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_audio_tween.parallel().tween_property(rumble, "pitch_scale", 0.80, fade_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_audio_tween.tween_callback(rumble.stop)

	# Camera vibration builds from faint concrete hum to heavy tremor, peaks on touchdown, then eases off.
	_sequence_tween = create_tween()
	_sequence_tween.tween_method(shake.set_sustain, 0.03, 0.24, approach_time * 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_sequence_tween.tween_callback(_play_overhead_rattle)
	_sequence_tween.tween_method(shake.set_sustain, 0.24, 0.48, approach_time * 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_sequence_tween.tween_method(shake.set_sustain, 0.48, 0.92, approach_time * 0.40).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	# Phase 2: Touchdown climax — concrete shockwave, heavy thud, and engine idle handover.
	_sequence_tween.tween_callback(_on_touchdown_impact)
	_sequence_tween.tween_method(shake.set_sustain, 0.92, 0.56, minf(0.45, rollout_time * 0.22)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_sequence_tween.tween_method(shake.set_sustain, 0.56, 0.08, maxf(rollout_time - 0.45, 0.35)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	_start_tension_lighting(approach_time, rollout_time)
	_unlock_timer.start(total)


func _play_overhead_rattle() -> void:
	if rattle != null:
		rattle.play()
	shake.add_trauma(0.28)


func _start_tension_lighting(approach_time: float, rollout_time: float) -> void:
	var alarm_dur: float = approach_time + rollout_time * 0.85
	if is_instance_valid(warning_siren):
		warning_siren.start_alarm(alarm_dur)
	elif is_instance_valid(warning_light):
		warning_light.visible = true
		warning_light.light_energy = 0.0
		var cycle_dur: float = 0.72
		var pulses: int = maxi(int(floor(alarm_dur / cycle_dur)), 2)
		_warning_tween = create_tween().set_loops(pulses)
		_warning_tween.tween_property(warning_light, "light_energy", 16.0, 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_warning_tween.tween_property(warning_light, "light_energy", 0.4, 0.36).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		_warning_tween.tween_interval(cycle_dur - 0.44)

	if flicker_lights.is_empty():
		return
	_light_tween = create_tween()
	_light_tween.tween_interval(approach_time * 0.25)
	_light_tween.tween_callback(func() -> void: _set_lights_scale(0.22))
	_light_tween.tween_interval(0.09)
	_light_tween.tween_callback(func() -> void: _set_lights_scale(0.88))
	_light_tween.tween_interval(0.10)
	_light_tween.tween_callback(func() -> void: _set_lights_scale(0.14))
	_light_tween.tween_interval(0.12)
	_light_tween.tween_callback(func() -> void: _set_lights_scale(0.92))
	_light_tween.tween_interval(maxf(approach_time * 0.34 - 0.31, 0.05))
	_light_tween.tween_callback(func() -> void: _set_lights_scale(0.28))
	_light_tween.tween_interval(0.08)
	_light_tween.tween_callback(func() -> void: _set_lights_scale(0.75))
	_light_tween.tween_interval(maxf(approach_time * 0.41 - 0.08, 0.05))
	_light_tween.tween_callback(func() -> void: _set_lights_scale(0.12))
	_light_tween.tween_interval(minf(0.22, rollout_time * 0.25))
	_light_tween.tween_callback(func() -> void: _set_lights_scale(0.65))
	_light_tween.tween_interval(0.16)
	_light_tween.tween_callback(func() -> void: _set_lights_scale(1.0))


func _set_lights_scale(scale_val: float) -> void:
	for idx: int in range(flicker_lights.size()):
		var light: Light3D = flicker_lights[idx]
		if is_instance_valid(light):
			light.light_energy = _base_light_energies[idx] * scale_val


func _restore_lighting() -> void:
	_set_lights_scale(1.0)
	if is_instance_valid(warning_siren):
		warning_siren.stop_alarm()
	if is_instance_valid(warning_light):
		warning_light.light_energy = 0.0
		warning_light.visible = false


func _kill_fx_tweens() -> void:
	for tw: Tween in [_sequence_tween, _audio_tween, _light_tween, _warning_tween]:
		if tw != null:
			tw.kill()
	_sequence_tween = null
	_audio_tween = null
	_light_tween = null
	_warning_tween = null


func _on_touchdown_impact() -> void:
	thud.play()
	shake.add_impact(1.15)
	shake.add_trauma(1.0)
	aircraft.start_engine_idle()


func _on_unlock_timer_timeout() -> void:
	if is_instance_valid(_hud_restore_timer):
		_hud_restore_timer.stop()
	_set_all_ui_visible(true)
	_kill_fx_tweens()
	_restore_lighting()
	aircraft.finish_parking()
	if rumble != null and rumble.playing:
		rumble.stop()
	door.unlock()
	_door_unlocked = true
	door_unlocked.emit()
	if unlock_sfx != null:
		unlock_sfx.play()
	if yard_gate != null and yard_gate.has_animation(&"gate_open"):
		yard_gate.play(&"gate_open")
	shake.set_sustain(0.0)
	shake.add_trauma(0.22)


func _on_hangar_door_opened() -> void:
	if not _door_unlocked or _ramp_triggered:
		return
	_ramp_triggered = true
	aircraft.open_ramp()


func _on_hud_restore_timeout() -> void:
	_set_all_ui_visible(true)


func _set_all_ui_visible(is_visible_now: bool) -> void:
	if is_instance_valid(hud):
		hud.visible = is_visible_now
	if is_instance_valid(tutorial_ui):
		if tutorial_ui.has_method(&"set_cinematic_hidden"):
			tutorial_ui.call(&"set_cinematic_hidden", not is_visible_now)
		else:
			tutorial_ui.visible = is_visible_now


func _finish_arrival() -> void:
	if _arrived:
		return
	_arrived = true
	sequence_finished.emit()
