class_name HangarDoor
extends Node3D

## Swings the exit door leaf outward and exposes its prompts to the interaction ray.

@onready var _animation: AnimationPlayer = %AnimationPlayer

## True while the leaf is out on the stoop and waiting to be pulled shut.
var is_open: bool = false


## Name shown in the HUD context panel while aiming at the leaf.
func get_door_name() -> String:
	return "Дверь выхода"


## Action hint for the interact key.
func get_door_prompt() -> String:
	if _animation.is_playing():
		return "Дверь движется"
	return "E  ·  Закрыть" if is_open else "E  ·  Открыть"


## Runs the matching swing animation unless one is already in flight.
func toggle_door() -> void:
	if _animation.is_playing():
		return
	is_open = not is_open
	_animation.play("open" if is_open else "close")
