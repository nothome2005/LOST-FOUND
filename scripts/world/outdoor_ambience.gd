class_name OutdoorAmbience
extends AudioStreamPlayer

## Fades the garden soundscape when the player steps under the hangar roof.

@export_group("Volume")
## Level heard on the airfield outside.
@export_range(-60.0, 0.0, 0.5, "suffix:dB") var outdoor_volume_db: float = -11.0
## Muffled level while the player works inside the hangar.
@export_range(-60.0, 0.0, 0.5, "suffix:dB") var indoor_volume_db: float = -33.0
## Relative level of the 100s wind/city bed layered underneath the garden loop.
@export_range(-20.0, 10.0, 0.5, "suffix:dB") var wind_bed_offset_db: float = 2.0
## Fade time between the outdoor and indoor levels.
@export_range(0.1, 5.0, 0.1, "suffix:s") var transition_duration: float = 1.4

@onready var _wind_bed: AudioStreamPlayer = get_node_or_null("%WindBed") as AudioStreamPlayer

var _tween: Tween
var _state_known: bool = false

func _ready() -> void:
	_apply_volume(indoor_volume_db)
	play()
	if _wind_bed != null and _wind_bed.stream != null:
		_wind_bed.play(randf_range(0.0, 80.0))


func _apply_volume(base_db: float) -> void:
	volume_db = base_db
	if _wind_bed != null:
		_wind_bed.volume_db = base_db + wind_bed_offset_db

## Reacts to the hangar interior blend reported by EnvironmentBlender.
func _on_interior_changed(inside: bool) -> void:
	var target_db: float = indoor_volume_db if inside else outdoor_volume_db
	if not _state_known:
		_state_known = true
		_apply_volume(target_db)
		return
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_tween = create_tween().set_parallel(true)
	_tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_property(self, "volume_db", target_db, transition_duration)
	if _wind_bed != null:
		_tween.tween_property(_wind_bed, "volume_db", target_db + wind_bed_offset_db, transition_duration)
