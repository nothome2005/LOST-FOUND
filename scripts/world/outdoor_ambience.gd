class_name OutdoorAmbience
extends AudioStreamPlayer

## Fades the garden soundscape when the player steps under the hangar roof.

@export_group("Volume")
## Level heard on the airfield outside.
@export_range(-60.0, 0.0, 0.5, "suffix:dB") var outdoor_volume_db: float = -9.0
## Muffled level while the player works inside the hangar.
@export_range(-60.0, 0.0, 0.5, "suffix:dB") var indoor_volume_db: float = -30.0
## Fade time between the outdoor and indoor levels.
@export_range(0.1, 5.0, 0.1, "suffix:s") var transition_duration: float = 1.4

var _tween: Tween
var _state_known: bool = false

func _ready() -> void:
	volume_db = indoor_volume_db
	play()

## Reacts to the hangar interior blend reported by EnvironmentBlender.
func _on_interior_changed(inside: bool) -> void:
	var target_db: float = indoor_volume_db if inside else outdoor_volume_db
	if not _state_known:
		_state_known = true
		volume_db = target_db
		return
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_property(self, "volume_db", target_db, transition_duration)
