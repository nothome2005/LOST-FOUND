class_name AmbientBird
extends Node3D

## Ambient soaring bird with realistic gliding, banking, wing flapping,
## trajectory waypoint navigation for pooling, and a ground Decal shadow.

# 1. Signals
signal flap_started
signal glide_started
signal flight_completed

# 2. Exported parameters
@export_group("Visual & Mode")
## If enabled, completely hides the 3D bird in the sky and only renders
## the animated 2D surface shadow on the ground to maximize performance.
@export var shadows_only: bool = false:
	set(value):
		shadows_only = value
		_update_shadow_only_state()

## Base scale of the bird mesh in the air.
@export_range(0.5, 5.0, 0.1) var bird_scale: float = 3.0

## Size of the ground shadow decal (width, projection depth, length).
@export var shadow_decal_size: Vector3 = Vector3(6.0, 90.0, 6.0)

## Opacity of the shadow projected on the surface.
@export_range(0.0, 1.0, 0.05) var shadow_opacity: float = 0.88

@export_group("Flight Dynamics")
## Flight speed along the path in meters per second.
@export_range(2.0, 30.0, 0.5, "suffix:m/s") var flight_speed: float = 8.5

## Turn steering speed for trajectory tracking.
@export_range(0.5, 10.0, 0.1) var steer_speed: float = 2.8

## Center point around which this bird orbits if in orbit mode.
@export var orbit_center: Vector3 = Vector3(12.0, 30.0, 5.0)

## Orbit radius in meters if in orbit mode.
@export_range(4.0, 120.0, 1.0, "suffix:m") var orbit_radius: float = 16.0

## Nominal flight altitude above ground if in orbit mode.
@export_range(4.0, 80.0, 1.0, "suffix:m") var orbit_height: float = 30.0

## Direction of orbit (clockwise vs counter-clockwise).
@export var clockwise: bool = true

## Initial phase offset along orbit in radians.
@export_range(0.0, 6.28, 0.1, "suffix:rad") var phase_offset: float = 0.0

@export_group("Shadow Projection")
## Projects shadow along the sun ray instead of purely vertical.
@export var use_sun_projection: bool = true

## Controls how far the shadow is offset along the sun ray.
@export_range(0.0, 1.0, 0.05) var sun_projection_weight: float = 0.22

## Direction vector of the directional sunlight (normalized).
@export var sun_direction: Vector3 = Vector3(-0.8478, -0.4706, -0.2445)

## Ground reference height (Y coordinate).
@export var ground_y: float = 0.0

# 3. Unique node references
@onready var visual_root: Node3D = %Visual
@onready var anim_player: AnimationPlayer = %AnimationPlayer
@onready var shadow_decal: Decal = %ShadowDecal

# Preloaded shadow textures
var _tex_glide: Texture2D = preload("res://assets/textures/world/bird/bird_shadow_glide.png")
var _tex_up: Texture2D = preload("res://assets/textures/world/bird/bird_shadow_up.png")
var _tex_down: Texture2D = preload("res://assets/textures/world/bird/bird_shadow_down.png")

# 4. State variables
var is_active: bool = true
var _waypoints: Array[Vector3] = []
var _current_wp_idx: int = 0
var _velocity: Vector3 = Vector3.FORWARD
var _time_passed: float = 0.0
var _is_flapping: bool = false
var _flap_timer: float = 0.0
var _glide_timer: float = 3.0
var _flap_sub_timer: float = 0.0
var _current_angle: float = 0.0
var _smoothed_bank: float = 0.0

func _ready() -> void:
	_current_angle = phase_offset
	_glide_timer = randf_range(3.0, 6.5)
	
	if visual_root != null:
		visual_root.scale = Vector3.ONE * bird_scale
	
	if shadow_decal != null:
		shadow_decal.top_level = true
		shadow_decal.size = shadow_decal_size
		shadow_decal.modulate = Color(0.0, 0.0, 0.0, shadow_opacity)
		shadow_decal.texture_albedo = _tex_glide
	
	_update_shadow_only_state()
	_update_shadow_decal()

func launch_flight(waypoints: Array[Vector3], speed: float = 8.5) -> void:
	if waypoints.size() < 2:
		return
	
	_waypoints = waypoints.duplicate()
	_current_wp_idx = 1
	flight_speed = speed
	is_active = true
	
	global_position = _waypoints[0]
	var dir: Vector3 = (_waypoints[1] - _waypoints[0]).normalized()
	if dir.length_squared() > 0.01:
		_velocity = dir * flight_speed
		look_at(global_position + dir, Vector3.UP)
	
	show()
	_update_shadow_only_state()
	if shadow_decal != null:
		shadow_decal.show()
	
	_update_shadow_decal()

func stop_flight() -> void:
	is_active = false
	_waypoints.clear()
	_current_wp_idx = 0
	hide()
	if shadow_decal != null:
		shadow_decal.hide()
	flight_completed.emit()

func _process(delta: float) -> void:
	if not is_active or delta <= 0.0:
		return
	
	_time_passed += delta
	_update_flap_state(delta)
	
	if _waypoints.is_empty():
		_update_orbit_position(delta)
	else:
		_update_waypoint_flight(delta)
	
	_update_shadow_decal()

func _update_shadow_only_state() -> void:
	var target: Node3D = visual_root
	if target == null and has_node("%Visual"):
		target = get_node("%Visual")
	if target != null:
		target.visible = not shadows_only

func _update_flap_state(delta: float) -> void:
	if _is_flapping:
		_flap_timer -= delta
		_flap_sub_timer += delta
		
		var cycle: float = fmod(_flap_sub_timer, 0.32)
		if shadow_decal != null:
			if cycle < 0.10:
				shadow_decal.texture_albedo = _tex_up
			elif cycle < 0.22:
				shadow_decal.texture_albedo = _tex_down
			else:
				shadow_decal.texture_albedo = _tex_glide
		
		if _flap_timer <= 0.0:
			_is_flapping = false
			_glide_timer = randf_range(3.5, 7.5)
			if anim_player != null and anim_player.has_animation("glide"):
				anim_player.play("glide", 0.25)
			if shadow_decal != null:
				shadow_decal.texture_albedo = _tex_glide
			glide_started.emit()
	else:
		_glide_timer -= delta
		if _glide_timer <= 0.0:
			_is_flapping = true
			_flap_timer = randf_range(1.4, 2.8)
			_flap_sub_timer = 0.0
			if anim_player != null and anim_player.has_animation("flap"):
				anim_player.play("flap", 0.18)
			flap_started.emit()

func _update_waypoint_flight(delta: float) -> void:
	if _current_wp_idx >= _waypoints.size():
		stop_flight()
		return
	
	var target_wp: Vector3 = _waypoints[_current_wp_idx]
	var to_target: Vector3 = target_wp - global_position
	var dist_to_target: float = to_target.length()
	
	# Smooth steer towards target waypoint
	var desired_dir: Vector3 = to_target.normalized()
	var current_dir: Vector3 = _velocity.normalized()
	var new_dir: Vector3 = current_dir.slerp(desired_dir, clampf(steer_speed * delta, 0.0, 1.0)).normalized()
	_velocity = new_dir * flight_speed
	
	# Undulate altitude gently
	var wave_offset: float = sin(_time_passed * 0.7) * 0.35
	global_position += (_velocity + Vector3(0.0, wave_offset, 0.0)) * delta
	
	# Banking roll based on yaw turning rate
	var turn_cross: Vector3 = current_dir.cross(desired_dir)
	var target_bank: float = clampf(-turn_cross.y * 3.2, -0.65, 0.65)
	_smoothed_bank = lerpf(_smoothed_bank, target_bank, delta * 3.5)
	
	if _velocity.length_squared() > 0.01:
		var fwd: Vector3 = _velocity.normalized()
		var right: Vector3 = fwd.cross(Vector3.UP).normalized()
		var up_banked: Vector3 = (Vector3.UP + right * _smoothed_bank).normalized()
		look_at(global_position + fwd, up_banked)
	
	# Check if reached or passed waypoint
	if dist_to_target < 8.0 or to_target.dot(_velocity) <= 0.0:
		_current_wp_idx += 1
		if _current_wp_idx >= _waypoints.size():
			stop_flight()

func _update_orbit_position(delta: float) -> void:
	var dir_sign: float = 1.0 if clockwise else -1.0
	var angular_speed: float = (flight_speed / maxf(orbit_radius, 1.0)) * dir_sign
	_current_angle += angular_speed * delta
	
	var rad_offset: float = sin(_time_passed * 0.4 + phase_offset) * 4.0
	var current_rad: float = maxf(orbit_radius + rad_offset, 4.0)
	var alt_offset: float = sin(_time_passed * 0.3 + phase_offset * 1.5) * 2.5
	var current_alt: float = orbit_height + alt_offset
	
	var new_x: float = orbit_center.x + cos(_current_angle) * current_rad
	var new_z: float = orbit_center.z + sin(_current_angle) * current_rad
	var new_pos: Vector3 = Vector3(new_x, current_alt, new_z)
	
	var velocity: Vector3 = (new_pos - global_position)
	if delta > 0.0:
		velocity /= delta
	global_position = new_pos
	
	if velocity.length_squared() > 0.01:
		var forward: Vector3 = velocity.normalized()
		if absf(forward.dot(Vector3.UP)) < 0.98:
			var bank_angle: float = dir_sign * clampf((flight_speed * flight_speed) / (9.8 * current_rad), 0.15, 0.5)
			var right_vec: Vector3 = forward.cross(Vector3.UP).normalized()
			var up_tilted: Vector3 = (Vector3.UP + right_vec * bank_angle).normalized()
			look_at(global_position + forward, up_tilted)

func _update_shadow_decal() -> void:
	if shadow_decal == null or not is_active:
		return
	
	var shadow_pos: Vector3 = global_position
	if use_sun_projection and absf(sun_direction.y) > 0.01:
		var height_diff: float = global_position.y - ground_y
		var t: float = (height_diff / (-sun_direction.y)) * sun_projection_weight
		shadow_pos.x += t * sun_direction.x
		shadow_pos.z += t * sun_direction.z
	
	shadow_pos.y = ground_y + 10.0
	shadow_decal.global_position = shadow_pos
	shadow_decal.global_rotation = Vector3(0.0, global_rotation.y, 0.0)
