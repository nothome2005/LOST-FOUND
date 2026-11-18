class_name An225Mriya
extends Node3D

## Opens the rear cargo ramp and runs the ground-idle engine ambience.

## World position the aircraft occupies once it lands.
@export var landing_position: Vector3 = Vector3(78, 0, 8)

@onready var _animation: AnimationPlayer = %AnimationPlayer
@onready var _engine_audio: AudioStreamPlayer3D = %EngineAudio
@onready var _hydraulic_audio: AudioStreamPlayer3D = %HydraulicAudio

## True while the ramp is lowered onto the apron.
var is_ramp_open: bool = false


## Moves the aircraft into its landing spot and reveals it.
func reveal() -> void:
	global_position = landing_position
	show()


## Lowers the ramp and plays the hydraulic pump.
func open_ramp() -> void:
	if is_ramp_open or _animation.is_playing():
		return
	is_ramp_open = true
	_animation.play("open_ramp")
	_hydraulic_audio.play()


## Raises the ramp back into the tail.
func close_ramp() -> void:
	if not is_ramp_open or _animation.is_playing():
		return
	is_ramp_open = false
	_animation.play("close_ramp")
	_hydraulic_audio.play()


## Fades the six-engine idle in for the landing beat and keeps it running outside.
func start_engine_idle() -> void:
	if _engine_audio.playing:
		return
	_engine_audio.volume_db = -38.0
	_engine_audio.play()
	create_tween().tween_property(_engine_audio, "volume_db", -8.0, 2.4)
