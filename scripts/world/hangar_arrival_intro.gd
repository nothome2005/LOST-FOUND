class_name HangarArrivalIntro
extends Node3D

## Walks the existing first-person player through the real hangar entrance.

signal finished

@export var player: CharacterBody3D
@export var door: HangarDoor
@export var starter_case: Node3D
@export var footsteps: FootstepAudio

@onready var _start: Marker3D = %OutsideStart
@onready var _threshold: Marker3D = %OutsideThreshold
@onready var _inside: Marker3D = %InsideStop
@onready var _step_timer: Timer = %IntroStepTimer

var _running: bool = false


## Reports whether gameplay input belongs to the arrival sequence.
func is_running() -> bool:
	return _running


## Enters the hangar and hands the same player camera back after the door shuts.
func start() -> void:
	if _running:
		return
	_running = true
	var physics_enabled: bool = player.is_physics_processing()
	player.set_physics_process(false)
	player.velocity = Vector3.ZERO
	player.global_position = _start.global_position
	_face_immediately(door.global_position + Vector3.UP * 1.38)
	await _walk(_threshold, 1.75)
	if not door.is_fully_open():
		if not door.is_open:
			door.toggle_door()
		await door.motion_finished
	await _walk(_inside, 1.55)
	if door.is_open:
		door.toggle_door()
		await door.motion_finished
	await _turn_to_case()
	player.set_physics_process(physics_enabled)
	_running = false
	finished.emit()


func _walk(destination: Marker3D, duration: float) -> void:
	footsteps.play_scripted_step()
	_step_timer.start()
	var walk: Tween = create_tween()
	walk.tween_property(player, "global_position", destination.global_position, duration) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await walk.finished
	_step_timer.stop()


func _face_immediately(target: Vector3) -> void:
	var camera: Camera3D = player.camera
	var direction: Vector3 = camera.global_position.direction_to(target)
	player.rotation.y = atan2(-direction.x, -direction.z)
	camera.rotation = Vector3(asin(direction.y), 0.0, 0.0)


func _turn_to_case() -> void:
	var camera: Camera3D = player.camera
	var direction: Vector3 = camera.global_position.direction_to(starter_case.global_position + Vector3.UP * 0.18)
	var target_yaw: float = player.rotation.y + angle_difference(player.rotation.y, atan2(-direction.x, -direction.z))
	var turn: Tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	turn.tween_property(player, "rotation:y", target_yaw, 0.65)
	turn.tween_property(camera, "rotation:x", asin(direction.y), 0.65)
	await turn.finished


func _on_intro_step() -> void:
	footsteps.play_scripted_step()
