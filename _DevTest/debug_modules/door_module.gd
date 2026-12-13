extends Node

## Applies initial states to the hangar exit door and the yard gate.

@export_group("Hangar Door")
## Swings the hangar exit door leaf open once the scene starts.
@export var open: bool = false
## Seals the hangar exit door as if the aircraft is rolling in.
@export var locked: bool = false

@export_group("Yard Gate")
## Opens the east chainlink gate in the hangar yard toward the airfield.
@export var yard_gate_open: bool = false


func apply(main: Node) -> void:
	var door: HangarDoor = main.get_node_or_null("Hangar/Architecture/Walls/RightFront") as HangarDoor
	if door != null:
		if locked:
			door.force_close_and_lock()
		elif open:
			door.toggle_door()

	var gate_anim: AnimationPlayer = main.get_node_or_null("Yard/Fence/GateAnim") as AnimationPlayer
	if gate_anim != null and gate_anim.has_animation(&"gate_open") and yard_gate_open:
		gate_anim.play(&"gate_open")
		gate_anim.seek(gate_anim.current_animation_length, true)
		gate_anim.advance(0.0)


func describe() -> String:
	var door_state: String = "locked" if locked else ("open" if open else "closed")
	var gate_state: String = "open" if yard_gate_open else "closed"
	return "Door: %s | Yard Gate: %s" % [door_state, gate_state]
