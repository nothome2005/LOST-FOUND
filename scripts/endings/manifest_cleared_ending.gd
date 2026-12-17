class_name ManifestClearedEnding
extends Node3D

## Standalone Ending 1 scene (F6-runnable): heroic AN-225 departure over the airfield
## followed by the Terminal 04 Shift Clearance Report dossier.

@export_group("Scene Flow")
## Main menu scene loaded on Return to Menu.
@export_file("*.tscn") var menu_scene_path: String = "res://scenes/ui/dossier_menu.tscn"
## Main game scene loaded on New Shift.
@export_file("*.tscn") var main_scene_path: String = "res://scenes/world/main.tscn"
## Seconds of runway takeoff before the clearance report slides onto screen.
@export_range(1.0, 12.0, 0.25, "suffix:s") var takeoff_preview_duration: float = 5.4

@onready var _aircraft: An225Mriya = %Aircraft
@onready var _camera: Camera3D = %TakeoffCamera
@onready var _report_overlay: ManifestClearedOverlay = %ManifestClearedOverlay
@onready var _cinema_top: ColorRect = %CinemaTopBar
@onready var _cinema_bottom: ColorRect = %CinemaBottomBar
@onready var _fade_rect: ColorRect = %FadeRect
@onready var _takeoff_audio: AudioStreamPlayer = %TakeoffAudio
@onready var _directives: DirectiveEconomy = get_node_or_null("/root/Directives") as DirectiveEconomy

var _elapsed: float = 0.0
var _camera_base_pos: Vector3 = Vector3.ZERO
var _tracking: bool = true
var _transitioning: bool = false


func _ready() -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	_camera_base_pos = _camera.position

	if _report_overlay != null:
		_report_overlay.return_to_menu_requested.connect(_on_return_to_menu)
		_report_overlay.continue_shift_requested.connect(_on_new_shift)

	_start_takeoff_sequence()


func _process(delta: float) -> void:
	if not _tracking or not is_instance_valid(_camera) or not is_instance_valid(_aircraft):
		return
	_elapsed += delta
	var shake_amp: float = clampf(sin(_elapsed * 0.65) * 0.14, 0.0, 0.14)
	var rumble_offset := Vector3(
		sin(_elapsed * 31.0) * shake_amp,
		cos(_elapsed * 37.0) * shake_amp * 0.8,
		0.0
	)
	_camera.position = _camera_base_pos + rumble_offset
	_camera.look_at(_aircraft.global_position + Vector3(6.0, 7.5, 0.0), Vector3.UP)


func _start_takeoff_sequence() -> void:
	_cinema_top.visible = true
	_cinema_bottom.visible = true
	_fade_rect.visible = true
	_fade_rect.modulate.a = 1.0

	if _aircraft != null:
		_aircraft.reveal()
		_aircraft.animate_takeoff(3.8, 5.8)

	if _takeoff_audio != null:
		_takeoff_audio.volume_db = -24.0
		_takeoff_audio.pitch_scale = 0.88
		_takeoff_audio.play()
		var audio_tw: Tween = create_tween()
		audio_tw.tween_property(_takeoff_audio, "volume_db", -5.0, 2.4)
		audio_tw.parallel().tween_property(_takeoff_audio, "pitch_scale", 1.15, 2.9)
		audio_tw.tween_property(_takeoff_audio, "volume_db", -42.0, 3.6)
		audio_tw.tween_callback(_takeoff_audio.stop)

	var intro: Tween = create_tween()
	intro.tween_property(_fade_rect, "modulate:a", 0.0, 0.85).set_trans(Tween.TRANS_SINE)
	intro.tween_callback(func() -> void: _fade_rect.visible = false)

	var report_tw: Tween = create_tween()
	report_tw.tween_interval(takeoff_preview_duration)
	report_tw.tween_callback(_show_clearance_report)


func _show_clearance_report() -> void:
	_cinema_top.visible = false
	_cinema_bottom.visible = false
	if _report_overlay == null:
		return
	var stats: Dictionary = {}
	if _directives != null and not _directives.last_shift_stats.is_empty():
		stats = _directives.last_shift_stats
	else:
		# Clean preview stats when launched directly via F6 in the editor.
		stats = {
			"archived_luggage": 5000,
			"confiscated_items": 48,
			"peak_balance": 4280,
			"bestiary_count": 23,
			"bestiary_total": 26,
			"equipment_count": 9,
			"shift_seconds": 1842.0,
		}
	_report_overlay.show_report(stats)


func _on_return_to_menu() -> void:
	_fade_and_switch(menu_scene_path, true)


func _on_new_shift() -> void:
	_fade_and_switch(main_scene_path, true)


func _fade_and_switch(scene_path: String, reset_economy: bool) -> void:
	if _transitioning:
		return
	_transitioning = true
	if _report_overlay != null:
		_report_overlay.hide_report()
	_fade_rect.visible = true
	_fade_rect.modulate.a = 0.0
	var tw: Tween = create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(_fade_rect, "modulate:a", 1.0, 0.65).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func() -> void:
		if reset_economy and _directives != null:
			_directives.reset_shift()
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if scene_path == menu_scene_path else Input.MOUSE_MODE_CAPTURED
		get_tree().change_scene_to_file(scene_path))
