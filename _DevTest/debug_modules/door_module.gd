extends Node

## Applies an initial state to the hangar exit door.

## Swings the leaf open once the scene starts.
@export var open: bool = false
## Seals the exit as if the aircraft is rolling in.
@export var locked: bool = false


func apply(main: Node) -> void:
	var door: HangarDoor = main.get_node("Hangar/Architecture/Walls/RightFront")
	if locked:
		door.force_close_and_lock()
	elif open:
		door.toggle_door()


func describe() -> String:
	if locked:
		return "Дверь: заблокирована"
	return "Дверь: открыта" if open else "Дверь: закрыта"
