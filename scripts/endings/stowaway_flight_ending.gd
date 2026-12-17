class_name StowawayFlightEnding
extends Node3D

## Secret Ending 2: Endless golden-hour flight aboard the AN-225 skimming over a raymarched
## volumetric sea of clouds with spinning turbines, aviation VFX, and a living nose-side chase camera.

@export_group("Scene Flow")
## Main menu scene loaded after the player presses any key.
@export_file("*.tscn") var menu_scene_path: String = "res://scenes/ui/dossier_menu.tscn"
## Minimum seconds before key presses are accepted so held movement keys do not skip the ending.
@export_range(0.5, 5.0, 0.1, "suffix:s") var input_guard_seconds: float = 2.0

@export_group("Aircraft Motion")
## Angular speed of the six turbofan rotors in radians per second.
@export_range(5.0, 90.0, 1.0, "suffix:rad/s") var fan_spin_speed: float = 34.0

@onready var _aircraft_pivot: Node3D = %AircraftPivot
@onready var _aircraft_model: Node3D = %AircraftModel
@onready var _beacon_light: OmniLight3D = %AntiCollisionBeacon
@onready var _beacon_flare: MeshInstance3D = %BeaconFlare
@onready var _beacon_dome: MeshInstance3D = get_node_or_null("%BeaconDome") as MeshInstance3D
@onready var _ventral_flare: MeshInstance3D = get_node_or_null("%VentralBeaconFlare") as MeshInstance3D
@onready var _ventral_dome: MeshInstance3D = get_node_or_null("%VentralBeaconDome") as MeshInstance3D
@onready var _strobe_port: MeshInstance3D = %StrobePortFlare
@onready var _strobe_starboard: MeshInstance3D = %StrobeStarboardFlare
@onready var _camera: Camera3D = %FlightCamera
@onready var _title_block: Control = %TitleBlock
@onready var _prompt_label: Label = %PressAnyKeyLabel
@onready var _fade_rect: ColorRect = %FadeRect
@onready var _engine_audio: AudioStreamPlayer = %EngineHum
@onready var _wind_audio: AudioStreamPlayer = %WindBed
@onready var _music_audio: AudioStreamPlayer = %FlightMusic

var _time: float = 0.0
var _camera_base_pos: Vector3 = Vector3.ZERO
var _camera_look_target: Vector3 = Vector3(-1.5, 7.6, 11.5)
var _camera_lag_y: float = 0.0
var _camera_lag_x: float = 0.0
var _fan_rotors: Array[Node3D] = []
var _can_exit: bool = false
var _exiting: bool = false
var _prompt_tween: Tween


func _ready() -> void:
	get_tree().paused = false
	Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
	_camera_base_pos = _camera.position
	_camera.look_at(_camera_look_target, Vector3.UP)
	_collect_fan_rotors()
	_start_audio_and_fade_in()


func _process(delta: float) -> void:
	_time += delta
	if not _can_exit and _time >= input_guard_seconds:
		_can_exit = true
	_spin_turbine_fans(delta)
	_update_aircraft_flight_motion()
	_update_chase_camera(delta)
	_update_aviation_lights()


func _input(event: InputEvent) -> void:
	if not _can_exit or _exiting:
		return
	var triggered: bool = false
	if event is InputEventKey:
		var key_ev: InputEventKey = event as InputEventKey
		triggered = key_ev.pressed and not key_ev.echo
	elif event is InputEventMouseButton:
		triggered = (event as InputEventMouseButton).pressed
	elif event is InputEventJoypadButton:
		triggered = (event as InputEventJoypadButton).pressed
	if triggered:
		get_viewport().set_input_as_handled()
		_return_to_menu()


func _collect_fan_rotors() -> void:
	_fan_rotors.clear()
	if _aircraft_model == null:
		return
	for node: Node in _aircraft_model.find_children("FanRotor_*", "Node3D", true, false):
		var rotor: Node3D = node as Node3D
		if rotor != null:
			rotor.rotation.z = randf_range(0.0, TAU)
			_fan_rotors.append(rotor)


func _spin_turbine_fans(delta: float) -> void:
	for i: int in range(_fan_rotors.size()):
		var rotor: Node3D = _fan_rotors[i]
		if is_instance_valid(rotor):
			# Slight per-engine speed variance for organic shimmer
			var variance: float = 1.0 + float(i % 3 - 1) * 0.04
			rotor.rotate_z(fan_spin_speed * variance * delta)


func _update_aircraft_flight_motion() -> void:
	if _aircraft_pivot == null:
		return
	# Layered aerodynamic banking cycles + organic high-altitude air turbulence
	var roll_macro: float = deg_to_rad(3.8) * sin(_time * 0.34) + deg_to_rad(1.6) * sin(_time * 0.71 + 1.4)
	var roll_turb: float = deg_to_rad(0.42) * sin(_time * 2.9 + 0.3) + deg_to_rad(0.24) * sin(_time * 5.3 + 2.1)
	var pitch_macro: float = deg_to_rad(1.4) * sin(_time * 0.29 + 0.5) + deg_to_rad(0.65) * cos(_time * 0.63)
	var pitch_turb: float = deg_to_rad(0.26) * sin(_time * 3.4 + 1.1)
	var yaw_drift: float = deg_to_rad(0.95) * sin(_time * 0.22 + 2.0)

	var bob_y: float = 0.85 * sin(_time * 0.42) + 0.35 * sin(_time * 0.94 + 1.8) + 0.09 * sin(_time * 3.8)
	var drift_x: float = 0.65 * sin(_time * 0.26 + 0.4) + 0.14 * sin(_time * 1.4)

	_aircraft_pivot.position = Vector3(drift_x, bob_y, 0.0)
	_aircraft_pivot.rotation = Vector3(pitch_macro + pitch_turb, yaw_drift, roll_macro + roll_turb)


func _update_chase_camera(delta: float) -> void:
	if _camera == null or _aircraft_pivot == null:
		return
	# Fixed nose-side chase vantage with spring-damped formation lag & air-to-air micro-sway
	var lag_weight: float = 1.0 - exp(-delta * 2.2)
	_camera_lag_y = lerpf(_camera_lag_y, _aircraft_pivot.position.y * 0.45, lag_weight)
	_camera_lag_x = lerpf(_camera_lag_x, _aircraft_pivot.position.x * 0.35, lag_weight)

	var cam_sway := Vector3(
		0.55 * sin(_time * 0.28 + 0.6) + 0.08 * sin(_time * 3.1),
		0.38 * sin(_time * 0.41 + 1.2) + 0.06 * cos(_time * 4.2),
		0.45 * cos(_time * 0.19)
	)
	_camera.position = _camera_base_pos + Vector3(_camera_lag_x, _camera_lag_y, 0.0) + cam_sway
	_camera.fov = 44.5 + 1.4 * sin(_time * 0.21)

	var focus: Vector3 = _camera_look_target + Vector3(_aircraft_pivot.position.x * 0.25, _aircraft_pivot.position.y * 0.55, 0.0)
	_camera.look_at(focus, Vector3.UP)
	# Subtle airborne camera-ship roll
	_camera.rotate_object_local(Vector3.FORWARD, deg_to_rad(1.1) * sin(_time * 0.37 + 0.9))


func _update_aviation_lights() -> void:
	# Authentic rotating MSL-3 red anti-collision beacon: smooth rhythmic sweep every 1.35s
	var sweep: float = 0.5 + 0.5 * sin(_time * (TAU / 1.35) - PI * 0.5)
	var beacon_strength: float = pow(sweep, 7.0)
	if _beacon_light != null:
		_beacon_light.light_energy = beacon_strength * 2.2
	for dome: MeshInstance3D in [_beacon_dome, _ventral_dome]:
		if dome != null and dome.material_override is StandardMaterial3D:
			(dome.material_override as StandardMaterial3D).emission_energy_multiplier = 0.35 + beacon_strength * 6.5
	for flare: MeshInstance3D in [_beacon_flare, _ventral_flare]:
		if flare != null:
			flare.visible = beacon_strength > 0.06
			var s: float = 0.35 + beacon_strength * 0.85
			flare.scale = Vector3(s, s, s)

	# Wingtip white strobes: authentic aviation double-flash (flash-flash ... pause)
	var strobe_phase: float = fmod(_time + 0.55, 1.8)
	var strobe_on: bool = (strobe_phase < 0.06) or (strobe_phase > 0.16 and strobe_phase < 0.22)
	for flare: MeshInstance3D in [_strobe_port, _strobe_starboard]:
		if flare != null:
			flare.visible = strobe_on


func _start_audio_and_fade_in() -> void:
	_fade_rect.visible = true
	_fade_rect.modulate.a = 1.0
	_title_block.modulate.a = 0.0
	_prompt_label.modulate.a = 0.0

	if _engine_audio != null:
		_engine_audio.volume_db = -38.0
		_engine_audio.play()
	if _wind_audio != null:
		_wind_audio.volume_db = -38.0
		_wind_audio.play()
	if _music_audio != null:
		_music_audio.volume_db = -42.0
		_music_audio.play()

	var intro: Tween = create_tween().set_parallel(true)
	intro.tween_property(_fade_rect, "modulate:a", 0.0, 1.8).set_trans(Tween.TRANS_SINE)
	if _engine_audio != null:
		intro.tween_property(_engine_audio, "volume_db", -14.0, 2.2)
	if _wind_audio != null:
		intro.tween_property(_wind_audio, "volume_db", -13.0, 2.2)
	if _music_audio != null:
		intro.tween_property(_music_audio, "volume_db", -11.0, 3.0)
	intro.tween_property(_title_block, "modulate:a", 1.0, 1.5).set_delay(2.2).set_trans(Tween.TRANS_SINE)
	intro.tween_property(_prompt_label, "modulate:a", 0.85, 1.2).set_delay(3.5).set_trans(Tween.TRANS_SINE)
	intro.chain().tween_callback(_start_prompt_pulse)


func _start_prompt_pulse() -> void:
	if _exiting or _prompt_label == null:
		return
	_prompt_tween = create_tween().set_loops().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_prompt_tween.tween_property(_prompt_label, "modulate:a", 0.35, 1.4)
	_prompt_tween.tween_property(_prompt_label, "modulate:a", 0.9, 1.4)


func _return_to_menu() -> void:
	_exiting = true
	if _prompt_tween != null and _prompt_tween.is_valid():
		_prompt_tween.kill()
	var outro: Tween = create_tween().set_parallel(true)
	outro.tween_property(_fade_rect, "modulate:a", 1.0, 0.95).set_trans(Tween.TRANS_SINE)
	if _engine_audio != null:
		outro.tween_property(_engine_audio, "volume_db", -48.0, 0.9)
	if _wind_audio != null:
		outro.tween_property(_wind_audio, "volume_db", -48.0, 0.9)
	if _music_audio != null:
		outro.tween_property(_music_audio, "volume_db", -48.0, 0.9)
	outro.chain().tween_callback(_finish_return_to_menu)


func _finish_return_to_menu() -> void:
	var directives: DirectiveEconomy = get_node_or_null("/root/Directives") as DirectiveEconomy
	if directives != null:
		directives.reset_shift()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().change_scene_to_file(menu_scene_path)
