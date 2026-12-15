extends Node

## Overrides the landing beat timing and can keep the pickup trigger detached.

## How long the exit stays sealed while the aircraft rolls in.
@export_range(0.5, 30.0, 0.5, "suffix:s") var lock_duration: float = 16.0
## Leaves pile pickups unable to start the landing beat.
@export var detach_pickup_trigger: bool = false


func apply(main: Node) -> void:
	var sequence: LandingSequence = main.get_node("LandingSequence")
	sequence.lock_duration = lock_duration
	if not detach_pickup_trigger:
		return
	var interaction: Node = main.get_node("Player/ShakePivot/Camera3D/Interaction")
	var callback: Callable = Callable(sequence, "_on_item_picked_up")
	if interaction.is_connected("item_picked_up", callback):
		interaction.disconnect("item_picked_up", callback)


func describe() -> String:
	var trigger: String = "trigger off" if detach_pickup_trigger else "trigger on"
	return "Alert: %.1f s, %s" % [lock_duration, trigger]
