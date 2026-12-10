class_name CameraShake
extends Node3D

## Adds engine shake, touchdown shockwaves, and walking glide to the camera without touching aim input.

@export_group("References")
## Optional walking head-bob component combined onto this pivot.
@export var walk_bob: WalkBob

@export_group("Limits")
## Maximum pivot sway in meters at full energy.
@export var max_offset: Vector3 = Vector3(0.075, 0.065, 0.03)
## Maximum pitch, yaw, and roll sway in degrees at full energy.
@export var max_angles: Vector2 = Vector2(1.25, 0.85)
## How quickly a one-off trauma burst fades.
@export_range(0.2, 5.0, 0.1) var trauma_decay: float = 1.3

@export_group("Touchdown Impact")
## Stiffness of the spring-damped floor shockwave on heavy impacts.
@export_range(40.0, 300.0, 5.0) var impact_stiffness: float = 140.0
## Damping of the floor shockwave spring.
@export_range(4.0, 35.0, 0.5) var impact_damping: float = 16.0

var _trauma: float = 0.0
var _sustain: float = 0.0
var _time: float = 0.0
var _impact_y: float = 0.0
var _impact_vel: float = 0.0
var _impact_pitch: float = 0.0
var _impact_pitch_vel: float = 0.0
var _noise: FastNoiseLite = FastNoiseLite.new()


func _ready() -> void:
	_noise.frequency = 0.055
	_noise.fractal_octaves = 2
	_noise.seed = 11


## Kicks a short burst that decays on its own.
func add_trauma(amount: float) -> void:
	_trauma = clampf(_trauma + amount, 0.0, 1.0)


## Holds a steady rumble level, used while the aircraft approaches and brakes.
func set_sustain(amount: float) -> void:
	_sustain = clampf(amount, 0.0, 1.0)


## Triggers a heavy downward floor shockwave (e.g. main gear touchdown).
func add_impact(strength: float = 1.0) -> void:
	var clamped: float = clampf(strength, 0.0, 1.5)
	_impact_vel -= 1.25 * clamped
	_impact_pitch_vel -= deg_to_rad(24.0) * clamped


func _process(delta: float) -> void:
	var bob_pos: Vector3 = Vector3.ZERO
	var bob_rot: Vector3 = Vector3.ZERO
	if walk_bob != null:
		walk_bob.step(delta)
		bob_pos = walk_bob.position_offset
		bob_rot = walk_bob.rotation_offset
		if not bob_rot.is_zero_approx():
			var eye: Vector3 = walk_bob.eye_offset
			bob_pos += eye - Basis.from_euler(bob_rot) * eye

	if delta > 0.0 and (absf(_impact_y) > 0.0001 or absf(_impact_vel) > 0.0001 or absf(_impact_pitch) > 0.00005 or absf(_impact_pitch_vel) > 0.00005):
		var dt: float = minf(delta, 0.05)
		_impact_vel += (-impact_stiffness * _impact_y - impact_damping * _impact_vel) * dt
		_impact_y += _impact_vel * dt
		_impact_pitch_vel += (-impact_stiffness * _impact_pitch - impact_damping * _impact_pitch_vel) * dt
		_impact_pitch += _impact_pitch_vel * dt
	else:
		_impact_y = 0.0
		_impact_vel = 0.0
		_impact_pitch = 0.0
		_impact_pitch_vel = 0.0

	var impact_pos: Vector3 = Vector3(0.0, _impact_y, 0.0)
	var impact_rot: Vector3 = Vector3(_impact_pitch, 0.0, _impact_pitch * 0.25)

	_trauma = maxf(_trauma - trauma_decay * delta, 0.0)
	var energy: float = maxf(_trauma, _sustain)
	if energy <= 0.001:
		position = bob_pos + impact_pos
		rotation = bob_rot + impact_rot
		return

	_time += delta * (1.0 + energy * 2.2)
	var strength: float = energy * energy
	var deep: Vector3 = Vector3(
			_noise.get_noise_2d(_time * 14.0, 0.0),
			_noise.get_noise_2d(0.0, _time * 12.0),
			_noise.get_noise_2d(_time * 10.0, _time * 11.0))
	var rattle: Vector3 = Vector3(
			_noise.get_noise_2d(_time * 43.0, 17.0),
			_noise.get_noise_2d(23.0, _time * 39.0),
			_noise.get_noise_2d(_time * 31.0, _time * 35.0))
	var sway: Vector3 = deep * 0.6 + rattle * 0.4

	position = bob_pos + impact_pos + Vector3(
			sway.x * max_offset.x,
			sway.y * max_offset.y,
			sway.z * max_offset.z) * strength
	rotation = bob_rot + impact_rot + Vector3(
			sway.y * deg_to_rad(max_angles.x),
			sway.z * deg_to_rad(max_angles.x * 0.35),
			sway.x * deg_to_rad(max_angles.y)) * strength
