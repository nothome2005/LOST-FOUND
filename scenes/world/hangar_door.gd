class_name HangarDoor
extends Node3D

## Swings the exit door leaf outward and exposes its prompts to the interaction ray.

@onready var _animation: AnimationPlayer = %AnimationPlayer

## True while the leaf is out on the stoop and waiting to be pulled shut.
var is_open: bool = false
## Blocks the leaf while the landing beat plays out.
var is_locked: bool = false


## Name shown in the HUD context panel while aiming at the leaf.
func get_door_name() -> String:
	return "Дверь выхода"


## Action hint for the interact key.
func get_door_prompt() -> String:
	if is_locked:
		return "Заблокировано"
	if _animation.is_playing():
		return "Дверь движется"
	return "E  ·  Закрыть" if is_open else "E  ·  Открыть"


## Runs the matching swing animation unless the door is locked or already moving.
func toggle_door() -> void:
	if is_locked or _animation.is_playing():
		return
	is_open = not is_open
	_animation.play("open" if is_open else "close")


## Slams the leaf shut and keeps it sealed while the aircraft rolls in.
func force_close_and_lock() -> void:
	is_locked = true
	if is_open:
		is_open = false
		_animation.play("close")


func unlock() -> void:
	is_locked = false
