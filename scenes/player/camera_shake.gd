class_name CameraShake
extends Node3D

## Adds engine shake and walking glide to the first-person camera without touching aim input.

@export_group("References")
## Optional walking head-bob component combined onto this pivot.
@export var walk_bob: WalkBob

@export_group("Limits")
## Maximum pivot sway in meters at full energy.
@export var max_offset: Vector3 = Vector3(0.055, 0.045, 0.02)
## Maximum yaw and roll sway in degrees at full energy.
@export var max_angles: Vector2 = Vector2(0.85, 0.55)
## How quickly a one-off trauma burst fades.
@export_range(0.2, 5.0, 0.1) var trauma_decay: float = 1.6

var _trauma: float = 0.0
var _sustain: float = 0.0
var _time: float = 0.0
var _noise: FastNoiseLite = FastNoiseLite.new()


func _ready() -> void:
	_noise.frequency = 0.055
	_noise.fractal_octaves = 2
	_noise.seed = 11


## Kicks a short burst that decays on its own.
func add_trauma(amount: float) -> void:
	_trauma = clampf(_trauma + amount, 0.0, 1.0)


## Holds a steady level, used while the aircraft is rolling in.
func set_sustain(amount: float) -> void:
	_sustain = clampf(amount, 0.0, 1.0)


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

	_trauma = maxf(_trauma - trauma_decay * delta, 0.0)
	var energy: float = maxf(_trauma, _sustain)
	if energy <= 0.001:
		position = bob_pos
		rotation = bob_rot
		return
	_time += delta * (1.0 + energy * 2.0)
	var strength: float = energy * energy
	var sway: Vector3 = Vector3(
			_noise.get_noise_2d(_time * 41.0, 0.0),
			_noise.get_noise_2d(0.0, _time * 37.0),
			_noise.get_noise_2d(_time * 29.0, _time * 33.0))
	position = bob_pos + Vector3(
			sway.x * max_offset.x,
			sway.y * max_offset.y,
			sway.z * max_offset.z) * strength
	rotation = bob_rot + Vector3(
			sway.y * deg_to_rad(max_angles.x),
			sway.z * deg_to_rad(max_angles.x * 0.35),
			sway.x * deg_to_rad(max_angles.y)) * strength
