class_name HangarDoor
extends Node3D

## Swings the exit door leaf outward and exposes its prompts to the interaction ray.

## Emitted right when the player swings the door open.
signal door_opened
## Emitted after the swinging leaf reaches its end pose.
signal motion_finished(opened: bool)

@export_group("Audio")
## Hinge creak heard while the leaf starts to swing.
@export var hinge_audio: AudioStreamPlayer3D
## Slam and latch rattle played once the leaf reaches the frame.
@export var close_audio: AudioStreamPlayer3D

@onready var _animation: AnimationPlayer = %AnimationPlayer

## True while the leaf is out on the stoop and waiting to be pulled shut.
var is_open: bool = false
## Blocks the leaf while the landing beat plays out.
var is_locked: bool = false


## Name shown in the HUD context panel while aiming at the leaf.
func get_door_name() -> String:
	return "Exit Door"


## Action hint for the interact key.
func get_door_prompt() -> String:
	if is_locked:
		return "Locked"
	if _animation.is_playing():
		return "Door moving"
	return "E  ·  Close" if is_open else "E  ·  Open"


## True once the door has swung open and cleared its frame for transit.
func is_fully_open() -> bool:
	return is_open and not _animation.is_playing()


## Runs the matching swing animation unless the door is locked or already moving.
func toggle_door() -> void:
	if is_locked or _animation.is_playing():
		return
	is_open = not is_open
	if is_open:
		door_opened.emit()
	if hinge_audio != null:
		hinge_audio.play()
	_animation.play("open" if is_open else "close")


## Slams the leaf shut and keeps it sealed while the aircraft rolls in.
func force_close_and_lock() -> void:
	is_locked = true
	if is_open:
		is_open = false
		if hinge_audio != null:
			hinge_audio.play()
		_animation.play("close")


func unlock() -> void:
	is_locked = false


## Adds the slam once the leaf has reached the frame.
func _on_animation_finished(animation_name: StringName) -> void:
	if animation_name == &"close" and close_audio != null:
		close_audio.play()
	motion_finished.emit(is_open)
