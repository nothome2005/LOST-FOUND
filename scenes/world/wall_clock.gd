class_name WallClock
extends Node3D

## Keeps the clock hands aligned with the local system time.

@export_group("Hands")
## Pivot of the hour hand; its local Z axis faces the room.
@export var hour_hand: Node3D
## Pivot of the minute hand.
@export var minute_hand: Node3D
## Pivot of the second hand.
@export var second_hand: Node3D

@export_group("Timing")
## One-shot timer that steps the hands on whole seconds.
@export var update_timer: Timer

@onready var _tick_audio: AudioStreamPlayer3D = %TickAudio


func _ready() -> void:
	assert(hour_hand != null and minute_hand != null and second_hand != null and update_timer != null,
			"WallClock hands and timer must be assigned in the Inspector!")
	_sync_hands()
	update_timer.start(_seconds_until_next_tick())


func _on_update_timer_timeout() -> void:
	_sync_hands()
	_tick_audio.play()
	update_timer.start(_seconds_until_next_tick())


func _sync_hands() -> void:
	var time: Dictionary = Time.get_time_dict_from_system()
	var seconds: float = time.hour * 3600.0 + time.minute * 60.0 + time.second
	hour_hand.rotation.z = TAU * fmod(seconds, 43200.0) / 43200.0
	minute_hand.rotation.z = TAU * fmod(seconds, 3600.0) / 3600.0
	second_hand.rotation.z = TAU * fmod(seconds, 60.0) / 60.0


## Quartz clocks step exactly on the second, so the timer follows the system clock.
func _seconds_until_next_tick() -> float:
	return clampf(1.0 - fmod(Time.get_unix_time_from_system(), 1.0), 0.02, 1.0)
