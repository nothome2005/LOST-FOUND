class_name WalkBob
extends Node

## Adds a smooth, visible, comfortable walking glide to the first-person camera.

signal foot_planted

@export_group("References")
## Player body whose ground contact and horizontal velocity drive the walking glide.
@export var body: CharacterBody3D
## Local eye offset above ShakePivot so optional roll rotates around eye level, not the feet.
@export var eye_offset: Vector3 = Vector3(0.0, 1.62, 0.0)

@export_group("Cadence")
## Reference walking speed where amplitude reaches 1.0x.
@export_range(1.0, 8.0, 0.1, "suffix:m/s") var reference_speed: float = 3.4
## Gait cycle speed (radians/sec) at reference_speed; two steps equal TAU radians.
@export_range(2.0, 10.0, 0.1, "suffix:rad/s") var base_rate: float = 6.2
## Keeps cadence relaxed and smooth even while sprinting.
@export_range(0.2, 1.0, 0.05) var speed_rate_exponent: float = 0.65
## Minimum horizontal speed that activates walking motion.
@export_range(0.05, 2.0, 0.05, "suffix:m/s") var move_threshold: float = 0.35

@export_group("Amplitude")
## Half-amplitude of the smooth vertical step arc at reference speed.
@export_range(0.0, 0.04, 0.001, "suffix:m") var vertical_amplitude: float = 0.016
## Half-amplitude of the gentle side-to-side weight shift at reference speed.
@export_range(0.0, 0.03, 0.001, "suffix:m") var horizontal_amplitude: float = 0.010
## Extra amplitude scale above reference_speed (for example while sprinting).
@export_range(0.0, 1.0, 0.05) var sprint_scale: float = 0.2
## Subtle roll tilt toward the planted foot; low enough to keep the horizon comfortable.
@export_range(0.0, 1.5, 0.02, "suffix:deg") var roll_degrees: float = 0.18
## Optional pitch nod on each step (0 keeps vertical aim rock-steady).
@export_range(0.0, 1.5, 0.02, "suffix:deg") var pitch_degrees: float = 0.0

@export_group("Smoothing")
## How softly walking motion fades in when starting to move.
@export_range(2.0, 20.0, 0.5) var blend_in_speed: float = 6.5
## How smoothly walking motion settles to zero when stopping.
@export_range(2.0, 25.0, 0.5) var blend_out_speed: float = 8.5
## Output smoothing rate to filter sudden velocity changes.
@export_range(4.0, 30.0, 0.5) var output_smoothing: float = 16.0
## Brief floor-contact grace window so ramps and seams never interrupt the glide.
@export_range(0.0, 0.25, 0.01, "suffix:s") var air_grace_time: float = 0.08

## Current smoothed local position offset applied by CameraShake.
var position_offset: Vector3 = Vector3.ZERO
## Current smoothed Euler rotation offset (radians) applied by CameraShake.
var rotation_offset: Vector3 = Vector3.ZERO

var _phase: float = 0.0
var _weight: float = 0.0
var _air_timer: float = 0.0


func _ready() -> void:
	if body == null:
		body = get_parent() as CharacterBody3D


## Advances the walking glide state for the current render frame.
func step(delta: float) -> void:
	if body == null or delta <= 0.0:
		position_offset = Vector3.ZERO
		rotation_offset = Vector3.ZERO
		return

	if body.is_on_floor():
		_air_timer = 0.0
	else:
		_air_timer += delta

	var grounded: bool = _air_timer <= air_grace_time
	var inspecting: bool = body.has_method(&"is_inspecting") and bool(body.call(&"is_inspecting"))
	var horiz_speed: float = Vector2(body.velocity.x, body.velocity.z).length()
	var walking: bool = not inspecting and grounded and horiz_speed > move_threshold

	var target_weight: float = 0.0
	if walking:
		var speed_ratio: float = horiz_speed / maxf(reference_speed, 0.1)
		target_weight = minf(speed_ratio, 1.0) + maxf(speed_ratio - 1.0, 0.0) * sprint_scale
		var cycle_rate: float = base_rate * pow(maxf(speed_ratio, 0.05), speed_rate_exponent)
		var next_phase: float = _phase + cycle_rate * delta
		if (_phase < PI and next_phase >= PI) or next_phase >= TAU:
			foot_planted.emit()
		_phase = wrapf(next_phase, 0.0, TAU)

	var blend_rate: float = blend_in_speed if walking else (blend_out_speed * 2.0 if inspecting else blend_out_speed)
	_weight = lerpf(_weight, target_weight, 1.0 - exp(-blend_rate * delta))

	var target_pos: Vector3 = Vector3.ZERO
	var target_rot: Vector3 = Vector3.ZERO
	if _weight > 0.001:
		# Smooth U-arc gait: gently rises over the planted leg and dips cleanly between steps.
		var sway_x: float = sin(_phase)
		var arc_y: float = -cos(2.0 * _phase)
		target_pos = Vector3(
			sway_x * horizontal_amplitude * _weight,
			arc_y * vertical_amplitude * _weight,
			0.0
		)
		if not is_zero_approx(roll_degrees) or not is_zero_approx(pitch_degrees):
			target_rot = Vector3(
				arc_y * deg_to_rad(pitch_degrees) * _weight,
				0.0,
				-sway_x * deg_to_rad(roll_degrees) * _weight
			)

	var out_alpha: float = 1.0 - exp(-output_smoothing * delta)
	position_offset = position_offset.lerp(target_pos, out_alpha)
	rotation_offset = rotation_offset.lerp(target_rot, out_alpha)

	if not walking and _weight < 0.002 and position_offset.length_squared() < 0.00000001 and rotation_offset.length_squared() < 0.00000001:
		_weight = 0.0
		_phase = 0.0
		position_offset = Vector3.ZERO
		rotation_offset = Vector3.ZERO


func reset_step_phase() -> void:
	_phase = 0.0
