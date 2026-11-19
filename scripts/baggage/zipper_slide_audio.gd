class_name ZipperSlideAudio
extends AudioStreamPlayer3D

## Loops the slider texture while the zipper is dragged and plays a closing stroke.

## Timer that cuts the loop shortly after the last drag step.
@export var stop_timer: Timer
## Lower pitch makes the return stroke read as the zipper being closed.
@export_range(0.5, 1.0, 0.01) var return_pitch: float = 0.85


## Starts the loop and keeps it alive for as long as the slider keeps moving.
func start_slide() -> void:
	if not playing:
		pitch_scale = 1.0
		play()
	if stop_timer != null:
		stop_timer.start()


## Cuts the loop when the slider is released or holds still.
func stop_slide() -> void:
	if stop_timer != null:
		stop_timer.stop()
	stop()
	pitch_scale = 1.0


## Plays the loop at a lower pitch while the slider returns to the closed end.
func play_return() -> void:
	pitch_scale = return_pitch
	play()


func _on_stop_timer_timeout() -> void:
	stop_slide()
