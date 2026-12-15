class_name LandingSequence
extends Node

## Locks the exit, builds approach tension, triggers the AN-225 touchdown impact, and reveals the aircraft.

signal sequence_finished

@export_group("Scene Links")
@export var bag_root: Node3D
@export var door: HangarDoor
@export var yard_gate: AnimationPlayer
@export var aircraft: An225Mriya
@export var shake: CameraShake
@export var rumble: AudioStreamPlayer
@export var thud: AudioStreamPlayer3D

@export_group("Timing")
## Total time the exit stays sealed from initial approach until rollout completes.
@export_range(2.0, 20.0, 0.1, "suffix:s") var lock_duration: float = 7.5
## Fraction of lock_duration spent building tension before main-gear touchdown.
@export_range(0.3, 0.85, 0.05) var touchdown_ratio: float = 0.6

@onready var _unlock_timer: Timer = %UnlockTimer

var _picked_ids: Dictionary = {}
var _total_bags: int = 0
var _started: bool = false
var _arrived: bool = false
var _sequence_tween: Tween


func _ready() -> void:
	for child: Node in bag_root.get_children():
		if child.is_in_group("luggage"):
			_total_bags += 1
	assert(_total_bags > 1, "LandingSequence needs the hangar baggage pile.")


## Called by the interaction ray before the bag leaves the pile.
func _on_item_picked_up(item: RigidBody3D) -> void:
	if _started or item == null or not bag_root.is_ancestor_of(item):
		return
	var id: int = item.get_instance_id()
	if _picked_ids.has(id):
		return
	_picked_ids[id] = true
	if _picked_ids.size() == _total_bags - 1:
		_start_landing()


func _start_landing() -> void:
	if _started or _arrived:
		return
	_started = true
	door.force_close_and_lock()
	aircraft.reveal()

	var total: float = maxf(lock_duration, 2.0)
	var approach_time: float = total * touchdown_ratio
	var rollout_time: float = maxf(total - approach_time, 0.8)

	if _sequence_tween != null:
		_sequence_tween.kill()

	# Phase 1: Distant ominous rumble building exponentially as the giant closes in.
	rumble.volume_db = -44.0
	rumble.pitch_scale = 0.76
	rumble.play()

	var audio_tween: Tween = create_tween()
	audio_tween.tween_property(rumble, "volume_db", -14.0, approach_time * 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	audio_tween.parallel().tween_property(rumble, "pitch_scale", 0.94, approach_time * 0.65).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	audio_tween.tween_property(rumble, "volume_db", -1.5, approach_time * 0.35).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	audio_tween.parallel().tween_property(rumble, "pitch_scale", 1.08, approach_time * 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	# Phase 3: Reverse-thrust roar and gradual spool-down during runway rollout.
	var sustain_roar: float = minf(0.45, rollout_time * 0.25)
	var fade_time: float = maxf(rollout_time - sustain_roar, 0.35)
	audio_tween.tween_interval(sustain_roar)
	audio_tween.tween_property(rumble, "volume_db", -56.0, fade_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	audio_tween.parallel().tween_property(rumble, "pitch_scale", 0.82, fade_time).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	audio_tween.tween_callback(rumble.stop)

	# Camera vibration builds from faint floor hum to heavy hangar tremor before touchdown.
	_sequence_tween = create_tween()
	_sequence_tween.tween_method(shake.set_sustain, 0.04, 0.32, approach_time * 0.55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	_sequence_tween.tween_method(shake.set_sustain, 0.32, 0.85, approach_time * 0.45).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_IN)
	# Phase 2: Touchdown climax — concrete shockwave, heavy thud, and engine idle handover.
	_sequence_tween.tween_callback(_on_touchdown_impact)
	_sequence_tween.tween_method(shake.set_sustain, 0.85, 0.58, minf(0.25, rollout_time * 0.2)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_sequence_tween.tween_method(shake.set_sustain, 0.58, 0.12, maxf(rollout_time - 0.25, 0.4)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	_unlock_timer.start(total)


func _on_touchdown_impact() -> void:
	thud.play()
	shake.add_impact(1.0)
	shake.add_trauma(0.95)
	aircraft.start_engine_idle()


func _on_unlock_timer_timeout() -> void:
	door.unlock()
	if yard_gate != null and yard_gate.has_animation(&"gate_open"):
		yard_gate.play(&"gate_open")
	shake.set_sustain(0.0)
	shake.add_trauma(0.22)
	aircraft.open_ramp()


func _finish_arrival() -> void:
	if _arrived:
		return
	_arrived = true
	sequence_finished.emit()
