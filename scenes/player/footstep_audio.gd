class_name FootstepAudio
extends Node3D

## Plays randomized footsteps paced by the player's speed and switches to metal
## clangs while the player walks on the aircraft.

@export_group("References")
## Mono pool of sneaker steps used on regular floors.
@export var soft_steps: AudioStreamPlayer3D
## Mono pool of running sneaker steps used on regular floors while sprinting.
@export var soft_run_steps: AudioStreamPlayer3D
## Mono pool of boot steps used on the aircraft skin and ramp.
@export var metal_steps: AudioStreamPlayer3D
## Mono pool of running boot steps used on the aircraft skin and ramp while sprinting.
@export var metal_run_steps: AudioStreamPlayer3D
## Downward ray that reports what the player is standing on.
@export var floor_ray: RayCast3D
## Drives the cadence between consecutive steps when no WalkBob is connected.
@export var step_timer: Timer
## Optional WalkBob whose gait phase drives evenly timed footsteps.
@export var walk_bob: WalkBob

@export_group("Cadence")
## Distance covered between two steps.
@export_range(0.4, 2.5, 0.05, "suffix:m") var stride_length: float = 1.25
## Lowest interval between steps, reached while sprinting.
@export_range(0.1, 0.6, 0.01, "suffix:s") var min_interval: float = 0.24
## Longest interval that still reads as walking rather than pausing.
@export_range(0.3, 1.0, 0.01, "suffix:s") var max_interval: float = 0.55
## Horizontal speed below which the player counts as standing still.
@export_range(0.05, 2.0, 0.05, "suffix:m/s") var move_threshold: float = 0.5
## Horizontal speed at or above which running footstep pools are used.
@export_range(2.0, 10.0, 0.1, "suffix:m/s") var run_speed_threshold: float = 4.2
## Group that marks bodies whose surfaces sound metallic.
@export var metal_group: StringName = &"aircraft"

@onready var _body: CharacterBody3D = get_parent() as CharacterBody3D

var _moving: bool = false


func _ready() -> void:
	assert(_body != null, "FootstepAudio must be a child of a CharacterBody3D")
	if walk_bob != null and not walk_bob.foot_planted.is_connected(_on_walk_bob_foot_planted):
		walk_bob.foot_planted.connect(_on_walk_bob_foot_planted)


func _physics_process(_delta: float) -> void:
	var moving: bool = _body.is_on_floor() and _horizontal_speed() > move_threshold
	if moving == _moving:
		return
	_moving = moving
	if moving:
		if walk_bob != null:
			walk_bob.reset_step_phase()
		else:
			step_timer.start(_interval())
		_play_step()
	else:
		step_timer.stop()


func _on_walk_bob_foot_planted() -> void:
	if _moving:
		_play_step()


func _on_step_timer_timeout() -> void:
	if walk_bob != null:
		return
	_play_step()
	step_timer.start(_interval())


## Reuses the player's surface audio in authored walk sequences.
func play_scripted_step() -> void:
	_play_step()


func _play_step() -> void:
	var on_metal: bool = _standing_on_metal()
	var running: bool = _horizontal_speed() >= run_speed_threshold
	var player: AudioStreamPlayer3D
	if on_metal:
		player = metal_run_steps if (running and metal_run_steps != null) else metal_steps
	else:
		player = soft_run_steps if (running and soft_run_steps != null) else soft_steps
	player.play()


func _interval() -> float:
	return clampf(stride_length / maxf(_horizontal_speed(), 0.1), min_interval, max_interval)


func _horizontal_speed() -> float:
	return Vector2(_body.velocity.x, _body.velocity.z).length()


## Timer and scripted steps use the last physics result from the enabled ray.
func _standing_on_metal() -> bool:
	if not floor_ray.is_colliding():
		return false
	var node: Node = floor_ray.get_collider() as Node
	while node != null:
		if node.is_in_group(metal_group):
			return true
		node = node.get_parent()
	return false
